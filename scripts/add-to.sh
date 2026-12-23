#!/bin/sh
# Copies this kit into a project. Never writes over a file that is there.
#   scripts/add-to.sh ~/code/my-project
[ $# -eq 1 ] || { echo "usage: scripts/add-to.sh <your project's folder>"; exit 2; }
to=$(cd "$1" 2>/dev/null && pwd -P) || { echo "There is no folder $1"; exit 2; }
cd "$(dirname "$0")/.." || exit 1
[ "$to" != "$(pwd -P)" ] || { echo "That is the kit itself."; exit 2; }
[ -e "$to/.git" ] || { echo "$to is not the top folder of a git repository. Run 'git init' there first."; exit 2; }
copied=0
kept=0
# What git knows, without the kit's own README and license.
git ls-files -- AGENTS.md CLAUDE.md .mcp.json .ahto atlas scripts/check-atlas.sh scripts/new-record.sh | {
  while IFS= read -r f; do
    if [ -e "$to/$f" ] || [ -L "$to/$f" ]; then
      echo "kept    $f (yours)"
      kept=$((kept + 1))
    else
      mkdir -p "$to/$(dirname "$f")" && cp "$f" "$to/$f" || exit 1
      echo "copied  $f"
      copied=$((copied + 1))
    fi
  done
  echo
  echo "$copied copied, $kept left alone."
} || exit 1
grep -qs '^\.ahto/term/local/$' "$to/.gitignore" || echo "Add this line to your .gitignore: .ahto/term/local/"
echo "Next: write your build and test commands into AGENTS.md."
