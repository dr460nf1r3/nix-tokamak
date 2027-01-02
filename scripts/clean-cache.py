#!/usr/bin/env python3
"""Delete what only older commits need from the Gradient cache, and large leftovers of other projects.

Usage: clean-cache.py [--delete]   (default: only list it)
"""
import json
import pathlib
import re
import subprocess
import sys
import urllib.request
from concurrent.futures import ThreadPoolExecutor

ROOT = pathlib.Path(__file__).resolve().parent.parent
CACHE = "dr460nf1r3"
NARS = f"https://public.gradient.ci/api/v1/caches/{CACHE}/nars"
LEFTOVERS = re.compile(r"(rustc?|cargo|clippy|rustfmt|llvm-tools|initrd-linux|gradle)-|.*-integration-tests-")
ROOTS = """
  let
    flake = builtins.getFlake "git+file://%s?rev=%s";
    jobs = builtins.attrValues (flake.hydraJobs.x86_64-linux or { });
  in
  map (job: job.drvPath) (jobs ++ [ flake.nixosConfigurations.iso.config.system.build.toplevel ])
"""


def run(*args):
    return subprocess.run(args, check=True, stdout=subprocess.PIPE, text=True).stdout


def cached_page(page):
    request = urllib.request.Request(f"{NARS}?page={page}&per_page=200", headers={"User-Agent": "clean-cache"})
    with urllib.request.urlopen(request, timeout=60) as response:
        return json.load(response)["message"]


def cached():
    first = cached_page(1)
    with ThreadPoolExecutor(4) as pool:
        pages = pool.map(cached_page, range(2, -(-first["total"] // first["per_page"]) + 1))
        return {item["hash"]: item for page in (first, *pages) for item in page["items"]}


def needed(commit):
    roots = json.loads(run("nix", "eval", "--json", "--expr", ROOTS % (ROOT, commit)))
    derivations = json.loads(run("nix", "derivation", "show", "--recursive", *roots))["derivations"]
    paths = set(derivations)
    for derivation in derivations.values():
        paths.update(derivation["inputs"]["srcs"])
        paths.update(path for output in derivation["outputs"].values() if (path := output.get("path")))
        paths.update(path for name in derivation["outputs"] if (path := derivation["env"].get(name)))
    return {path.removeprefix("/nix/store/")[:32] for path in paths}


def main():
    head, *older = run("git", "-C", ROOT, "log", "--format=%H").split()
    nars = cached()
    keep = needed(head)
    with ThreadPoolExecutor(3) as pool:
        old = nars.keys() & set().union(*pool.map(needed, older)) - keep
    leftovers = {nar for nar in nars.keys() - keep - old if LEFTOVERS.match(nars[nar]["package"])}
    delete = old | leftovers

    for nar in sorted(delete, key=lambda nar: -nars[nar]["file_size"]):
        print(f"{nars[nar]['file_size'] / 1e6:8.1f} MB  {nars[nar]['store_path']}")
    for label, group in ("cache", nars), ("needed now", nars.keys() & keep), ("old", old), ("leftovers", leftovers):
        print(f"{label}: {len(group)} paths, {sum(nars[nar]['file_size'] for nar in group) / 1e9:.2f} GB")

    if sys.argv[1:] == ["--delete"]:
        for count, nar in enumerate(delete):
            if subprocess.run(["gradient", "cache", "nar", "delete", CACHE, nar, "--yes"]).returncode:
                sys.exit(f"stopped after {count} of {len(delete)} paths, run it again later")


if __name__ == "__main__":
    main()
