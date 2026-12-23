#!/bin/sh
# Runs what CI runs, on your machine, before you push.
#   scripts/ci-local.sh                 the checks, and what your pull request's text must say
#   scripts/ci-local.sh --text pr.md    the same, and judges the text you wrote
# Commit first: CI sees only commits. What passed before is not run again.
cd "$(dirname "$0")/.." || exit 1
text=
if [ "${1:-}" = --text ] && [ -f "${2:-}" ]; then
  text=$2
elif [ $# -gt 0 ]; then
  echo "usage: scripts/ci-local.sh [--text <file with the pull request's text>]" >&2
  exit 2
fi
[ -z "$(git status --porcelain)" ] || echo "You have changes that are not committed. CI will not see them."
# Without mise, or with a program that cannot be checked, nothing below would say anything true.
scripts/ci-exec.sh ahto version >/dev/null || exit 2
bad=0
scripts/ci-exec.sh ahto check run || bad=1
base=$(scripts/ci-base.sh)
if [ -z "$base" ]; then
  echo "Nothing to compare with, so the pull request's text, tests and guards were not looked at."
elif [ -n "$text" ]; then
  python3 scripts/ci-pr.py --base "$base" --text "$text" || bad=1
else
  python3 scripts/ci-pr.py --base "$base" || bad=1
fi
[ $bad -eq 0 ] && echo "Ready to push." || echo "CI would stop this."
exit $bad
