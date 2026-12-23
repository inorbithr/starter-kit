#!/bin/sh
# Looks for keys, tokens and passwords in the commits of this change.
# With nothing to compare with (on main, or in the daily run) it reads the whole history.
cd "$(dirname "$0")/.." || exit 1
base=$(scripts/ci-base.sh)
if [ -n "$base" ]; then
  range="$base..HEAD"
else
  range=HEAD
  [ "$(git rev-parse --is-shallow-repository)" = false ] || echo "This is a shallow clone, so older commits are not read."
fi
scripts/ci-exec.sh gitleaks git --no-banner --no-color --redact --verbose --log-opts="$range" .
code=$?
[ $code -eq 1 ] || exit $code
cat <<'T'

A commit holds something that looks like a key.
If it is real: make a new key, switch the old one off, and take the commit out of the
branch. Deleting the line in a later commit does not help, because the history keeps it.
If it is not a key: put the "Fingerprint" printed above on a line of .gitleaksignore.
T
exit 1
