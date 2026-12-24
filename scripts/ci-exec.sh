#!/bin/sh
# Runs a program that mise.toml names, at the version of mise.lock.
#   scripts/ci-exec.sh gitleaks version
# mise downloads it the first time and checks it against the sha256 in mise.lock. A program that
# is not locked is not run, and no other one of the same name on your machine takes its place.
# It runs in the project's top folder.
cd "$(dirname "$0")/.." || exit 2
[ $# -ge 1 ] || { echo "usage: scripts/ci-exec.sh <program> [arguments]" >&2; exit 2; }
command -v mise >/dev/null 2>&1 ||
  { echo "This needs mise, which gets the programs of mise.toml: https://mise.jdx.dev/installing-mise.html" >&2; exit 2; }
name=$1
shift
# What the programs and checks keep stays in .cache/, and that folder hides itself from git.
[ -e .cache/.gitignore ] || { mkdir -p .cache && echo '*' >.cache/.gitignore; } || exit 2
# Once, for every call below: mise fetches nothing that has no sha256 in the lock. It holds also
# where the project's own mise.toml does not ask for it.
# A check that calls this script again has the variable of the last line. It is not for these calls.
unset MISE_LOCKED_SCOPES
export MISE_LOCKED=1
mise install --quiet "$name" >&2 || exit 2
# "mise exec <name>" alone would take any program of that name from PATH when it has none.
program=$(mise which --quiet "$name") || exit 2
# Only here the lock is for the project's programs alone: a check may need one, such as a compiler,
# that you have for yourself. Above, one of yours must not pass for the project's.
exec env MISE_LOCKED_SCOPES=project mise exec -- "$program" "$@"
