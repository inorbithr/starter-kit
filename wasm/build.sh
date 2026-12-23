#!/bin/sh
# Builds the tools into .ahto/term/tools/<name>/tool.wasm.
#   wasm/build.sh           build them
#   wasm/build.sh --check   build them somewhere else, and compare with what is committed
#
# It needs rustup (https://rustup.rs), which reads rust-toolchain.toml and fetches that compiler.
# The same source gives the same bytes on every Linux with an x86_64 processor, and there the committed
# modules are built. On a Mac the same functions come out in another order. The compiler and packages are pinned,
# and no path of the machine goes into a module.
cd "$(dirname "$0")" || exit 1
check=
case "${1:-}" in --check) check=1 ;; "") ;; *) echo "usage: wasm/build.sh [--check]"; exit 2 ;; esac
command -v cargo >/dev/null || { echo "Building the tools needs Rust: https://rustup.rs. Using them does not."; exit 2; }

# Another compiler makes other bytes, so what the shell asks for does not count here.
unset RUSTUP_TOOLCHAIN
here_is=$(uname -s -m)
want=$(sed -n 's/^channel = "\(.*\)"/\1/p' rust-toolchain.toml)
case "$(rustc --version)" in
  "rustc $want "*) ;;
  *) echo "The tools are built with Rust $want, and here is $(rustc --version). With rustup it comes by itself: https://rustup.rs."; exit 2 ;;
esac

here=$(pwd -P)
target=${CARGO_TARGET_DIR:-$here/target}
home=${CARGO_HOME:-$HOME/.cargo}
rust=$(rustc --print sysroot) || exit 1
RUSTFLAGS="--remap-path-prefix=$home=/cargo --remap-path-prefix=$rust=/rust --remap-path-prefix=$here=/wasm"
export RUSTFLAGS
cargo build --quiet --release --locked --lib --target wasm32-unknown-unknown || exit 1

bad=0
for source in */src/lib.rs; do
  name=${source%%/*}
  built=$target/wasm32-unknown-unknown/release/$(echo "$name" | tr - _).wasm
  [ -f "$built" ] || continue # the shared part is no tool
  to=../.ahto/term/tools/$name/tool.wasm
  size=$(($(wc -c < "$built")))
  # No machine's name or folder may be in a file that everybody gets.
  if LC_ALL=C grep -aq -e "$HOME" -e /Users/ -e /home/ "$built"; then
    echo "$name: a path of this machine is in the module"
    bad=1
  elif [ -z "$check" ]; then
    cat "$built" > "$to" && echo "$name: $size bytes"
  elif cmp -s "$built" "$to"; then
    echo "$name: $size bytes, the same as the committed one"
  elif [ "$here_is" != "Linux x86_64" ]; then
    # Not a failure: "mise run check" has to pass on a Mac too.
    echo "$name: other bytes than the committed ones. On $here_is this says nothing: CI compares on Linux."
  else
    echo "$name: tool.wasm is not what this source builds. Run wasm/build.sh and commit it."
    bad=1
  fi
done
[ -n "$check" ] || [ "$here_is" = "Linux x86_64" ] ||
  echo "For a pull request to the kit, build them on Linux with x86_64: CI compares the bytes there."
exit $bad
