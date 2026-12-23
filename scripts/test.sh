#!/bin/sh
# Tests for the scripts of this kit. Works in a temporary folder and leaves nothing behind.
kit=$(cd "$(dirname "$0")/.." && pwd -P)
work=$(mktemp -d) || exit 1
trap 'rm -rf "$work"' EXIT
passed=0
failed=0
ok() { passed=$((passed + 1)); }
no() { failed=$((failed + 1)); echo "FAILED  $1"; [ -z "$2" ] || echo "$2" | sed 's/^/        /'; }

fresh() { rm -rf "$work/p" && mkdir "$work/p" && cp -R "$kit/examples/breadbox/atlas" "$work/p/atlas"; }
prd=atlas/prd/0001-fewer-forgotten-orders.md
rfc=atlas/rfc/0001-a-reminder-job-beside-the-shop.md
adr=atlas/adr/0001-reminders-go-out-by-e-mail.md
study=atlas/studies/0001-how-long-do-500-reminders-take.md
edit() { sed "$2" "$work/p/$1" > "$work/new" && cp "$work/new" "$work/p/$1"; }

# good <name>: the records pass.   bad <name> <words>: they do not, and the reason holds the words.
good() {
  if out=$("$kit/scripts/check-atlas.sh" "$work/p"); then ok; else no "$1" "$out"; fi
}
bad() {
  if out=$("$kit/scripts/check-atlas.sh" "$work/p"); then no "$1: it passed" ""; return; fi
  if [ "$(echo "$out" | grep -c '^  ')" -gt "${3:-1}" ]; then no "$1: more than one reason" "$out"; return; fi
  case "$out" in *"$2"*) ok ;; *) no "$1: another reason" "$out" ;; esac
}

fresh; good "the examples"
fresh; edit $prd '/^## Nice to have/,/^## Not part/{/^## Not part/!d;}'; good "an optional section may go"
fresh; edit $adr 's/^status: .*/status: draft/;/^We send/d'; good "a draft may have an empty section"
fresh; mkdir "$work/p/atlas/notes"; echo hello > "$work/p/atlas/notes/x.md"; good "other folders are left alone"

fresh; edit $prd 1d; bad "no front matter" "the first line must be ---"
fresh; edit $prd '/^owner:/d'; bad "no owner" '"owner:" is missing'
fresh; edit $adr 's/^status: .*/status: done/'; bad "a status of another kind" 'the status "done" is not one of'
fresh; edit $rfc 's/^date: .*/date: 5 March/'; bad "a date in words" "written like 2026-01-31"
fresh; edit $rfc 's/^number: .*/number: 0002/'; bad "another number" "in the file name it is 0001"
fresh; edit $rfc 's/^# .*/# Something else/'; bad "another heading" "are not the same"
fresh; edit $rfc 's/^tasks: .*/tasks: breadbox-42/'; bad "tasks without brackets" "is a list in brackets"
fresh; cp "$work/p/$adr" "$work/p/atlas/adr/0001-again.md"; bad "a number used twice" "used twice"
fresh; mv "$work/p/$adr" "$work/p/atlas/adr/Reminders.md"; bad "a file name without a number" "four digits"
fresh; edit $rfc '/^## Rolling out/,/^## How it is/{/^## How it is/!d;}'; bad "no way back" 'Rolling out and taking back" is missing'
fresh; edit $adr '/^We send/d'; bad "an accepted decision that is empty" '"Decision" is empty'
fresh; edit $adr 's/^We send.*/<!-- later -->/'; bad "only a comment in it" '"Decision" is empty'
fresh; edit $adr '/^[23]\. /d'; bad "one option only" "two options or more"
fresh; edit $prd 's/^  Check: .*crash.*//;s/^  Check: .test_second_run.*/  Later./'; bad "a must-have without a check" "M2 does not say how"
fresh; edit $prd 's/\*\*M3\*\*/**M5**/'; bad "must-haves out of order" "numbered in order"
fresh; edit $study '/^Diagram:/d'; bad "no Diagram line" "Diagram line is missing"
fresh; edit $study 's/^Diagram: .*/Diagram: none/'; bad "no reason on the Diagram line" "gives no reason"
fresh; edit $study 's/^Diagram: .*/Diagram: below/'; bad "below, but nothing there" "no Mermaid drawing"
fresh; edit $study 's/^Diagram: .*/Diagram: art-0123456789abcdef0123/'; bad "an art- id alone" "export it into atlas/artifacts/diagrams"
pictures=atlas/artifacts/diagrams
fresh; edit $rfc 's/^Diagram: \(.*\)/Diagram: \1 (art-0123456789abcdef0123)/'; good "an art- id beside the file"
fresh; edit $rfc 's/^Diagram: .*(\(.*\))/Diagram: \1/'; good "the bare file name"
fresh; edit $rfc 's/^!\[A timer.*/A timer starts it./'; bad "named, not shown" "named but not shown" 3
fresh; rm "$work/p/$pictures/one-reminder-and-a-crash.svg"; bad "a picture that is not there" "leads nowhere" 2
fresh; rm "$work/p/$pictures/one-reminder-and-a-crash.json"; bad "a picture without its .json" "nobody can change the diagram"
fresh; touch "$work/p/$pictures/old.svg" "$work/p/$pictures/old.json"; bad "a picture nobody shows" "no record shows this diagram" 2
fresh; edit $adr 's/0001-a-reminder-job/0009-a-reminder-job/'; bad "a link to nothing" "leads nowhere"
fresh; edit $study 's/^Diagram: .*/Diagram: none, not drawn yet/'; bad "finished, not drawn" "draw it"
fresh; edit $adr 's/^replaces: .*/replaces: adr\/0009/'; bad "replaces what is not there" "names no record"
fresh; edit $adr 's/^status: .*/status: replaced/'; bad "replaced by nothing" "'replaced-by:' names no record"

second() {
  sed 's/^number: .*/number: 0002/;s/^replaces: .*/replaces: adr\/0001/' "$work/p/$adr" > "$work/p/atlas/adr/0002-text-messages-after-all.md"
}
fresh; second; bad "only the new one says it" "does not say 'replaced-by: adr/0002'"
fresh; second; edit $adr 's/^replaced-by: .*/replaced-by: adr\/0002/;s/^status: .*/status: replaced/'; good "both say it"

# new-record.sh, in a copy of the kit's own files
fresh; rm -rf "$work/p"; mkdir -p "$work/p/scripts" "$work/p/atlas"
cp "$kit/scripts/new-record.sh" "$kit/scripts/check-atlas.sh" "$work/p/scripts/"
cp -R "$kit/atlas/templates" "$work/p/atlas/"
new() { (cd "$work" && "$work/p/scripts/new-record.sh" "$@"); }
same() { if [ "$2" = "$3" ]; then ok; else no "$1" "expected $3, got $2"; fi; }
same "the first record" "$(new adr "How we sign in")" atlas/adr/0001-how-we-sign-in.md
same "the next number" "$(new adr 'A "quoted" title & more: 100 %')" atlas/adr/0002-a-quoted-title-more-100.md
touch "$work/p/atlas/adr/0041-old.md"; same "after a gap" "$(new adr Next)" atlas/adr/0042-next.md; rm "$work/p/atlas/adr/0041-old.md"
same "a study" "$(new study "How fast is it?")" atlas/studies/0001-how-fast-is-it.md
same "each kind counts for itself" "$(new prd Wanted; new rfc Built)" "atlas/prd/0001-wanted.md
atlas/rfc/0001-built.md"
good "new records pass as drafts"
if new adr "???" > /dev/null; then no "a title without letters"; else ok; fi
if new memo "Hello" > /dev/null; then no "an unknown kind"; else ok; fi
if new adr > /dev/null; then no "no title"; else ok; fi
for f in "$work"/p/atlas/*/0001-*.md; do
  case "$f" in */studies/*) state="done" ;; *) state=accepted ;; esac
  sed "s/^status: .*/status: $state/" "$f" > "$work/new"; cp "$work/new" "$f"
done
bad "an empty template is not a finished record" "is empty" 99

# add-to.sh
mkdir "$work/mine"; git -C "$work/mine" init -q; echo "mine" > "$work/mine/AGENTS.md"
if (cd "$kit" && scripts/add-to.sh "$work/mine") > "$work/out"; then ok; else no "add-to.sh" "$(cat "$work/out")"; fi
same "a file that is there stays" "$(cat "$work/mine/AGENTS.md")" mine
if "$work/mine/scripts/check-atlas.sh" > "$work/out"; then ok; else no "the copy passes its own check" "$(cat "$work/out")"; fi
if (cd "$kit" && scripts/add-to.sh "$work") > /dev/null; then no "a folder that is no repository"; else ok; fi
same "the kit's own checks stay here" "$(grep -c '"kit-' "$work/mine/ci/checks.json")" 0
if python3 -m json.tool "$work/mine/ci/checks.json" > /dev/null; then ok; else no "the copied checks.json can be read" ""; fi
for f in $(cd "$kit" && git ls-files .github 'scripts/ci-*'); do
  if cmp -s "$kit/$f" "$work/mine/$f"; then ok; else no "$f is copied as it is" ""; fi
done
same "a start for docs" "$(sed -n 1p "$work/mine/docs/README.md")" "# Docs"
(cd "$kit" && scripts/add-to.sh "$work/mine") > "$work/out"
case "$(cat "$work/out")" in *"0 copied, "*) ok ;; *) no "a second run copies nothing" "$(cat "$work/out")" ;; esac

# check-docs.sh
page() { mkdir -p "$work/mine/docs" && cat > "$work/mine/docs/$1"; }
docs() { "$work/mine/scripts/check-docs.sh" 2>&1; }
finds() { case "$(docs)" in *"$2"*) ok ;; *) no "$1" "$(docs)" ;; esac; }
finds "the start for docs" "pages checked: 1, all good"
printf '# Docs\n\n[Start](start.md) and [back](start.md#the-way-back)\n' | page README.md
# shellcheck disable=SC2016 # the backticks are Markdown's
printf '# Start\n\n## The way back\n\n```\n[code](is-no-link.md)\n```\n' | page start.md; finds "two good pages" "pages checked: 2, all good"
printf '# Lost\n' | page lost.md; finds "a page that nobody finds" "docs/lost.md: no page that starts at"; rm "$work/mine/docs/lost.md"
printf '# Start\n\n[gone](gone.md)\n' | page start.md; finds "a dead link" "docs/start.md:3: the link gone.md leads nowhere"
finds "a heading that is gone" "docs/README.md:3: there is no heading #the-way-back in docs/start.md"

# run-tool.mjs, when Node is there
if command -v node > /dev/null; then
  tool() { node "$work/mine/scripts/run-tool.mjs" "$@" 2>&1; echo "ends with $?"; }
  case "$(tool undo-check command='git status')" in *'"ok": true'*"ends with 0") ok ;; *) no "a command that is fine" "$(tool undo-check command='git status')" ;; esac
  case "$(tool undo-check command='git reset --hard')" in *'"ok": false'*"ends with 1") ok ;; *) no "one that is not" "" ;; esac
  case "$(tool nothing)" in *"There is no tool nothing"*"ends with 2") ok ;; *) no "a tool that is not there" "$(tool nothing)" ;; esac
  push="diff --git a/a.py b/a.py
--- a/a.py
+++ b/a.py
@@ -1 +1,2 @@
 x = 1
+breakpoint()"
  case "$(tool push-check diff="$push")" in *"a.py:2 still has breakpoint() from debugging"*"ends with 1") ok ;; *) no "a breakpoint" "$(tool push-check diff="$push")" ;; esac
  printf 'allow = ["*.py"]\n' > "$work/mine/.ahto/push-check.toml"
  case "$(tool push-check diff="$push")" in *'"ok": true'*"ends with 0") ok ;; *) no "the project's own rules" "$(tool push-check diff="$push")" ;; esac
fi

# spec-check.sh, as far as it goes without Java
mkdir "$work/bin"; printf '#!/bin/sh\necho "java version \\"1.8.0_1\\"" >&2\n' > "$work/bin/java"; chmod +x "$work/bin/java"
spec() { (PATH="$work/bin:$PATH" "$kit/scripts/spec-check.sh" "$@" 2>&1; echo "ends with $?"); }
case "$(spec "$kit/examples/breadbox")" in *"Java 11 or newer"*"ends with 2") ok ;; *) no "an old Java" "$(spec "$kit/examples/breadbox")" ;; esac
same "no specs" "$(spec "$work/mine")" "specs: none here, nothing to check
ends with 0"

echo "scripts: $passed passed, $failed failed"
[ "$failed" = 0 ]
