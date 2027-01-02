#!/usr/bin/env bash
# Build all packages locally and push what users download to the Gradient cache.
# Usage: build-and-push.sh [nix build option ...]   (for example --max-jobs 2 --cores 12)
set -euo pipefail

cache=dr460nf1r3
url=https://public.gradient.ci/cache/$cache
jobs="git+file://$(dirname "$(dirname "$(realpath "$0")")")#hydraJobs.x86_64-linux"

type -P gradient > /dev/null || {
  echo "gradient is missing, get it with: nix shell github:wavelens/gradient/latest#gradient-cli" >&2
  exit 1
}

mapfile -t outputs < <(nix eval --raw "$jobs" --apply '
  jobs:
  builtins.concatStringsSep "\n" (
    builtins.concatMap (job: map (output: job.${output}.outPath) (job.meta.outputsToInstall or [ "out" ])) (
      builtins.attrValues jobs
    )
  )
')
mapfile -t names < <(nix eval --raw "$jobs" --apply 'jobs: builtins.concatStringsSep "\n" (builtins.attrNames jobs)')

status=0
nix build --no-link --keep-going --print-build-logs \
  --extra-substituters "$url" \
  --extra-trusted-public-keys "public.gradient.ci-$cache:wi7zM1kLtyeSSg7jyrHIHdnQJY4ZKuYTcySWfhTOnk8=" \
  "$@" "${names[@]/#/$jobs.}" || status=$?

built=()
for output in "${outputs[@]}"; do
  if [[ -e $output ]]; then
    built+=("$output")
  fi
done

missing_from() {
  local paths
  paths=$(cat)
  sed -E "s|^/nix/store/([^-]+).*|url = $1/\\1.narinfo\noutput = /dev/null|" <<< "$paths" |
    curl --silent --head --parallel --retry 3 --write-out '%{http_code} %{url}\n' --config - |
    sed -nE 's|^404 .*/([^/]+)\.narinfo$|/nix/store/\1-|p' |
    grep --fixed-strings --file - <(echo "$paths") || true
}

# The gradient client uploads every path it gets, even if the cache has it.
if ((${#built[@]})); then
  nix path-info --recursive "${built[@]}" |
    missing_from https://cache.nixos.org |
    missing_from "$url" |
    xargs --no-run-if-empty gradient cache upload --no-closure "$cache"
fi

echo "${#built[@]} of ${#outputs[@]} package outputs built"
exit "$status"
