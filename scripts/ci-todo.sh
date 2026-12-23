#!/bin/sh
# Stands in ci/checks.json where your own build, lint and test commands belong.
# It fails in a Go, Rust, Node or Python project, so that nobody takes an empty check for a
# passed one. Once the three commands are yours, delete this file.
cd "$(dirname "$0")/.." || exit 1
what=${1:?usage: scripts/ci-todo.sh build|lint|test}
if [ -f go.mod ]; then
  kind=Go need=go
  case $what in
    build) run='go build ./...' ;;
    lint) run='test -z \"$(gofmt -l .)\" && go vet ./...' ;;
    *) run='go test ./...' ;;
  esac
elif [ -f Cargo.toml ]; then
  kind=Rust need=rust
  case $what in
    build) run='cargo build --locked' ;;
    lint) run='cargo fmt --check && cargo clippy --locked --all-targets -- -D warnings' ;;
    *) run='cargo test --locked' ;;
  esac
elif [ -f package.json ]; then
  kind=Node need=node
  case $what in
    test) run='npm test' ;;
    *) run="npm run $what" ;;
  esac
elif [ -f pyproject.toml ] || [ -f requirements.txt ] || [ -f setup.py ]; then
  kind=Python need=python
  case $what in
    build) run='python3 -m compileall -q src' ;;
    lint) run='python3 -m ruff check .' ;;
    *) run='python3 -m pytest' ;;
  esac
else
  echo "Nothing was checked: this project has no $what command in ci/checks.json yet."
  exit 0
fi
echo "This looks like a $kind project, and ci/checks.json has no $what command for it yet."
echo "Put this line there in place of the one named \"$what\", or delete that line if you need no $what:"
echo
printf "%s\n" "    {\"name\": \"$what\", \"run\": \"$run\", \"inputs\": [\"@code\"], \"needs\": [\"$need\"]},"
exit 1
