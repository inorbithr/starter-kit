# push-check

Agents commit with `git add -A`. Whatever is in the folder goes with it: a `.env`, a key pasted for a quick try, a breakpoint.

It reads the diff of a push and stops it for:

- a key or token with a known shape (AWS, GitHub, GitLab, Anthropic, OpenAI, Stripe live, Slack, Google, npm, Hugging Face, SendGrid), a private key, a password in an address like `postgres://...`
- a new file that holds secrets by its name: `.env`, `.env.production`, `id_ed25519`, `.p12`, a Terraform state
- a new file that a tool made: `node_modules`, `__pycache__`, `.DS_Store`
- an open merge conflict
- a line that only a debugger needs: `debugger`, `breakpoint()`, `binding.pry`, `dbg!`

It does not see:

- a key without a known shape, such as `password = "..."`. Too many examples and tests look just like it
- a key that was added in one commit and taken out in a later one of the same branch. It reads what the branch adds in the end, and the key is still in the history
- a push inside a script
- a hidden key in a branch that is not checked out, or in a file over 256 KB. See below

## Why it reads files

Ahto Term hides keys before a tool sees the diff, and does not say what it hid: a token and `PORT=8080` can look the same. So push-check reads a line with something hidden in it again from the file in your folder, and answers with the place and the kind of key, never with the key. It reads nothing else. `.env` files, `.git` and what is on your never-send list stay closed to it.

A new file whose name is on the never-send list stops the push too. Its name is hidden, so the answer can not say which one it is: `git diff --stat main...HEAD` does.

## Settings

None are needed. To change something, write `.ahto/push-check.toml` in your project:

```toml
allow = ["tests/fixtures/**"]   # files that are not looked at
never = ["exports/**"]          # files that never leave
changelog = "CHANGELOG.md"      # every push adds a line here
```

`allow = ["never-send"]` lets new files go whose names are on the never-send list.

A push that changes this file is pointed out in the answer.

Source and tests: [wasm/push-check](https://github.com/inorbithr/starter-kit/tree/main/wasm/push-check).
