#!/bin/sh
# Makes the next record from its template, with the next free number. Never writes over a file.
#   scripts/new-record.sh adr "How we sign in"
usage() { echo "usage: scripts/new-record.sh prd|rfc|adr|study \"A short title\""; exit 2; }
[ $# -eq 2 ] || usage
case "$1" in prd | rfc | adr) folder=$1 ;; study | studies) folder=studies ;; *) usage ;; esac
kind=$1
[ "$folder" = studies ] && kind=study
# shellcheck disable=SC1003 # a backslash for tr, not a quote
title=$(printf '%s' "$2" | tr -d '"\\' | tr '\n\t' '  ' | sed 's/^ *//;s/ *$//')
short=$(printf '%s' "$title" | LC_ALL=C tr '[:upper:]' '[:lower:]' | LC_ALL=C sed 's/[^a-z0-9]\{1,\}/-/g;s/^-//;s/-$//' | cut -c 1-60 | sed 's/-$//')
[ -n "$short" ] || { echo "The title needs some letters from a to z, for the file name."; exit 2; }
cd "$(dirname "$0")/.." || exit 1
[ -f "atlas/templates/$kind.md" ] || { echo "There is no atlas/templates/$kind.md"; exit 1; }
mkdir -p "atlas/$folder" || exit 1
last=$(find "atlas/$folder" -name '[0-9][0-9][0-9][0-9]-*.md' | sed 's/.*\/\([0-9]*\)-[^/]*$/\1/' | sort | tail -n 1 | sed 's/^0*//')
number=$(printf '%04d' $((${last:-0} + 1)))
to="atlas/$folder/$number-$short.md"
# shellcheck disable=SC1003
owner=$(git config user.name 2>/dev/null | tr -d '"\\')
set -C # From here on, ">" refuses a file that is there.
KIT_TITLE=$title KIT_OWNER=${owner:-Who answers questions about it} awk -v number="$number" -v day="$(date +%Y-%m-%d)" '
  /^title: / { print "title: \"" ENVIRON["KIT_TITLE"] "\""; next }
  /^owner: / { print "owner: \"" ENVIRON["KIT_OWNER"] "\""; next }
  /^number: / { print "number: " number; next }
  /^date: / { print "date: " day; next }
  /^# / && !done { print "# " ENVIRON["KIT_TITLE"]; done = 1; next }
  { print }
' "atlas/templates/$kind.md" > "$to" || { echo "Nothing written."; exit 1; }
echo "$to"
