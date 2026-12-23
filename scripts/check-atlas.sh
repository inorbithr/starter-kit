#!/bin/sh
# Checks the records in atlas/: a number that is used once, the first lines, and a Diagram line.
# Needs nothing but a shell, grep and sed. Run it from anywhere.
cd "$(dirname "$0")/.." || exit 1
bad=0
count=0
say() { echo "  $1"; bad=1; }
for kind in prd rfc adr studies; do
  seen=" "
  for f in atlas/"$kind"/*.md; do
    [ -e "$f" ] || continue
    count=$((count + 1))
    name=$(basename "$f")
    number=$(echo "$name" | sed -n 's/^\([0-9][0-9][0-9][0-9]\)-[a-z0-9-]*\.md$/\1/p')
    if [ -z "$number" ]; then
      say "$f: the name must be four digits and a short name, like 0002-how-we-sign-in.md"
    else
      case "$seen" in *" $number "*) say "$f: the number $number is used twice" ;; esac
      seen="$seen$number "
    fi
    [ "$(sed -n 1p "$f")" = "---" ] || say "$f: the first line must be ---"
    for field in title status date; do
      sed -n '2,/^---$/p' "$f" | grep -q "^$field: *[^ ]" || say "$f: '$field:' is missing at the top"
    done
    line=$(grep -m 1 '^Diagram: ' "$f")
    case "$line" in
      "") say "$f: the Diagram line is missing" ;;
      "Diagram: below") grep -q '^```mermaid' "$f" || say "$f: 'Diagram: below', but there is no Mermaid drawing" ;;
      "Diagram: none, "?* | "Diagram: !["*"]("*")"* | "Diagram: art-"?*) ;;
      *) say "$f: the Diagram line names no picture and gives no reason" ;;
    esac
  done
done
if [ "$bad" = 0 ]; then echo "atlas: records checked: $count, all good"; else echo "atlas: please fix the lines above"; fi
exit "$bad"
