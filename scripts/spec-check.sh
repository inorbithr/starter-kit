#!/bin/sh
# Checks the TLA+ specs in atlas/specs with TLC. When a spec is worth it: docs/specs.md.
#   scripts/spec-check.sh [-v] [folder] [name]
#
#   folder   a project, or a folder with an atlas of its own (default: this project)
#   name     one spec (Reminder) or one of its runs (Reminder.sendfirst)
#   -v       also print what TLC says; a trace is always printed when a run fails
#
# Every <Name>.cfg and <Name>.<case>.cfg is one run of <Name>.tla. It passes when TLC finds no
# error. When its first line is `\* expect: violated <Property>`, it passes only when TLC breaks
# exactly that property: that is how a known bug, or a known gap, is written down.
#
# TLC is one file, fetched once, checked against the sum below and kept in your cache folder, not
# in the project. After scripts/spec-check.sh of ahto (Apache 2.0).
version=v1.7.4
sum=936a262061c914694dfd669a543be24573c45d5aa0ff20a8b96b23d01e050e88
url=https://github.com/tlaplus/tlaplus/releases/download/$version/tla2tools.jar

verbose=
[ "${1:-}" != -v ] || { verbose=1; shift; }
top=$(cd "$(dirname "$0")/.." && pwd)
if [ -d "${1:-}/atlas" ]; then top=$(cd "$1" && pwd); shift; fi
want=${1:-}
specs=$top/atlas/specs
if ! ls "$specs"/*.cfg >/dev/null 2>&1; then
  [ -z "$want" ] || { echo "There is no spec with the name $want in $specs" >&2; exit 2; }
  echo "specs: none here, nothing to check"
  exit 0
fi

major=$(java -version 2>&1 | sed -n 's/.*version "\([0-9]*\).*/\1/p' | head -n 1)
if [ "${major:-0}" -lt 11 ]; then
  echo "The specs are checked with Java 11 or newer, and it is not here. Install it from https://adoptium.net, then run this again." >&2
  exit 2
fi

sha() { if command -v sha256sum >/dev/null; then sha256sum "$1"; else shasum -a 256 "$1"; fi | cut -d ' ' -f 1; }
if [ "$(uname)" = Darwin ]; then cache=$HOME/Library/Caches/ahto/tla; else cache=${XDG_CACHE_HOME:-$HOME/.cache}/ahto/tla; fi
jar=$cache/tla2tools-$version.jar
if [ ! -f "$jar" ] || [ "$(sha "$jar")" != "$sum" ]; then
  mkdir -p "$cache" || exit 2
  echo "fetching TLC $version"
  curl -fsSL --proto '=https' --retry 3 -o "$jar.$$" "$url" || { rm -f "$jar.$$"; echo "TLC could not be fetched from $url" >&2; exit 2; }
  if [ "$(sha "$jar.$$")" != "$sum" ]; then
    rm -f "$jar.$$"
    echo "What came from $url is not the file that we know. Nothing was run." >&2
    exit 2
  fi
  mv "$jar.$$" "$jar"
fi

work=$(mktemp -d) || exit 2
trap 'rm -rf "$work"' EXIT
trap 'exit 130' INT TERM
cp "$specs"/*.tla "$work" || exit 2

runs=0
failed=0
for cfg in "$specs"/*.cfg; do
  run=$(basename "$cfg" .cfg)
  spec=${run%%.*}
  [ -z "$want" ] || [ "$want" = "$run" ] || [ "$want" = "$spec" ] || continue
  runs=$((runs + 1))
  if [ ! -f "$specs/$spec.tla" ]; then
    echo "$run  FAILED  there is no $spec.tla beside it"
    failed=$((failed + 1))
    continue
  fi
  expect=$(sed -n '1s/^\\\* expect: violated \([A-Za-z0-9_]*\).*/\1/p' "$cfg")
  out=$work/out
  began=$(date +%s)
  (cd "$work" && java -XX:+UseParallelGC -cp "$jar" tlc2.TLC -workers 1 -metadir "$work/states" -config "$cfg" "$spec.tla") > "$out" 2>&1
  code=$?
  took=$(($(date +%s) - began))
  states=$(sed -n 's/^\([0-9]*\) states generated, \([0-9]*\) distinct.*/\2 states/p' "$out" | tail -n 1)
  broken=$(sed -n -e 's/^Error: Invariant \([A-Za-z0-9_]*\) is violated.*/\1/p' -e 's/^Error: Action property \([A-Za-z0-9_]*\) is violated.*/\1/p' "$out" | head -n 1)
  good=
  if [ -n "$expect" ]; then
    [ "$broken" != "$expect" ] || good="$expect is broken, as expected"
    bad="wanted $expect to break, and got ${broken:-no broken property}"
  else
    { [ $code -ne 0 ] || ! grep -q '^Model checking completed. No error has been found.' "$out"; } || good="holds"
    bad=${broken:+$broken is broken}
    bad=${bad:-TLC ended with $code}
  fi
  if [ -n "$good" ]; then
    printf '%-24s ok      %s (%s, %s s)\n' "$run" "$good" "${states:-no states}" "$took"
  else
    printf '%-24s FAILED  %s\n' "$run" "$bad"
    failed=$((failed + 1))
  fi
  if [ -n "$verbose" ] || [ -z "$good" ]; then cat "$out"; fi
done
[ $runs -gt 0 ] || { echo "There is no spec with the name $want in $specs" >&2; exit 2; }
echo "specs: $((runs - failed)) of $runs runs passed"
[ $failed -eq 0 ]
