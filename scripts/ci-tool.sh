#!/bin/sh
# Runs a program from ci/tools.txt. Downloads it the first time and checks its sha256.
#   scripts/ci-tool.sh gitleaks version
# Everything stays in .cache/ in the project. Nothing is installed on the machine.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd -P)
[ $# -ge 1 ] || { echo "usage: scripts/ci-tool.sh <program> [arguments]" >&2; exit 2; }
name=$1
shift

os=$(uname -s | tr '[:upper:]' '[:lower:]')
case $(uname -m) in
  x86_64 | amd64) arch=amd64 ;;
  arm64 | aarch64) arch=arm64 ;;
  *) arch=$(uname -m) ;;
esac
line=$(awk -v n="$name" -v o="$os" -v a="$arch" '$1 == n && $2 == o && $3 == a { print $4, $5; exit }' "$root/ci/tools.txt")
[ -n "$line" ] || { echo "ci/tools.txt has no $name for $os $arch" >&2; exit 2; }
sum=${line%% *}
url=${line#* }

cache=$root/.cache
bin=$cache/ci-tools/$name-$sum/$name
# The sum in ci/tools.txt is of the download. What came out of it has its own sum beside it, so a
# file that changed afterwards is not run. Somebody who can write both is not stopped by this.
sum_of() {
  if command -v sha256sum >/dev/null 2>&1; then got=$(sha256sum <"$1"); else got=$(shasum -a 256 <"$1"); fi
  echo "${got%% *}"
}
if [ -x "$bin" ] && [ -f "$bin.sha256" ]; then
  [ "$(sum_of "$bin")" = "$(cat "$bin.sha256")" ] ||
    { echo "$name was not run: $bin is not the file that was checked. Delete its folder and run this again." >&2; exit 2; }
else
  mkdir -p "$cache/ci-tools"
  # The folder hides itself from git, so your .gitignore needs no line for it.
  [ -e "$cache/.gitignore" ] || echo '*' >"$cache/.gitignore"
  tmp=$(mktemp -d "$cache/ci-tools/tmp.XXXXXX")
  trap 'rm -rf "$tmp"' EXIT
  trap 'exit 130' INT TERM
  echo "Getting $name from $url" >&2
  curl --proto '=https' --fail --silent --show-error --location --retry 5 --retry-delay 2 --retry-connrefused \
    --output "$tmp/download" "$url" || { echo "Could not download $name. Run it again when the network is back." >&2; exit 2; }
  got=$(sum_of "$tmp/download")
  [ "$got" = "$sum" ] || { echo "$name was not run: its sha256 is $got, and ci/tools.txt says $sum." >&2; exit 2; }
  mkdir "$tmp/out"
  case $url in
    *.tar.gz)
      tar -xzf "$tmp/download" -C "$tmp/out"
      found=$(find "$tmp/out" -type f -name "$name" | head -n 1)
      [ -n "$found" ] || { echo "$url does not hold a file named $name" >&2; exit 2; }
      ;;
    *) found=$tmp/download ;;
  esac
  chmod 755 "$found"
  mkdir -p "$(dirname "$bin")"
  sum_of "$found" >"$tmp/sum"
  mv -f "$found" "$bin"
  mv -f "$tmp/sum" "$bin.sha256"
  rm -rf "$tmp"
  trap - EXIT INT TERM
fi
exec "$bin" "$@"
