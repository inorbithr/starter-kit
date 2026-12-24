#!/bin/sh
# Tests for the scripts of this kit. Works in a temporary folder and leaves nothing behind.
kit=$(cd "$(dirname "$0")/.." && pwd -P)
work=$(mktemp -d) || exit 1
trap 'rm -rf "$work"' EXIT
passed=0
failed=0
covered=
# covers <script>...: the tests below are of these. At the end a script that nobody named fails.
covers() { covered="$covered $*"; }
# Nothing of the run or the machine around the tests reaches them.
unset CI CI_BASE GITHUB_ACTIONS GITHUB_EVENT_NAME MISE_LOCKED MISE_LOCKED_SCOPES
# Some cases run the real programs of mise.toml. The copies of the kit below are trusted for this
# run only, so that nothing is written down about them.
command -v mise > /dev/null || { echo "The tests need mise: https://mise.jdx.dev/installing-mise.html" >&2; exit 2; }
export MISE_TRUSTED_CONFIG_PATHS="$work"
# And without the programs that you have for yourself.
export MISE_CONFIG_DIR="$work/no-config"
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=Test GIT_AUTHOR_EMAIL=test@example.com GIT_COMMITTER_NAME=Test GIT_COMMITTER_EMAIL=test@example.com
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

covers scripts/check-atlas.sh

covers scripts/new-record.sh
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
covers scripts/add-to.sh
mkdir "$work/mine"; git -C "$work/mine" init -q; echo "mine" > "$work/mine/AGENTS.md"
if (cd "$kit" && scripts/add-to.sh "$work/mine") > "$work/first"; then ok; else no "add-to.sh" "$(cat "$work/first")"; fi
same "a file that is there stays" "$(cat "$work/mine/AGENTS.md")" mine
if "$work/mine/scripts/check-atlas.sh" > "$work/out"; then ok; else no "the copy passes its own check" "$(cat "$work/out")"; fi
if (cd "$kit" && scripts/add-to.sh "$work") > /dev/null; then no "a folder that is no repository"; else ok; fi
if (cd "$kit" && scripts/add-to.sh) > /dev/null; then no "add-to.sh without a folder"; else ok; fi
if (cd "$kit" && scripts/add-to.sh "$work/nowhere") > /dev/null; then no "a folder that is not there"; else ok; fi
if (cd "$kit" && scripts/add-to.sh "$kit") > /dev/null; then no "the kit into itself"; else ok; fi
same "the kit's own checks stay here" "$(grep -c '"kit-' "$work/mine/ci/checks.json")" 0
if python3 -m json.tool "$work/mine/ci/checks.json" > /dev/null; then ok; else no "the copied checks.json can be read" ""; fi
for f in $(cd "$kit" && git ls-files .github/workflows/security.yml .github/workflows/merge.yml .github/workflows/conflicts.yml \
  .github/PULL_REQUEST_TEMPLATE.md 'scripts/ci-*'); do
  if cmp -s "$kit/$f" "$work/mine/$f"; then ok; else no "$f is copied as it is" ""; fi
done
same "no other file of .github" "$(cd "$work/mine" && find .github -type f | LC_ALL=C sort)" ".github/PULL_REQUEST_TEMPLATE.md
.github/workflows/ci.yml
.github/workflows/conflicts.yml
.github/workflows/merge.yml
.github/workflows/security.yml"
same "a person merges in a copy" "$(grep '"merge":' "$work/mine/ci/merge.json")" '  "merge": "person",'
same "the same rule files as here" "$(grep -v '"merge":' "$work/mine/ci/merge.json")" "$(grep -v '"merge":' "$kit/ci/merge.json")"
same "no record about the kit itself" "$(cd "$work/mine/atlas" && find adr artifacts -type f 2> /dev/null)" adr/0001-decisions-live-beside-the-code.md
case "$(cat "$work/first")" in *"Write it into .github/CODEOWNERS"*) ok ;; *) no "it asks for an owner" "$(cat "$work/first")" ;; esac
for f in CONTRIBUTING.md SECURITY.md CODE_OF_CONDUCT.md; do
  if [ -e "$work/mine/$f" ]; then no "$f stays here" ""; else ok; fi
done
same "the kit's job stays here" "$(grep -ci -e macos -e '# kit>' -e '# <kit' "$work/mine/.github/workflows/ci.yml")" 0
same "a start for docs" "$(sed -n 1p "$work/mine/docs/README.md")" "# Docs"
(cd "$kit" && scripts/add-to.sh "$work/mine") > "$work/out"
case "$(cat "$work/out")" in *"0 copied, "*) ok ;; *) no "a second run copies nothing" "$(cat "$work/out")" ;; esac
# A project without a mise.toml gets one, without what only the kit needs.
same "no tool or task of the kit alone" "$(grep -cE '^(rust|shellcheck|java) |tasks\.(test|add|"tools:build")|kit>' "$work/mine/mise.toml")" 0
same "nor in its lock" "$(grep -cE 'tools\.(rust|shellcheck)[].]' "$work/mine/mise.lock")" 0
# Every program it names is in its lock, or the real mise would say no.
locked() { (cd "$1" && MISE_LOCKED=1 mise install --dry-run 2>&1); }
if out=$(locked "$work/mine"); then ok; else no "a new project: every program is locked" "$out"; fi
rm -rf "$work/theirs"; mkdir "$work/theirs"; git -C "$work/theirs" init -q
printf '[tools]\n' > "$work/theirs/mise.toml"; cp "$work/theirs/mise.toml" "$work/theirs.toml"
(cd "$kit" && scripts/add-to.sh "$work/theirs") > "$work/out"
if cmp -s "$work/theirs.toml" "$work/theirs/mise.toml"; then ok; else no "their mise.toml is not changed" ""; fi
if [ -e "$work/theirs/mise.lock" ]; then no "no lock is put beside their mise.toml" ""; else ok; fi
beside=$work/theirs/.config/mise/conf.d/starter-kit.toml
same "the programs come beside it, without settings for theirs" "$(grep -c -e '^ahto = "0' -e '^\[settings\]' -e '^\[tool_config\]' "$beside")" 1
if out=$(locked "$work/theirs"); then ok; else no "beside their mise.toml: every program is locked" "$out"; fi
case "$(cd "$work/theirs" && mise tasks ls 2>&1)" in *check*specs*) ok ;; *) no "the tasks come with it" "$(cd "$work/theirs" && mise tasks ls 2>&1)" ;; esac
(cd "$kit" && scripts/add-to.sh "$work/theirs") > "$work/out"
case "$(cat "$work/out")" in *"0 copied, "*) ok ;; *) no "beside theirs, a second run copies nothing" "$(cat "$work/out")" ;; esac
# A lock that is theirs stays, and the script says what is left to do.
rm "$work/theirs/.config/mise/mise.lock"; echo '# theirs' > "$work/theirs/.config/mise/mise.lock"
(cd "$kit" && scripts/add-to.sh "$work/theirs") > "$work/out"
case "$(cat "$work/out")" in *'Run "mise lock"'*) ok ;; *) no "a lock of theirs: says to lock" "$(cat "$work/out")" ;; esac

# add-to.sh --small: the instructions and the records, and nothing that runs by itself.
for d in small whole; do mkdir "$work/$d"; git -C "$work/$d" init -q; done
(cd "$kit" && scripts/add-to.sh --small "$work/small") > "$work/out" || no "add-to.sh --small" "$(cat "$work/out")"
few=$(grep -c '^copied ' "$work/out")
case "$(cat "$work/out")" in *"run it again without --small"*) ok ;; *) no "the small start says how to get the rest" "$(cat "$work/out")" ;; esac
same "no rules, tools, CI or mise" "$(cd "$work/small" && find .ahto .github ci mise.toml mise.lock .config 'scripts/ci-exec.sh' 2> /dev/null)" ""
if "$work/small/scripts/check-atlas.sh" > "$work/out" && "$work/small/scripts/check-docs.sh" >> "$work/out"; then ok; else no "the small copy passes its own checks" "$(cat "$work/out")"; fi
# What a copied page or script tells an agent to run is there.
for f in $(cd "$work/small" && grep -rhoE '(scripts/[a-z-]+[.](sh|mjs)|[.]mcp[.]json)' AGENTS.md CLAUDE.md atlas docs | sort -u); do
  if [ -e "$work/small/$f" ]; then ok; else no "the small copy names $f, which did not come" ""; fi
done
echo "changed by me" >> "$work/small/AGENTS.md"
(cd "$kit" && scripts/add-to.sh "$work/small") > "$work/out"
case "$(tail -n 1 "$work/small/AGENTS.md")" in "changed by me") ok ;; *) no "the rest leaves what is there" "" ;; esac
(cd "$kit" && scripts/add-to.sh "$work/whole") > "$work/out"
all=$(grep -c '^copied ' "$work/out")
same "small and then the rest is the whole" "$(cd "$work/small" && git ls-files -o | LC_ALL=C sort)" "$(cd "$work/whole" && git ls-files -o | LC_ALL=C sort)"
# The numbers that the docs show are the real ones.
for n in "$few" "$all"; do
  if grep -q "^$n copied, 0 left alone[.]$" "$kit/docs/getting-started.md"; then ok; else no "docs/getting-started.md does not say: $n copied" ""; fi
done
# .ahto/term/local/ is nobody else's, and the project's .gitignore is not needed for it.
if git -C "$work/whole" check-ignore -q .ahto/term/local/x; then ok; else no "local/ is ignored in a project" ""; fi
if git -C "$kit" check-ignore -q .ahto/term/local/x; then ok; else no "local/ is ignored in the kit" ""; fi
same "nothing to add to .gitignore" "$(grep -cE 'Add this line|does not name' "$work/out")" 0
rm -rf "$work/whole"; mkdir -p "$work/whole/.ahto/term"; git -C "$work/whole" init -q
echo "notes" > "$work/whole/.ahto/term/.gitignore"
(cd "$kit" && scripts/add-to.sh "$work/whole") > "$work/out"
same "their .gitignore there stays" "$(cat "$work/whole/.ahto/term/.gitignore")" notes
case "$(cat "$work/out")" in *"does not name local/"*) ok ;; *) no "and it is said that local/ is not ignored" "$(cat "$work/out")" ;; esac

# check-docs.sh
covers scripts/check-docs.sh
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
covers scripts/run-tool.mjs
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

covers scripts/spec-check.sh
# spec-check.sh, as far as it goes without Java
mkdir "$work/bin"; printf '#!/bin/sh\necho "java version \\"1.8.0_1\\"" >&2\n' > "$work/bin/java"; chmod +x "$work/bin/java"
spec() { (PATH="$work/bin:$PATH" "$kit/scripts/spec-check.sh" "$@" 2>&1; echo "ends with $?"); }
case "$(spec "$kit/examples/breadbox")" in *"Java 11 or newer"*"ends with 2") ok ;; *) no "an old Java" "$(spec "$kit/examples/breadbox")" ;; esac
same "no specs" "$(spec "$work/mine")" "specs: none here, nothing to check
ends with 0"

# The CI scripts. Each case runs a copy in a small repository of its own.
# run <command>: what it said is in $out, what it ended with in $code.
run() { out=$("$@" 2>&1); code=$?; }
# is <name> <ends with> [words that it says]
is() {
  if [ "$code" != "$2" ]; then no "$1: ended with $code, not $2" "$out"; return; fi
  case "$out" in *"${3:-}"*) ok ;; *) no "$1: does not say: $3" "$out" ;; esac
}
repo() {
  r=$work/r; rm -rf "$r"; mkdir -p "$r/scripts" "$r/ci"
  git -C "$r" init -q; git -C "$r" symbolic-ref HEAD refs/heads/main
  cp "$kit"/scripts/ci-* "$r/scripts/"; cp "$kit/ci/merge.json" "$r/ci/"; cp "$kit/mise.toml" "$kit/mise.lock" "$r/"; mkdir "$r/wasm"; cp "$kit/wasm/rust-toolchain.toml" "$r/wasm/"
  printf '.cache/\n__pycache__/\n' > "$r/.gitignore"
}
commit() { git -C "$r" add -A && git -C "$r" commit -q --allow-empty -m "$1"; }
# stub <script>: stands in for scripts/ci-exec.sh, so that a case needs no download.
stub() { printf '#!/bin/sh\n%s\n' "$1" > "$r/scripts/ci-exec.sh"; chmod +x "$r/scripts/ci-exec.sh"; }

covers scripts/ci-base.sh
repo; commit one; run "$r/scripts/ci-base.sh"; same "no main of origin: nothing" "$code:$out" "0:"
one=$(git -C "$r" rev-parse HEAD); git -C "$r" update-ref refs/remotes/origin/main "$one"
run "$r/scripts/ci-base.sh"; same "on main itself: nothing" "$code:$out" "0:"
commit two; run "$r/scripts/ci-base.sh"; same "a change starts at main" "$code:$out" "0:$one"
run env CI_BASE="$one" "$r/scripts/ci-base.sh"; same "what CI names" "$code:$out" "0:$one"
run env CI_BASE=0000000000000000000000000000000000000000 "$r/scripts/ci-base.sh"; same "a commit that is not there" "$code:$out" "0:"

covers scripts/ci-merge-markers.sh
repo; printf 'A heading\n=======\n' > "$r/a.md"; commit one
run "$r/scripts/ci-merge-markers.sh"; is "no marks, and a Markdown heading" 0
for mark in '<<<<<<<' '|||||||' '>>>>>>>'; do
  printf '%s other\n' "$mark" > "$r/b.txt"; commit "$mark"
  run "$r/scripts/ci-merge-markers.sh"; is "a $mark line" 1 "b.txt:1:"
done
printf '<<<<<<<\r\n' > "$r/b.txt"; commit crlf; run "$r/scripts/ci-merge-markers.sh"; is "a mark in a Windows file" 1
rm -rf "$r/.git"; run env GIT_CEILING_DIRECTORIES="$work" "$r/scripts/ci-merge-markers.sh"; is "no repository" 2

covers scripts/ci-todo.sh
for pair in go.mod:Go Cargo.toml:Rust package.json:Node pyproject.toml:Python requirements.txt:Python setup.py:Python; do
  repo; touch "$r/${pair%:*}"
  for what in build lint test; do
    run "$r/scripts/ci-todo.sh" $what; is "${pair%:*}: $what is not written yet" 1 "a ${pair#*:} project"
    case "$(echo "$out" | sed -n 1p)" in *"put your $what command into ci/checks.json"*) ok ;; *) no "${pair%:*}: the first line says what to do" "$out" ;; esac
    if echo "$out" | sed -n "s/^ *\({.*}\),*$/\1/p" | python3 -c 'import json, sys; assert json.load(sys.stdin)["name"] == sys.argv[1]' $what 2> /dev/null; then
      ok
    else no "${pair%:*}: the $what line to paste is JSON" "$out"; fi
  done
done
repo; run "$r/scripts/ci-todo.sh" test; is "no language: nothing to run" 0 "Nothing was checked"
run "$r/scripts/ci-todo.sh"; if [ "$code" != 0 ]; then ok; else no "ci-todo.sh without a word" "$out"; fi

covers scripts/ci-exec.sh
# First with a mise that only says what it was asked, then with the real one.
rm -rf "$work/fake"; mkdir -p "$work/fake"
printf '#!/bin/sh\necho "demo ran: $*"; exit "${DEMO_ENDS:-0}"\n' > "$work/fake/demo"
cat > "$work/fake/mise" <<EOF
#!/bin/sh
echo "mise \$* locked=\${MISE_LOCKED:-no} for=\${MISE_LOCKED_SCOPES:-all}" >> "$work/fake/asked"
case \$1 in
  install) [ "\$3" != unlocked ] ;;
  which) [ "\$3" != elsewhere ] && echo "$work/fake/demo" ;;
  exec) shift 2; exec "\$@" ;;
esac
EOF
chmod +x "$work/fake/mise" "$work/fake/demo"
repo
with_fake() { run env PATH="$work/fake:$PATH" "$r/scripts/ci-exec.sh" "$@"; }
with_fake demo one "two words"; is "runs what mise holds" 0 "demo ran: one two words"
same "installs, finds and runs, locked" "$(cat "$work/fake/asked")" "mise install --quiet demo locked=1 for=all
mise which --quiet demo locked=1 for=all
mise exec -- $work/fake/demo one two words locked=1 for=project"
DEMO_ENDS=1 with_fake demo; is "ends as the program ends" 1
with_fake unlocked; is "nothing runs when mise will not install it" 2
case "$out" in *"demo ran"*) no "it ran all the same" "$out" ;; *) ok ;; esac
with_fake elsewhere; is "nothing runs when mise does not hold it" 2
case "$out" in *"demo ran"*) no "it ran all the same" "$out" ;; *) ok ;; esac
with_fake; is "no program named" 2 usage
mkdir "$work/nomise"; ln -s "$(command -v dirname)" "$work/nomise/dirname"
run env PATH="$work/nomise" "$r/scripts/ci-exec.sh" gitleaks version; is "no mise" 2 "https://mise.jdx.dev/installing-mise.html"
same "no mise: one line" "$(echo "$out" | wc -l | tr -d ' ')" 1

# The real mise. A program of the same name on PATH must not take the place of one that is refused.
repo; printf '#!/bin/sh\necho "another program ran"\n' > "$work/fake/jq"; chmod +x "$work/fake/jq"
printf '\n[tools.jq]\nversion = "1.8.1"\n' >> "$r/mise.toml"
real() { run env PATH="$PATH:$work/fake" "$r/scripts/ci-exec.sh" "$@"; }
real jq --version; is "a program that is not locked" 2 "not in the lockfile"
case "$out" in *"another program ran"*) no "another one was run in its place" "$out" ;; *) ok ;; esac
# Folders of their own, so that the download happens here and is judged.
apart() { run env MISE_DATA_DIR="$work/apart/data" MISE_CACHE_DIR="$work/apart/cache" "$r/scripts/ci-exec.sh" "$@"; }
repo; sed 's/^checksum = "sha256:.*/checksum = "sha256:0000000000000000000000000000000000000000000000000000000000000000"/' "$kit/mise.lock" > "$r/mise.lock"
apart gitleaks version; is "a download with another sha256" 2 "Checksum mismatch"
repo; sed '/^checksum = /d' "$kit/mise.lock" > "$r/mise.lock"
apart gitleaks version; is "a lock without a sha256" 2 "No lockfile checksum"

# Whose programs the lock holds for. A person has a jq of their own that no lock here names.
# have <program> <version> <what it does>: it is installed for that person, without a download.
me=$work/me; mkdir -p "$me/.config/mise"; printf '[tools]\njq = "1.7.1"\n' > "$me/.config/mise/config.toml"
have() {
  mkdir -p "$me/.local/share/mise/installs/$1/$2"; printf '#!/bin/sh\n%s\n' "$3" > "$me/.local/share/mise/installs/$1/$2/$1"
  chmod +x "$me/.local/share/mise/installs/$1/$2/$1"
}
have jq 1.7.1 'echo "my own jq"'
as_me() { run env -i HOME="$me" PATH="$PATH" MISE_TRUSTED_CONFIG_PATHS="$work" "$@"; }
own_tools_stay() {
  as_me mise -C "$2" ls; is "$1: mise answers" 0 jq
  case "$out" in *WARN*) no "$1: a warning about the person's own programs" "$out" ;; *) ok ;; esac
  as_me mise -C "$2" which jq; is "$1: the person's own program is found" 0 "$me/.local/share/mise/installs/jq/1.7.1/jq"
}
repo; own_tools_stay "the kit" "$r"
own_tools_stay "a new project" "$work/mine"
# What their mise.toml names is theirs too: the kit does not lock it.
printf '[tools]\njq = "1.7.1"\n' > "$work/theirs/mise.toml"; : > "$me/.config/mise/config.toml"
own_tools_stay "beside their mise.toml" "$work/theirs"
printf '[tools]\njq = "1.7.1"\n' > "$me/.config/mise/config.toml"
# A program that a check starts finds the person's own ones. ci-exec.sh itself does not take one for the project's.
have gitleaks "$(sed -n 's/^gitleaks = "\(.*\)"/\1/p' "$kit/mise.toml")" jq
# The others would be fetched now, so this project has only that one.
sed '/^\[tools\]/,/^\[tasks/{/^\[/!{/^gitleaks/!d;};}' "$kit/mise.toml" > "$r/mise.toml"
as_me "$r/scripts/ci-exec.sh" gitleaks; is "a check finds the person's own program" 0 "my own jq"
case "$out" in *WARN*) no "ci-exec.sh warns about the person's own programs" "$out" ;; *) ok ;; esac
as_me "$r/scripts/ci-exec.sh" jq; is "the person's own program is not the project's" 2 "not in the lockfile"
case "$out" in *"my own jq"*) no "it was run all the same" "$out" ;; *) ok ;; esac
# Nor when a check calls ci-exec.sh again, or when your shell has the variable.
have gitleaks "$(sed -n 's/^gitleaks = "\(.*\)"/\1/p' "$kit/mise.toml")" "exec '$r/scripts/ci-exec.sh' jq"
as_me "$r/scripts/ci-exec.sh" gitleaks; is "the same from inside a check" 2 "not in the lockfile"
case "$out" in *"my own jq"*) no "it was run from inside a check" "$out" ;; *) ok ;; esac
as_me env MISE_LOCKED_SCOPES=project "$r/scripts/ci-exec.sh" jq; is "the same with the variable in the shell" 2 "not in the lockfile"

# By hand, without MISE_LOCKED: the project's programs are locked all the same.
sed '/^checksum = /d' "$kit/mise.lock" > "$r/mise.lock"; rm -rf "$me/.local/share/mise/installs/gitleaks"
for how in install 'exec -- true' 'run check'; do
  # shellcheck disable=SC2086 # the words of a command
  as_me mise -C "$r" $how; is "mise $how: a program without a sha256" 1 "No lockfile checksum"
done
printf '\n[tools.shfmt]\nversion = "3.12.0"\n' >> "$r/mise.toml"
as_me mise -C "$r" install shfmt; is "mise install: a program that is not locked" 1 "not in the lockfile"
# The one of a task. Nothing else is left in [tools], so that this one is asked for.
for d in mine theirs; do
  f=$work/$d/mise.toml; l=$work/$d/mise.lock
  [ $d = mine ] || { f=$beside; l=$work/theirs/.config/mise/mise.lock; }
  sed '/^\[tools\]/,/^$/d' "$f" > "$work/new" && cp "$work/new" "$f"
  sed '/^checksum = /d' "$kit/mise.lock" > "$l"
  as_me mise -C "$work/$d" run specs; is "$d: mise run specs: a Java without a sha256" 1 "No lockfile checksum"
done
same "nothing was fetched" "$(cd "$me/.local/share/mise/installs" && find . -name jq -prune -o -type f -print)" ""

# Without the variable, "mise exec" and "mise run" fetch what is missing with no lock at all. So a
# workflow or script that calls mise says it once, for all that follows, and nothing takes it back.
code_of() { grep -vE '^[[:space:]]*#' "$1"; }
locks() {
  [ "$(code_of "$1" | grep -cE 'MISE_LOCKED[^_A-Z]')" = 1 ] || return 1
  case $1 in
    *.yml) awk '/^[^ #]/ { top = /^env:/ } top && /^  MISE_LOCKED: "1"/ { found = 1 } END { exit !found }' "$1" ;;
    *) code_of "$1" | awk '/^export MISE_LOCKED=1$/ { said = 1 } /(^|[^[:alnum:]_.\/-])mise -*[a-z]/ && !/command -v|echo/ && !said { bad = 1 } END { exit bad || !said }' ;;
  esac
}
callers=
for f in $(cd "$kit" && git ls-files '.github/workflows/*.yml' '*.sh' ':!scripts/test.sh'); do
  case $f in
    *.yml) code_of "$kit/$f" | grep -qE '(^|[^[:alnum:]_])mise([^[:alnum:]_.]|$)' || continue ;;
    *) code_of "$kit/$f" | grep -v echo | grep -qE '(^|[^[:alnum:]_./-])mise -*[a-z]' || continue ;;
  esac
  callers="$callers $f"
  if locks "$kit/$f"; then ok; else no "$f calls mise and does not say MISE_LOCKED once, at the top" ""; fi
done
same "who calls mise" "$callers" " .github/workflows/ci.yml .github/workflows/security.yml scripts/ci-exec.sh"
# The guard itself: left out, only for one step, and taken back later.
ci=$kit/.github/workflows/ci.yml
sed '/^  MISE_LOCKED: /d' "$ci" > "$work/1.yml"
sed '/^  MISE_LOCKED: /d; s/mise exec -- npm ci/MISE_LOCKED=1 mise exec -- npm ci/' "$ci" > "$work/2.yml"
sed 's/mise exec -- npm ci/MISE_LOCKED=0 mise exec -- npm ci/' "$ci" > "$work/3.yml"
sed '/^export MISE_LOCKED/d' "$kit/scripts/ci-exec.sh" > "$work/1.sh"
awk '/^export MISE_LOCKED/ { next } { print } END { print "export MISE_LOCKED=1" }' "$kit/scripts/ci-exec.sh" > "$work/2.sh"
for f in 1.yml 2.yml 3.yml 1.sh 2.sh; do if locks "$work/$f"; then no "the guard lets $f through" ""; else ok; fi; done

covers scripts/ci-workflows.sh
repo; stub 'exit 1'; run "$r/scripts/ci-workflows.sh"; is "no workflows" 0 "No workflows here."
mkdir -p "$r/.github/workflows"
stub 'echo "ran $1"'; run "$r/scripts/ci-workflows.sh"; is "two clean answers" 0 "ran zizmor"
for tool in actionlint zizmor; do
  stub "echo \"ran \$1\"; [ \"\$1\" != $tool ]"; run "$r/scripts/ci-workflows.sh"; is "$tool finds something" 1 "ran zizmor"
done

covers scripts/ci-secrets.sh
# The real search, with the gitleaks of mise.lock.
# Put together now, so that no file of the kit holds something that looks like a key.
key="gh""p_$(python3 -c 'import random, string; print("".join(random.sample(string.ascii_letters + string.digits, 36)))')"
repo; echo hello > "$r/a.txt"; commit one
run "$r/scripts/ci-secrets.sh"; is "no key" 0
echo "token = \"$key\"" > "$r/a.txt"; commit key
run "$r/scripts/ci-secrets.sh"; is "a key" 1 "looks like a key"
case "$out" in *"$key"*) no "the key is not printed" "" ;; *) ok ;; esac
print=$(echo "$out" | sed -n 's/^Fingerprint: *//p')
echo hello > "$r/a.txt"; commit gone
run "$r/scripts/ci-secrets.sh"; is "a key that a later commit deleted" 1
git -C "$r" update-ref refs/remotes/origin/main HEAD; commit after
run "$r/scripts/ci-secrets.sh"; is "a key that was on main before this change" 0
git -C "$r" update-ref -d refs/remotes/origin/main
echo "$print" > "$r/.gitleaksignore"; commit ignore
run "$r/scripts/ci-secrets.sh"; is "a fingerprint that is set aside" 0
git clone -q --depth 1 "file://$r" "$work/shallow"
run "$work/shallow/scripts/ci-secrets.sh"; is "a shallow clone says so" 0 "shallow clone"
rm -rf "$work/shallow"
stub 'exit 2'; run "$r/scripts/ci-secrets.sh"; is "a search that could not run" 2

covers scripts/ci-dependencies.py
# In place of osv-scanner: each line of a file "lock" that starts with "bad" is a hole.
repo
cat > "$r/scripts/ci-exec.sh" <<'EOF'
#!/usr/bin/env python3
import json, os, sys
folder = sys.argv[-1]
lock = os.path.join(folder, "lock")
if os.path.exists(os.path.join(folder, "broken")):
    sys.exit(127)
if not os.path.exists(lock):
    sys.exit(128)
packages = [
    {"package": {"name": name, "version": "1.0.0", "ecosystem": "npm"}, "groups": [{"ids": ["HOLE-" + name]}],
     "vulnerabilities": [{"id": "HOLE-" + name, "affected": [{"package": {"name": name}, "ranges": [{"type": "SEMVER", "events": [{"fixed": "1.0.1"}]}]}]}]}
    for name in open(lock).read().split() if name.startswith("bad")
]
print(json.dumps({"results": [{"source": {"path": os.path.realpath(lock)}, "packages": packages}]}))
sys.exit(1 if packages else 0)
EOF
chmod +x "$r/scripts/ci-exec.sh"
deps() { run python3 "$r/scripts/ci-dependencies.py"; }
commit one; deps; is "no lock file" 0 "No new known hole"
echo good > "$r/lock"; commit two; deps; is "no hole" 0 "No new known hole"
echo bad-old >> "$r/lock"; commit three; deps; is "with nothing to compare with, every hole counts" 1 "lock: bad-old 1.0.0 (npm) has HOLE-bad-old, fixed in 1.0.1"
git -C "$r" update-ref refs/remotes/origin/main HEAD; echo more > "$r/a.txt"; commit four
deps; is "a hole that was there before" 0 "1 known holes were there before"
echo bad-new >> "$r/lock"; commit five; deps; is "a hole this change brings" 1 "has HOLE-bad-new"
touch "$r/broken"; deps; is "a scanner that could not look" 2 "nothing is known"

covers scripts/ci-local.sh
repo; stub 'exit 0'; printf '## Tested\n\n`scripts/test.sh` passes.\n' > "$work/good.md"; echo "Nothing to say." > "$work/bad.md"
commit one; run "$r/scripts/ci-local.sh"; is "checks pass, nothing to compare with" 0 "Ready to push."
git -C "$r" update-ref refs/remotes/origin/main HEAD; echo more > "$r/a.txt"; commit two
run "$r/scripts/ci-local.sh"; is "a change" 0 "Ready to push."
run "$r/scripts/ci-local.sh" --text "$work/good.md"; is "a change and its text" 0 "Ready to push."
run "$r/scripts/ci-local.sh" --text "$work/bad.md"; is "a text that does not say what was tested" 1 "CI would stop this."
echo x > "$r/b.txt"; run "$r/scripts/ci-local.sh"; is "work that is not committed" 0 "not committed"; rm "$r/b.txt"
run "$r/scripts/ci-local.sh" --text "$work/none.md"; is "a text file that is not there" 2 usage
run "$r/scripts/ci-local.sh" everything; is "a word it does not know" 2 usage
stub '[ "$2" = version ]'; commit red; run "$r/scripts/ci-local.sh" --text "$work/good.md"; is "a check that fails" 1 "CI would stop this."
stub 'exit 2'; commit no-ahto; run "$r/scripts/ci-local.sh"; is "no ahto to be had" 2

# The pull request's gate has its own cases. The template must pass it once it is filled in.
covers scripts/ci-pr.py scripts/ci-pr-test.py scripts/ci-merge.py scripts/ci-merge-test.py
run python3 "$kit/scripts/ci-pr-test.py"; is "the cases of ci-pr.py" 0
run python3 "$kit/scripts/ci-merge-test.py"; is "the cases of ci-merge.py" 0
repo; commit one; git -C "$r" update-ref refs/remotes/origin/main HEAD; echo x > "$r/a.txt"; commit two
template=$kit/.github/PULL_REQUEST_TEMPLATE.md
cd "$r" || exit 1
run python3 "$r/scripts/ci-pr.py" --base origin/main --text "$template"; is "the template as it is" 1 "Tested"
awk '{print} /^## Tested/{print "\n`scripts/test.sh` passes."}' "$template" > "$work/filled.md"
run python3 "$r/scripts/ci-pr.py" --base origin/main --text "$work/filled.md"; is "the template filled in" 0
cd "$work" || exit 1

# The copy: a new project, and one that has files of its own. Its own ci-local.sh is green.
for start in empty own mise; do
  rm -rf "$work/new"; mkdir "$work/new"; git -C "$work/new" init -q
  [ $start != mise ] || printf '[tools]\n' > "$work/new/mise.toml"
  if [ $start = own ]; then
    mkdir -p "$work/new/docs" "$work/new/src" "$work/new/.github"
    echo "# Mine" > "$work/new/AGENTS.md"; echo "# Mine" > "$work/new/README.md"; echo "# Docs" > "$work/new/docs/README.md"
    echo "hello" > "$work/new/src/hello.txt"; echo "node_modules/" > "$work/new/.gitignore"; echo "* @example" > "$work/new/.github/CODEOWNERS"
  fi
  run "$kit/scripts/add-to.sh" "$work/new"; is "$start project: add-to.sh" 0
  git -C "$work/new" add -A; git -C "$work/new" commit -q -m start
  run "$work/new/scripts/ci-local.sh"; is "$start project: its own ci-local.sh" 0 "Ready to push."
  [ $start != own ] || same "its own files stay" "$(cat "$work/new/AGENTS.md" "$work/new/.github/CODEOWNERS")" "# Mine
* @example"
done

# wasm/build.sh, with a cargo, a rustc and a uname that only answer
covers wasm/build.sh
w=$work/w; mkdir -p "$w/wasm/demo/src" "$w/wasm/shared/src" "$w/.ahto/term/tools/demo" "$work/rust"
cp "$kit/wasm/build.sh" "$kit/wasm/rust-toolchain.toml" "$w/wasm/"; touch "$w/wasm/demo/src/lib.rs" "$w/wasm/shared/src/lib.rs"
want=$(sed -n 's/^channel = "\(.*\)"/\1/p' "$kit/wasm/rust-toolchain.toml")
cat > "$work/rust/cargo" <<'EOF'
#!/bin/sh
[ -z "$CARGO_FAILS" ] || exit 101
mkdir -p "$CARGO_TARGET_DIR/wasm32-unknown-unknown/release"
printf '%s' "$MODULE" > "$CARGO_TARGET_DIR/wasm32-unknown-unknown/release/demo.wasm"
EOF
cat > "$work/rust/rustc" <<'EOF'
#!/bin/sh
case $1 in --version) echo "rustc $RUSTC_IS (test)" ;; *) echo /opt/rust ;; esac
EOF
printf '#!/bin/sh\necho "$UNAME_IS"\n' > "$work/rust/uname"
chmod +x "$work/rust/cargo" "$work/rust/rustc" "$work/rust/uname"
to=$w/.ahto/term/tools/demo/tool.wasm
# build <module's bytes> <system> <arguments>
build() {
  bytes=$1 system=$2; shift 2
  run env PATH="$work/rust:$PATH" CARGO_TARGET_DIR="$work/target" RUSTC_IS="$want" MODULE="$bytes" UNAME_IS="$system" "$w/wasm/build.sh" "$@"
}
build one "Linux x86_64"; is "a build" 0 "demo: 3 bytes"
same "writes the module" "$(cat "$to")" one
build one "Linux x86_64" --check; is "the same bytes" 0 "the same as the committed one"
build two "Linux x86_64" --check; is "other bytes, where they count" 1 "is not what this source builds"
build two "Darwin arm64" --check; is "other bytes on another system" 0 "this says nothing"
build two "Darwin arm64"; is "a build on another system says where to build" 0 "build them on Linux"
build "in /home/sam/project" "Linux x86_64"; is "a path of the machine in a module" 1 "a path of this machine"
build one "Linux x86_64" --fast; is "a word it does not know" 2 usage
run env PATH="$work/rust:$PATH" RUSTC_IS=1.0.0 "$w/wasm/build.sh"; is "another compiler" 2 "are built with Rust $want"
run env PATH="$work/rust:$PATH" RUSTC_IS="$want" CARGO_FAILS=1 "$w/wasm/build.sh"; is "a build that fails" 1
mkdir "$work/bare"; ln -s "$(command -v dirname)" "$work/bare/dirname"
run env PATH="$work/bare" "$w/wasm/build.sh"; is "no Rust" 2 "needs Rust"

# docs/img/draw.mjs, when Node is there
covers docs/img/draw.mjs
if command -v node > /dev/null; then
  run node "$kit/docs/img/draw.mjs" --check; is "the committed pictures are what draw.mjs draws" 0
  rm -rf "$work/img"; cp -R "$kit/docs/img" "$work/img"
  echo '<!-- by hand -->' >> "$work/img/scene-wide-dark.svg"
  run node "$work/img/draw.mjs" --check; is "a picture changed by hand" 1 "scene-wide-dark.svg is not what"
  rm "$work/img/scene-wide-dark.svg"; run node "$work/img/draw.mjs" --check; is "a picture that is missing" 1 "scene-wide-dark.svg"
  run node "$work/img/draw.mjs"; is "draws them again" 0
  if cmp -s "$work/img/scene-wide-dark.svg" "$kit/docs/img/scene-wide-dark.svg"; then ok; else no "the same picture again" ""; fi
fi

# Every script has tests above. The examples have their own.
# untested <file>...: those of them that are scripts and that no "covers" names.
untested() {
  for f in "$@"; do
    case $f in
      examples/* | scripts/test.sh) continue ;;
      *.sh | *.py | *.mjs | *.js) ;;
      *) [ "$(head -c 2 "$kit/$f" 2> /dev/null | tr -d '\0')" = '#!' ] || continue ;;
    esac
    case " $covered " in *" $f "*) ;; *) echo "$f" ;; esac
  done
}
# shellcheck disable=SC2046 # no file of the kit has a space in its name
same "scripts without a test" "$(untested $(cd "$kit" && git ls-files --cached --others --exclude-standard))" ""
same "a new script is found" "$(untested scripts/new-thing.sh)" scripts/new-thing.sh
for f in $covered; do [ -f "$kit/$f" ] || no "$f has tests here and is gone" ""; done

echo "scripts: $passed passed, $failed failed"
[ "$failed" = 0 ]
