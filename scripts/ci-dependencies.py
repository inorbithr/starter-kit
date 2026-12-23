#!/usr/bin/env python3
# ruff: noqa  (part of the CI kit: your project's lint rules are not asked about it)
"""Fails when a change brings in a dependency with a known hole.

It compares the lock files before and after the change, so a hole that was there already
does not stop a pull request that has nothing to do with it. With nothing to compare with
(on main, or in the daily run) every known hole counts.

osv-scanner sends the names and versions of the packages to osv.dev. No account is needed.
"""

import json
import os
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def holes(folder):
    """{(ecosystem, package, hole): (version, fixed in, lock file)} for the lock files of a folder."""
    config = os.path.join(ROOT, "osv-scanner.toml")
    done = subprocess.run(
        [os.path.join(ROOT, "scripts", "ci-exec.sh"), "osv-scanner", "scan", "source", "--format", "json"]
        + (["--config", config] if os.path.exists(config) else [])
        + ["--recursive", folder],
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
    )
    if done.returncode == 128:  # osv-scanner's answer for "no lock file here"
        return {}
    if done.returncode not in (0, 1):
        sys.stderr.write(done.stderr)
        print("osv-scanner could not look the packages up, so nothing is known. Run it again.")
        sys.exit(2)
    found = {}
    for source in json.loads(done.stdout).get("results") or []:
        path = os.path.relpath(source["source"]["path"], os.path.realpath(folder))
        for entry in source["packages"]:
            package = entry["package"]
            fixed = {}
            for hole in entry.get("vulnerabilities") or []:
                fixed[hole["id"]] = sorted(
                    {
                        event["fixed"]
                        for affected in hole.get("affected") or []
                        if (affected.get("package") or {}).get("name") == package["name"]
                        for span in affected.get("ranges") or []
                        if span.get("type") != "GIT"
                        for event in span.get("events") or []
                        if "fixed" in event
                    }
                )
            for group in entry.get("groups") or []:
                ids = sorted(group["ids"])
                fixes = next((fixed[i] for i in ids if fixed.get(i)), [])
                found[(package["ecosystem"], package["name"], ids[0])] = (package["version"], fixes, path)
    return found


def main():
    now = holes(ROOT)
    base = subprocess.run(
        [os.path.join(ROOT, "scripts", "ci-base.sh")], stdout=subprocess.PIPE, text=True, check=True
    ).stdout.strip()
    before = {}
    if now and base:
        with tempfile.TemporaryDirectory() as folder:
            archive = subprocess.Popen(["git", "-C", ROOT, "archive", base], stdout=subprocess.PIPE)
            subprocess.run(["tar", "-x", "-C", folder], stdin=archive.stdout, check=True)
            if archive.wait() != 0:
                print("The commit this change started from could not be read.")
                sys.exit(2)
            before = holes(folder)
    new = {key: value for key, value in now.items() if key not in before}
    old = len(now) - len(new)
    if old:
        print(f"{old} known holes were there before this change. The daily security run lists them.")
    if not new:
        print("No new known hole in the dependencies.")
        return 0
    for (ecosystem, package, hole), (version, fixes, path) in sorted(new.items()):
        fix = f"fixed in {' or '.join(fixes)}" if fixes else "no fix yet"
        print(f"  {path}: {package} {version} ({ecosystem}) has {hole}, {fix}. https://osv.dev/{hole}")
    print("Take a version without the hole. If it cannot hurt you, say why in osv-scanner.toml:")
    print('  [[IgnoredVulns]]\n  id = "the id"\n  ignoreUntil = 2027-06-30\n  reason = "why it cannot hurt"')
    return 1


if __name__ == "__main__":
    sys.exit(main())
