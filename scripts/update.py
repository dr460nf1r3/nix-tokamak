#!/usr/bin/env python3
"""Update nixpkgs, pins.json and patches/ from https://tokam.ac/source/.

Usage: update.py [package ...]   (default: everything, including the nixpkgs input)
"""
import datetime
import json
import pathlib
import re
import subprocess
import sys
import tempfile
import urllib.parse
import urllib.request
from concurrent.futures import ThreadPoolExecutor

ROOT = pathlib.Path(__file__).resolve().parent.parent
PINS = ROOT / "pins.json"
SITE = "https://tokam.ac"
GITLAB = "https://invent.kde.org/api/v4/projects"
COMMIT = r'href="https://invent\.kde\.org/([\w/.+-]+?)/-/commit/([0-9a-f]{40})"'
RELEASE = r'href="https://[^"]+/commit/[0-9a-f]{40}"[^>]*>\s*(?:v|mesa-)([\d.]+)'
TOKAMAK = ("tokamak-office", "tokamak-theme", "tokamak-system")
CARGO = dict.fromkeys(
    ("akonadi-search", "cxx-rust-cssparser", "kdepim-addons", "kdeplasma-addons"),
    {"cargoHash": "cargoDeps"},
) | {"plasma-login-manager": {"cargoHash": "cargoDeps", "extraCargoHash": "extraCargoDeps"}}


def fetch(url):
    request = urllib.request.Request(url, headers={"User-Agent": "tokamak-update"})
    with urllib.request.urlopen(request, timeout=120) as response:
        return response.read()


def run(*args):
    return subprocess.run(args, check=True, stdout=subprocess.PIPE, text=True).stdout


def repository(path):
    return f"{GITLAB}/{urllib.parse.quote(path, safe='')}/repository"


def gitlab(path, query):
    return json.loads(fetch(f"{repository(path)}/{query}"))


def pin_commit(name, path, commit, versions, old):
    if old and old["rev"] == commit["id"]:
        return old
    url = f"{repository(path)}/archive.tar.gz?sha={commit['id']}"
    fetched = json.loads(run("nix", "store", "prefetch-file", "--unpack", "--json", "--name", "source", url))
    release = versions.get(name, "0")
    return {
        "path": path,
        "rev": commit["id"],
        "hash": fetched["hash"],
        "version": f"{release}-unstable-{commit['committed_date'][:10]}",
    }


def update_changed(name, versions, old):
    page = fetch(f"{SITE}/source/{name}/index.html").decode()
    (ROOT / f"patches/{name}.patch").write_bytes(fetch(f"{SITE}/source/{name}/{name}.patch"))
    if release := re.search(RELEASE, page):
        if release[1] != versions[name]:
            raise RuntimeError(f"patched for {release[1]}, nixpkgs has {versions[name]}")
        return None
    return update_same(name, *re.search(COMMIT, page).groups(), versions, old)


def update_same(name, path, rev, versions, old):
    return pin_commit(name, path, gitlab(path, f"commits/{rev}"), versions, old)


def update_master(name, path, until, versions, old):
    commit = gitlab(path, f"commits?ref_name=master&per_page=1&until={until}")[0]
    return pin_commit(name, path, commit, versions, old)


def update_tokamak(name, old):
    url = f"{SITE}/source/git/{name}.git"
    rev = run("git", "ls-remote", url, "HEAD").split()[0]
    if old and old["rev"] == rev:
        return old
    with tempfile.TemporaryDirectory(dir="/var/tmp") as tree:
        run("git", "clone", "-q", url, tree)
        date = run("git", "-C", tree, "log", "-1", "--format=%cs").strip()
        run("rm", "-rf", f"{tree}/.git")
        return {"rev": rev, "hash": run("nix", "hash", "path", tree).strip(), "version": f"0-unstable-{date}"}


def cargo_hash(name, attribute):
    installable = f"path:{ROOT}#legacyPackages.x86_64-linux.kdePackages.{name}.{attribute}.vendorStaging"
    result = subprocess.run(["nix", "build", "--no-link", installable], stderr=subprocess.PIPE, text=True)
    got = re.search(r"got:\s+(sha256-\S+)", result.stderr)
    if not got:
        raise RuntimeError(result.stderr[-2000:])
    return got[1]


def main():
    wanted = set(sys.argv[1:])
    if not wanted:
        run("nix", "flake", "update", "--flake", f"path:{ROOT}")
    upstream = json.loads(run("nix", "eval", "--json", f"path:{ROOT}#upstream"))
    versions, paths = upstream["versions"], upstream["paths"]
    pins = json.loads(PINS.read_text())
    kde = pins["kde"]

    page = fetch(f"{SITE}/source/repositories.html").decode()
    changed = set(re.findall(r'href="([\w.+-]+)/index\.html"', page)) - {"new", *TOKAMAK}
    same = {path.rsplit("/", 1)[1]: (path, rev) for path, rev in re.findall(COMMIT, page)}
    image = re.search(r"tokamak-kde-linux_(\d{12})\.iso", fetch(SITE).decode())[1]
    until = datetime.datetime.strptime(image, "%Y%m%d%H%M").strftime("%Y-%m-%dT%H:%M:00Z")

    tasks = {name: (update_changed, name, versions, kde.get(name)) for name in changed}
    tasks |= {name: (update_same, name, *pin, versions, kde.get(name)) for name, pin in same.items()}
    tasks |= {
        name: (update_master, name, paths[name], until, versions, kde.get(name))
        for name in set(upstream["master"]) - tasks.keys()
    }
    tasks |= {name: (update_tokamak, name, pins["tokamak"].get(name)) for name in TOKAMAK}
    with ThreadPoolExecutor(8) as pool:
        jobs = {name: pool.submit(*task) for name, task in tasks.items() if not wanted or name in wanted}

    failed = {name: job.exception() for name, job in jobs.items() if job.exception()}
    stale = []
    for name, job in jobs.items():
        if name in failed:
            continue
        if name in TOKAMAK:
            pins["tokamak"][name] = job.result()
        elif job.result() is None:
            if name != "mesa":
                pins["qt"] = sorted({*pins["qt"], name})
        else:
            if name in CARGO and "cargoHash" not in job.result():
                stale.append(name)
            kde[name] = job.result()
    if not wanted:
        for name in kde.keys() - jobs.keys():
            del kde[name]
        for patch in (ROOT / "patches").glob("*.patch"):
            if patch.stem not in changed:
                patch.unlink()

    def save():
        pins["kde"] = dict(sorted(kde.items()))
        PINS.write_text(json.dumps(pins, indent=2) + "\n")

    save()
    for name in stale:
        try:
            for key, attribute in CARGO[name].items():
                kde[name][key] = cargo_hash(name, attribute)
        except RuntimeError as error:
            failed[name] = error
        save()

    print(f"{len(jobs) - len(failed)} of {len(jobs)} up to date, KDE Linux image {image}")
    if failed:
        sys.exit("\n".join(f"failed: {name}: {error}" for name, error in failed.items()))


if __name__ == "__main__":
    main()
