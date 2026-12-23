#!/bin/sh
# Prints the commit this change started from, or nothing when there is none to compare with.
# CI sets CI_BASE. On your machine it is the main branch of origin.
cd "$(dirname "$0")/.." || exit 1
for ref in ${CI_BASE:-origin/HEAD origin/main origin/master}; do
  base=$(git merge-base "$ref" HEAD 2>/dev/null) || continue
  [ "$base" = "$(git rev-parse HEAD)" ] || echo "$base"
  exit 0
done
