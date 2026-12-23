# Tools

A tool is a small program that answers one question about a command or a push. A rule in [`workflows.toml`](../.ahto/term/workflows.toml) asks it, and stops the command or asks you. The kit brings three, for things that go wrong in the first week:

| Tool | Its question | What the rule does |
|---|---|---|
| [push-check](../.ahto/term/tools/push-check/README.md) | Does this push carry a key, a private file, a merge conflict or a forgotten breakpoint? | Stops the push |
| [test-guard](../.ahto/term/tools/test-guard/README.md) | Does it make the tests weaker? | Asks you |
| [undo-check](../.ahto/term/tools/undo-check/README.md) | Can this command be taken back? | Asks you |

Each page says what the tool catches, what it lets through and what it does not see. A tool that cries wolf is switched off within a day, so each one was also run on the last 400 changes of nine well-known open source projects, 3,599 in all:

- push-check had one finding, a real `dbg!` that was left behind.
- test-guard had 17 questions, and what each one says is true. The people who wrote those changes had their reasons: this tool asks and does not stop.
- undo-check found nothing in the 531 commands of the build scripts of those projects. Of 12,607 commands that people posted as examples it asked about 191, all of them deletions.

## What a tool can do to you

Give a wrong answer, and not much more. It is a WebAssembly module: it gets text and returns text, and has no network and no clock. It sees files only when its `tool.toml` names them and you have approved that. `undo-check` and `test-guard` name none.

`push-check` may read the project. The reason: Ahto Term hides keys before any tool sees a diff, and does not say what it hid. So push-check reads a line with something hidden in it again from the file. It never gets `.env` files, `.git` or what is on your never-send list.

There is a second kind of tool, a filter, which changes what goes to a model. A filter comes only from your own settings, never from a project, so this kit has none. Ahto Term's own filter already hides keys and what [`improver.toml`](../.ahto/term/improver.toml) lists.

## Switch one off

For yourself only: write the rule's name into `.ahto/term/local/workflows.toml`. Your entry takes the place of the shared one, so it needs `on` and `steps` too.

```toml
[[workflow]]
name = "Ask before work or files are gone"
enabled = false
on = "tool.before"
steps = [{ note = "off" }]
```

For everybody: delete the rule from `workflows.toml`, and the folder of the tool if no rule uses it any more.

For one file, push-check has [its own settings](../.ahto/term/tools/push-check/README.md#settings).

## Without Ahto Term

The same files run with Node 18 or newer:

```sh
node scripts/run-tool.mjs undo-check command='git reset --hard'
```

```
{
  "ok": false,
  "reason": "it throws away every change that is not committed, and git has no copy (git stash -u makes one)"
}
```

It ends with 0 when `ok` is true, with 1 when it is false and with 2 when the tool could not run. So a git hook is two lines. Write this into `.git/hooks/pre-push` and make it executable with `chmod +x`:

```sh
#!/bin/sh
git diff origin/main...HEAD | node scripts/run-tool.mjs push-check diff=-
```

A push with a breakpoint in it then ends with:

```
  "reason": "shop.py:2 still has breakpoint() from debugging"
}
error: failed to push some refs to '../origin.git'
```

A hook is a reminder and no wall: `git push --no-verify` goes around it. The same line works as a step of [CI](ci.md).

## Write your own

You need a clone of this kit: `add-to.sh` copies the built tools, not their source. `mise install` in the clone gets the compiler that `wasm/rust-toolchain.toml` names, through [rustup](https://rustup.rs).

Say you want to be asked when a push is longer than anybody will read. Make `wasm/big-push/src/lib.rs`:

```rust
//! big-push: a push that nobody reads to the end.
use tool::{diff::files, json, Value};

tool::tool!(answer);

fn answer(input: &Value) -> Value {
    let files = files(input["diff"].as_str().unwrap_or_default());
    let lines: usize = files.iter().map(|f| f.added().count()).sum();
    json!({ "ok": lines <= 1000, "reason": format!("it adds {lines} lines") })
}
```

Then:

1. Copy `wasm/test-guard/Cargo.toml` to `wasm/big-push/`, change the name in it, and add `"big-push"` to the `members` in `wasm/Cargo.toml`.
2. Copy `.ahto/term/tools/test-guard/tool.toml` to `.ahto/term/tools/big-push/`, and change its name and description. An agent reads the description to know what the tool is for.
3. Test and build:

   ```sh
   (cd wasm && mise exec -- cargo test)
   mise run tools:build
   ```

   ```
   big-push: 77034 bytes
   push-check: 106492 bytes
   test-guard: 104905 bytes
   undo-check: 109551 bytes
   ```

4. Try it on a real change: `git diff main...HEAD | node scripts/run-tool.mjs big-push diff=-`
5. Copy the folder `.ahto/term/tools/big-push` into your project and ask it in a rule:

   ```toml
   [[workflow]]
   name = "Ask before a big push"
   on = "tool.before"
   when = 'tool == Bash and (push ~ "branch" or push ~ "default")'
   steps = [
     { tool = "big-push", input = { diff = "{diff}" }, as = "size", timeout = "5s" },
     { ask = "Push all of it? {size.reason}.", timeout = "5m", on_timeout = "deny", if = "size.ok == false" },
   ]
   ```

Before you let a tool stop anything, collect ten cases that it must catch and ten that look alike and must pass. The tests of the three tools are such lists: copy one.

Four things that writing these tools showed:

- **Ask, before you stop.** A question costs a click when it is wrong. A stop costs a person's trust in the rule.
- **Quiet beats clever.** push-check does not look for `password = "..."`. Too many examples and tests look just like it.
- **Loops cost more than they look.** A call has 500 million units of work, and the whole body of a loop counts each time round. The first version of push-check gave up at 900 KB of diff. Moving the rare branches into functions of their own made it fit.
- **The same compiler is not enough for the same bytes.** On Linux with an x86_64 processor, `wasm/build.sh --check` proves that the committed files come from this source, and CI runs it. The compiler is pinned, another one is refused, and no path goes into a module. On a Mac the same source gives the same functions in another order, so build there to try things out, and build on Linux what you commit to this kit.

## Which language?

| You want | Take | Why |
|---|---|---|
| A tool like these | Rust | What this kit uses. One `rustup target add`, no network, no system interface. 77 to 110 KB each |
| The smallest file | C or Zig | A tool that compares two version numbers is 2 KB in C, 4 KB in Zig and 39 KB in Rust |
| A question over the whole history | Go, as an ahto function | It runs inside [ahto](https://github.com/inorbithr/ahto), next to the data, and not in Ahto Term |

TinyGo and AssemblyScript should work for the first kind, but neither is tested here. Standard Go does not: it needs a system interface that a tool does not get.
