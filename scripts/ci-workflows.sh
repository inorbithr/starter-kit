#!/bin/sh
# Checks the GitHub workflows: actionlint for mistakes, zizmor for holes.
cd "$(dirname "$0")/.." || exit 1
[ -d .github/workflows ] || { echo "No workflows here."; exit 0; }
bad=0
# Without shellcheck and pyflakes, so that it says the same on every machine.
# 2 from ci-exec.sh: the program could not be had, and it has said why.
scripts/ci-exec.sh actionlint -shellcheck= -pyflakes= || { [ $? -ne 2 ] || exit 2; bad=1; }
scripts/ci-exec.sh zizmor --offline --no-progress --quiet .github || { [ $? -ne 2 ] || exit 2; bad=1; }
exit $bad
