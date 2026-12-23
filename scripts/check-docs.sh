#!/bin/sh
# Checks the pages of docs/ and the README beside it.
#   scripts/check-docs.sh            this project
#   scripts/check-docs.sh <folder>   another one
# Every link to a file or a heading leads somewhere, and docs/README.md leads to every page.
# It does not open web addresses, and it can not know whether a page is true.
if [ $# -gt 0 ]; then cd "$1" || exit 2; else cd "$(dirname "$0")/.." || exit 2; fi
[ -d docs ] || { echo "docs: none here, nothing to check"; exit 0; }
[ -f docs/README.md ] || { echo "docs: there is no docs/README.md, the way in"; exit 1; }

# shellcheck disable=SC2016 # the $ signs are awk's
look='
# "docs/../a/./b" is "a/b". What leads out of the project keeps its "..".
function plain(path,   part, n, i, out, k) {
  n = split(path, part, "/"); k = 0
  for (i = 1; i <= n; i++) {
    if (part[i] == "" || part[i] == ".") continue
    if (part[i] == ".." && k && out[k] != "..") { k--; continue }
    out[++k] = part[i]
  }
  path = ""
  for (i = 1; i <= k; i++) path = path (i > 1 ? "/" : "") out[i]
  return path
}
# The name that GitHub gives a heading.
function anchor(text) {
  while (match(text, /\]\([^)]*\)/)) text = substr(text, 1, RSTART - 1) substr(text, RSTART + RLENGTH)
  text = tolower(text); gsub(/[][!"#$%&()*+,.\/:;<=>?@\\^`{|}~\047]/, "", text); gsub(/ /, "-", text)
  return text
}
function link(target) {
  if (target ~ /^[a-z]+:/ || target ~ /^\/\//) return
  links++; from[links] = file; line[links] = FNR; to[links] = target
}
list { exists[$0] = 1; next }
FNR == 1 { file = plain(FILENAME); folder = file; if (!sub(/\/[^\/]*$/, "", folder)) folder = "."; dir[file] = folder; code = 0; note = 0 }
/^ *```/ { code = !code; next }
code { next }
# A comment that takes several lines, as in the page that a new project starts from.
/^<!--/ && !/-->/ { note = 1; next }
note { if (/-->/) note = 0; next }
/^#+ / { text = $0; sub(/^#+ +/, "", text); sub(/ +#* *$/, "", text); name = anchor(text); again = count[file, name]++; heading[file, name (again ? "-" again : "")] = 1 }
{
  left = $0; gsub(/`[^`]*`/, "", left)
  while (match(left, /\]\([^) ]+/)) { link(substr(left, RSTART + 2, RLENGTH - 2)); left = substr(left, RSTART + RLENGTH) }
  while (match(left, /(src|srcset|href)="[^" ]+/)) { target = substr(left, RSTART, RLENGTH); sub(/^[a-z]+="/, "", target); link(target); left = substr(left, RSTART + RLENGTH) }
}
END {
  for (i = 1; i <= links; i++) {
    at = index(to[i], "#"); path = at ? substr(to[i], 1, at - 1) : to[i]; name = at ? substr(to[i], at + 1) : ""
    goal = path == "" ? from[i] : plain(dir[from[i]] "/" path)
    if (goal != "" && !(goal in exists)) { print "  " from[i] ":" line[i] ": the link " to[i] " leads nowhere"; bad = 1; continue }
    if (name != "" && (goal in dir) && !((goal, name) in heading)) { print "  " from[i] ":" line[i] ": there is no heading #" name " in " goal; bad = 1 }
    leads[i] = goal
  }
  seen["docs/README.md"] = 1
  do {
    more = 0
    for (i = 1; i <= links; i++) if ((from[i] in seen) && from[i] ~ /^docs\// && !(leads[i] in seen)) { seen[leads[i]] = 1; more = 1 }
  } while (more)
  for (file in dir) if (file ~ /^docs\//) { pages++; if (!(file in seen)) { print "  " file ": no page that starts at docs/README.md leads here"; bad = 1 } }
  if (bad) print "docs: please fix the lines above"; else print "docs: pages checked: " pages ", all good"
  exit bad
}'
pages=$(mktemp) || exit 2
trap 'rm -f "$pages"' EXIT
find docs -name '*.md' -type f | sort > "$pages"
[ ! -f README.md ] || echo README.md >> "$pages"
set --
while IFS= read -r f; do set -- "$@" "$f"; done < "$pages"
find . \( -name .git -o -name node_modules \) -prune -o -print | sed 's|^\./||' | awk "$look" list=1 - list=0 "$@"
