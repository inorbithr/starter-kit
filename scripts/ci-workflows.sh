#!/bin/sh
# Checks the GitHub workflows: actionlint for mistakes, zizmor for holes.
cd "$(dirname "$0")/.." || exit 1
[ -d .github/workflows ] || { echo "No workflows here."; exit 0; }
bad=0
# Without shellcheck and pyflakes, so that it says the same on every machine.
scripts/ci-tool.sh actionlint -shellcheck= -pyflakes= || bad=1
scripts/ci-tool.sh zizmor --offline --no-progress --quiet .github || bad=1
exit $bad
