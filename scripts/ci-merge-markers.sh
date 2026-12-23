#!/bin/sh
# Fails when a file still holds the marks git leaves in a conflict: a line that starts with
# seven "<", "|" or ">". The "=======" line is not checked, because Markdown uses it.
# After scripts/merge-markers.sh of ahto (Apache 2.0).
cd "$(dirname "$0")/.." || exit 1
cr=$(printf '\r')
# A file that needs such a line on purpose: add ':(exclude)its/path' after the dot.
hits=$(git grep -nIE "^(<{7}|\\|{7}|>{7})( |${cr}?\$)" -- .)
case $? in
  0)
    printf '%s\n' "$hits"
    echo "A conflict was not solved in the lines above. Choose what stays and delete the marks."
    exit 1
    ;;
  1) exit 0 ;;
  *) exit 2 ;;
esac
