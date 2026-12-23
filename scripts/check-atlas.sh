#!/bin/sh
# Checks the records in atlas/. This file is the one place where the rules are.
#   scripts/check-atlas.sh            the records of this project
#   scripts/check-atlas.sh <folder>   the records in <folder>/atlas
# Needs a shell, awk and sed. A draft may have gaps; every other status may not.
if [ $# -gt 0 ]; then cd "$1" || exit 2; else cd "$(dirname "$0")/.." || exit 2; fi
[ -d atlas ] || { echo "There is no atlas/ folder in $(pwd)"; exit 2; }

statuses() {
  case "$1" in
    prd) echo "draft accepted done dropped replaced" ;;
    rfc) echo "draft accepted built rejected replaced" ;;
    adr) echo "draft accepted rejected replaced" ;;
    studies) echo "draft done replaced" ;;
  esac
}

# The sections that every record of a kind has. The others in the templates may go.
sections() {
  case "$1" in
    prd) echo "Problem|Must|Not part of this|Not proven" ;;
    rfc) echo "In short|Problem|Proposal|Other ways|Risks|Rolling out and taking back|Not proven" ;;
    adr) echo "Question|Options|Decision|What follows|Not proven" ;;
    studies) echo "Question|Method|Result|What it means|Not proven" ;;
  esac
}

bad=0
count=0
say() { echo "  $1"; bad=1; }
field() { sed -n '2,/^---$/s/^'"$2"': *//p' "$1" | sed -n 1p | sed 's/^"\(.*\)"$/\1/'; }

# Prints one line for each thing that is wrong inside a file.
# shellcheck disable=SC2016 # the $ signs are awk's
look='
function complain(text) { print file ": " text }
function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
function close_must() {
  if (must == "") return
  at = index(must, "Check:")
  if (strict && (!at || trim(substr(must, at + 6)) == "")) complain("M" musts " does not say how it is checked: add \"Check: ...\"")
  must = ""
}
BEGIN { n = split(needs, need, "|"); for (i = 1; i <= n; i++) known[need[i]] = 1 }
NR == 1 { if ($0 != "---") { complain("the first line must be ---"); quit = 1; exit }; front = 1; next }
front && $0 == "---" { front = 0; ended = 1; next }
front {
  at = index($0, ":")
  if (at) { key = substr($0, 1, at - 1); value = trim(substr($0, at + 1)); gsub(/^"|"$/, "", value); head[key] = value; has[key] = 1 }
  next
}
{
  line = $0
  if (!code) {
    # Take the help comments out, also when one goes over several lines.
    if (comment) { at = index(line, "-->"); if (!at) next; line = substr(line, at + 3); comment = 0 }
    while ((at = index(line, "<!--"))) {
      rest = substr(line, at + 4); to = index(rest, "-->")
      if (!to) { line = substr(line, 1, at - 1); comment = 1; break }
      line = substr(line, 1, at - 1) substr(rest, to + 3)
    }
  }
  if (line ~ /^```/) { code = !code; if (code && line ~ /^```mermaid/) drawn = 1 }
  else if (!code && line ~ /^# /) { if (h1 == "") h1 = trim(substr(line, 3)); next }
  else if (!code && line ~ /^## /) { close_must(); section = trim(substr(line, 4)); seen[section] = 1; next }
  else if (!code && line ~ /^Diagram: /) { if (diagram == "") diagram = substr(line, 10); next }
  if (trim(line) == "") next
  if (!code) {
    left = line
    while (match(left, /\]\([^)]+\)/)) {
      link = substr(left, RSTART + 2, RLENGTH - 3)
      if (substr(left, 1, RSTART) ~ /!\[[^]]*\]$/) shown[link] = 1
      left = substr(left, RSTART + RLENGTH)
    }
  }
  if (section != "") filled[section] = 1
  if (code) next
  if (strict && line ~ /\*\*\.\.\.\*\*|\*\* \.\.\.|Check: \.\.\.$/) complain("\"...\" in \"" section "\" is still from the template")
  if (section == "Options" && line ~ /^([0-9]+\. |### )/) options++
  if (section == "Must") {
    if (line ~ /^- /) {
      close_must()
      musts++
      if (index(line, "- **M" musts "** ") != 1) complain("the must-haves are numbered in order, so this one starts with \"- **M" musts "** \": " substr(line, 1, 40))
      must = line
    } else must = must " " line
  }
}
END {
  if (quit) exit
  close_must()
  if (!ended) { complain("the lines at the top must end with ---"); exit }
  m = split("title number status date owner replaces replaced-by tasks pulls", keys, " ")
  for (i = 1; i <= m; i++) if (!has[keys[i]] || head[keys[i]] == "") complain("\"" keys[i] ":\" is missing at the top")
  if (head["status"] != "" && index(" " allowed " ", " " head["status"] " ") == 0) complain("the status \"" head["status"] "\" is not one of: " allowed)
  if (head["date"] != "" && head["date"] !~ /^[0-9][0-9][0-9][0-9]-(0[1-9]|1[0-2])-(0[1-9]|[12][0-9]|3[01])$/) complain("the date must be written like 2026-01-31")
  if (head["number"] != "" && number != "" && head["number"] != number) complain("the number at the top is " head["number"] ", in the file name it is " number)
  if (head["title"] != "" && head["title"] != h1) complain("the title at the top and the first heading are not the same")
  for (i = 9; i > 7; i--) if (head[keys[i]] != "" && head[keys[i]] !~ /^\[.*\]$/) complain("\"" keys[i] ":\" is a list in brackets, [] when there is none")
  for (i = 1; i <= n; i++) {
    if (!seen[need[i]]) complain("the section \"## " need[i] "\" is missing")
    else if (strict && !filled[need[i]]) complain("the section \"" need[i] "\" is empty")
  }
  if (strict && known["Must"] && seen["Must"] && !musts) complain("there is no must-have: write \"- **M1** what, Check: how\"")
  if (strict && known["Options"] && seen["Options"] && options < 2) complain("a decision needs two options or more, each in a line that starts with a number")
  if (diagram == "") complain("the Diagram line is missing")
  else if (diagram == "below") { if (!drawn) complain("\"Diagram: below\", but there is no Mermaid drawing") }
  else if (diagram == "none, not drawn yet") { if (strict) complain("draw it, or say on the Diagram line why there is nothing to draw") }
  else if (diagram ~ /^none, ./) { }
  else if (match(substr(diagram, index(diagram, "](") + 1), /[^] ()[]+[.](svg|png|webp)/)) {
    picture = substr(diagram, index(diagram, "](") + RSTART, RLENGTH) # the target of a link, or the bare name
    if (!shown[picture]) complain("the diagram is named but not shown: add ![what it shows](" picture ") to the text")
  }
  else if (diagram ~ /art-[0-9a-f]+/) complain("nobody outside your Ahto Term can open an art- id alone: export it into atlas/artifacts/diagrams and name the .svg")
  else complain("the Diagram line names no picture and gives no reason")
}'

for kind in prd rfc adr studies; do
  used=" "
  for f in atlas/"$kind"/*.md; do
    [ -e "$f" ] || continue
    count=$((count + 1))
    number=$(basename "$f" | sed -n 's/^\([0-9][0-9][0-9][0-9]\)-[a-z0-9][a-z0-9-]*\.md$/\1/p')
    if [ -z "$number" ]; then
      say "$f: the name must be four digits and a short name, like 0002-how-we-sign-in.md"
    else
      case "$used" in *" $number "*) say "$f: the number $number is used twice" ;; esac
      used="$used$number "
    fi
    status=$(field "$f" status)
    strict=1
    [ "$status" = draft ] && strict=0
    wrong=$(awk -v file="$f" -v number="$number" -v strict="$strict" -v allowed="$(statuses "$kind")" -v needs="$(sections "$kind")" "$look" "$f")
    [ -z "$wrong" ] || { echo "$wrong" | sed 's/^/  /'; bad=1; }

    # A link to a file of this project leads somewhere.
    # shellcheck disable=SC2013,SC2016 # links have no spaces; the backticks are Markdown's
    for link in $(sed 's/`[^`]*`//g' "$f" | grep -o ']([^) ]*)' | sed 's/^](//;s/)$//;s/#.*//' | grep -v ':' | sort -u); do
      [ -e "$(dirname "$f")/$link" ] || say "$f: the link $link leads nowhere"
    done

    # A record that takes the place of another one, and the other way round.
    before=$(field "$f" replaces)
    after=$(field "$f" replaced-by)
    for pair in "replaces $before replaced-by" "replaced-by $after replaces"; do
      # shellcheck disable=SC2086 # three words, on purpose
      set -- $pair
      [ $# -eq 3 ] && [ "$2" != none ] || continue
      other=$(find "atlas/${2%/*}" -name "${2##*/}-*.md" 2>/dev/null | sed -n 1p)
      if [ -z "$other" ]; then
        say "$f: '$1: $2' names no record; write it like adr/0001, or none"
      elif [ "$(field "$other" "$3")" != "$kind/$number" ]; then
        say "$f: '$1: $2', but $other does not say '$3: $kind/$number'"
      fi
    done
    if [ "$status" = replaced ] && [ "${after:-none}" = none ]; then say "$f: the status is replaced, but 'replaced-by:' names no record"; fi
    if [ "$status" != replaced ] && [ "${after:-none}" != none ]; then say "$f: 'replaced-by:' names a record, so the status must be replaced"; fi
  done
done

# A saved diagram is a picture and the .json it can be changed from, and some record shows it.
for f in atlas/artifacts/diagrams/*; do
  [ -f "$f" ] || continue
  name=$(basename "$f")
  case "$name" in
    *.svg) [ -e "${f%.svg}.json" ] || say "$f: ${name%.svg}.json is missing beside it, so nobody can change the diagram" ;;
    *.json) [ -e "${f%.json}.svg" ] || say "$f: ${name%.json}.svg is missing beside it, so nobody sees the diagram" ;;
  esac
  grep -qsF "/${name%.*}.svg" atlas/prd/*.md atlas/rfc/*.md atlas/adr/*.md atlas/studies/*.md || say "$f: no record shows this diagram"
done
if [ "$bad" = 0 ]; then echo "atlas: records checked: $count, all good"; else echo "atlas: please fix the lines above"; fi
exit "$bad"
