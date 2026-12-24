#!/bin/sh
# Copies this kit into a project. Never writes over a file that is there.
#   scripts/add-to.sh ~/code/my-project
#   scripts/add-to.sh --small ~/code/my-project    the instructions and the records, no rules, tools or CI
small=
[ "${1:-}" != --small ] || { small=1; shift; }
[ $# -eq 1 ] || { echo "usage: scripts/add-to.sh [--small] <your project's folder>"; exit 2; }
to=$(cd "$1" 2>/dev/null && pwd -P) || { echo "There is no folder $1"; exit 2; }
cd "$(dirname "$0")/.." || exit 1
[ "$to" != "$(pwd -P)" ] || { echo "That is the kit itself."; exit 2; }
[ -e "$to/.git" ] || { echo "$to is not the top folder of a git repository. Run 'git init' there first."; exit 2; }
copied=0
kept=0
# add <file in the kit> [its name in the project]
add() {
  into=${2:-$1}
  if [ -e "$to/$into" ] || [ -L "$to/$into" ]; then
    echo "kept    $into (yours)"
    kept=$((kept + 1))
  else
    mkdir -p "$to/$(dirname "$into")" && cp "$1" "$to/$into" || exit 1
    echo "copied  $into"
    copied=$((copied + 1))
  fi
}
# mise.toml and mise.lock, without what stands between "# kit>" and "# <kit" and its programs.
# A project that has a setting of mise of its own keeps it as it is: ours is read beside it.
mise_files() {
  own=
  for f in mise.toml .mise.toml mise/config.toml .mise/config.toml .config/mise.toml .config/mise/config.toml \
    .config/mise/conf.d .tool-versions; do
    [ ! -e "$to/$f" ] || own=$f
  done
  settings=mise.toml
  lock=mise.lock
  if [ -n "$own" ] && ! grep -qs '^ahto = "github:inorbithr/ahto"$' "$to/mise.toml"; then
    settings=.config/mise/conf.d/starter-kit.toml
    lock=.config/mise/mise.lock
  fi
  part=$(mktemp) || exit 1
  sed '/# kit>/,/# <kit/d' mise.toml > "$part"
  # These two would hold for their programs too. scripts/ci-exec.sh locks ours without them.
  if [ "$settings" != mise.toml ]; then
    sed '/^# A program that mise.lock/,/^$/d' "$part" > "$part.2" && mv "$part.2" "$part"
  fi
  chmod 644 "$part" && add "$part" "$settings"
  awk '/^\[\[?tools\./ { skip = /tools\.(rust|shellcheck)[].]/ } !skip' mise.lock > "$part"
  if [ -e "$to/$lock" ] && ! cmp -s "$part" "$to/$lock"; then
    echo "Run \"mise lock\" in your project and commit $lock: what is new has no sha256 there yet."
  fi
  add "$part" "$lock"
  rm -f "$part"
  [ "$own" != .tool-versions ] ||
    echo "A program that both your .tool-versions and $settings name now has the version of $settings."
}
# What git knows, without what is about the kit itself: its README, license, docs and examples.
# First what the small start has, then what only the whole kit brings.
set -- AGENTS.md CLAUDE.md .mcp.json atlas scripts/check-atlas.sh scripts/check-docs.sh scripts/new-record.sh \
  scripts/spec-check.sh
[ -n "$small" ] || set -- "$@" .ahto scripts/run-tool.mjs ci 'scripts/ci-*' ':!ci/checks.json' ':!ci/merge.json' \
  .github/workflows/security.yml .github/workflows/merge.yml .github/workflows/conflicts.yml .github/PULL_REQUEST_TEMPLATE.md
# Of the kit's own records only the first is meant for everybody.
set -- "$@" ':!atlas/adr' ':!atlas/artifacts'
git ls-files -- "$@" | {
  while IFS= read -r f; do add "$f"; done
  add atlas/adr/0001-decisions-live-beside-the-code.md
  if [ -z "$small" ]; then
    # The checks named kit- are about the kit itself.
    checks=$(mktemp) && grep -v '"name": "kit-' ci/checks.json > "$checks" && chmod 644 "$checks" && add "$checks" ci/checks.json
    # A person merges, until somebody in the project decides otherwise.
    sed 's/"merge": "author"/"merge": "person"/' ci/merge.json > "$checks" && chmod 644 "$checks" && add "$checks" ci/merge.json
    rm -f "$checks"
    # The rest of .github is about the kit itself. So is what stands between "# kit>" and "# <kit" here.
    flow=$(mktemp) && sed '/# kit>/,/# <kit/d' .github/workflows/ci.yml > "$flow" && chmod 644 "$flow" && add "$flow" .github/workflows/ci.yml
    rm -f "$flow"
    mise_files
  fi
  # A project that has docs keeps its own way in.
  [ -d "$to/docs" ] || add atlas/templates/docs.md docs/README.md
  echo
  echo "$copied copied, $kept left alone."
} || exit 1
if [ -n "$small" ]; then
  echo "This is the small start: the instructions, the records and their checks."
  echo "For the rules, the tools and CI, run it again without --small: scripts/add-to.sh \"$to\""
  echo "Next: write your build and test commands into AGENTS.md."
  exit 0
fi
# .ahto/term/.gitignore keeps local/ to yourself. A project may have one of its own there.
git -C "$to" check-ignore -q --no-index .ahto/term/local/x ||
  echo "Your .ahto/term/.gitignore does not name local/. Add that line: what is in it is yours alone."
[ -e "$to/.github/CODEOWNERS" ] || [ -e "$to/CODEOWNERS" ] || [ -e "$to/docs/CODEOWNERS" ] ||
  echo "Who says yes to a change of the rules? Write it into .github/CODEOWNERS: * @your-name"
echo "Next: write your build and test commands into AGENTS.md, and build, lint and test into ci/checks.json."
echo "In a Go, Rust, Node or Python project CI stays red until they are there."
