# Getting started

From nothing to an agent that works by your rules. The first part takes a few minutes and needs git and a POSIX shell. The other two add something, and each works without the other.

## 1. Copy the kit

```sh
git clone https://github.com/inorbithr/starter-kit.git
cd starter-kit
scripts/add-to.sh ~/code/my-project
```

It lists each file and ends like this:

```
63 copied, 0 left alone.
Who says yes to a change of the rules? Write it into .github/CODEOWNERS: * @your-name
Next: write your build and test commands into AGENTS.md, and build, lint and test into ci/checks.json.
In a Go, Rust, Node or Python project CI stays red until they are there.
```

A file that you already have is never written over: it says `kept` and goes on. So you can run it again after the kit has changed, and get only what is new.

You want less at first? `scripts/add-to.sh --small ~/code/my-project` brings the instructions, `atlas/` with its check scripts and a first page of `docs/`, with no rules, tools or CI:

```
21 copied, 0 left alone.
```

Run it later without `--small` to add the rest. What you have stays as it is.

In your project, do four things:

1. Open `AGENTS.md` and fill in the three lines under "The project". An agent that knows the test command uses it.
2. In `ci/checks.json`, put your own commands into `build`, `lint` and `test`. [CI](ci.md#set-it-up) shows the lines.
3. Commit. Everybody who clones the project now has the same start.
4. Is it on GitHub? Once the files are on `main`, set up the repository [in this order](ci.md#the-order): policies, one try, then the required checks. In a public one GitHub blocks the check `rules` until you allow it.

The copy brings `mise.toml` and `mise.lock`: the programs that the checks use, and short commands. With [mise](https://mise.jdx.dev/installing-mise.html) 2026.12.2 or newer, everybody who clones your project runs two commands:

```sh
mise install     # the programs, once
mise run check   # what CI runs, after a commit
```

mise may ask you to trust the project first. Then read the files and run `mise trust` in that folder: it trusts that one project. A `mise.toml` of your own is [left alone](ci.md#set-it-up). Without mise everything here works but the checks.

Check that everything is there:

```sh
scripts/check-atlas.sh
```

```
atlas: records checked: 1, all good
```

That one record says why decisions live beside the code. Your first record of your own is one command away:

```sh
scripts/new-record.sh adr "How we sign in"
```

Now start your agent in the project and ask it something small. It reads `AGENTS.md` first.

## 2. Add ahto, for answers

[ahto](https://ahto.dev) reads the history of your repository and answers questions about it, on your own machine.

```sh
curl -fsSL https://ahto.dev/install.sh | sh
ahto crawl . --sync-every 1m
ahto serve --background
```

`crawl` reads your commits once, and the last line of its output says `published`. `serve` answers agents at `127.0.0.1:8080`, where the kit's `.mcp.json` looks for it. While it runs it also looks for new commits, here every minute. Try one question by hand:

```sh
ahto function call explain_symbol name=total
```

```
section     path          line  name        detail                                             matched
definition  shop.py       1     total       function (prices) (2 lines)
caller      shop.py       6     receipt     same_file call
callee      shop.py       2     sum         predeclared, 1 call(s)
history     shop.py       1     Grace Hill  added in 4c6fff3b7d21 at 2026-12-23: Add the shop
owner                           Grace Hill  1 change(s), last 2026-12-23
co_change   test_shop.py                    1 of 1 commits that changed it
```

Claude Code finds `.mcp.json` by itself and asks once whether you trust it. For Codex, Gemini CLI, Cursor, VS Code and others, `ahto setup` adds ahto to their own settings. Look first with `ahto setup --dry-run`.

If ahto listens at another address, set it in your shell: `export AHTO_MCP_URL="http://127.0.0.1:9090/mcp?tools=core+task"`. How to give agents work is on the page about [tasks](tasks.md).

## 3. Open it in Ahto Term, for rules that hold

Ahto Term is in private preview. Without it, skip this part: the rest works as it is, and [the tools run in a git hook too](tools.md#without-ahto-term).

1. Open a tab in the project. A quiet bar says what it brings. Two rules work already: a forced push is stopped, and secrets are hidden before a request goes to a model.
2. Press **Review**. Each item shows its exact command or condition. Tick **Trust this project** if it is your own, and press **Approve**.
3. Tools are approved by themselves, because each one says what it may read. A notification asks you about each tool that is waiting. In a project that you trust, only `push-check` asks, because it reads files.

Until you approve a tool, a command that needs it is refused, and the message names the tool.

Now ask the agent to run `git push --force`. It gets this answer, and nothing is pushed:

```
Force push is off in this project. Push a new commit instead.
```

A push to main asks you first, with **Deny** and **Continue once**. When nobody answers for five minutes, it is refused.

## What next

- [How it fits together](how-it-fits.md): what each part is for, and who can do what.
- [Tools](tools.md): what is looked at before a push, and how to add your own check.
- When something does not work: [Troubleshooting](troubleshooting.md).
