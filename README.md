# ahto starter kit

A project that is already set up for [ahto](https://github.com/inorbithr/ahto) and Ahto Term. Read it to see how the parts fit, or copy them into your own project.

A coding agent forgets. It starts a new chat and does not know what you decided last week, which tests to run, or what it must never do. This kit puts those things into the repository, where every agent and every person finds them.

> This is an early version. It shows the basics and will grow. The files in `.ahto/term/` follow Ahto Term's documentation, but have not been tried in the app as a set yet.

## What is in it

| Where | What it is for | Who reads it |
|---|---|---|
| [`AGENTS.md`](AGENTS.md) | How to work in this project | Every coding agent. `CLAUDE.md` points to it. |
| [`atlas/`](atlas/README.md) | What was asked, decided and measured, and why | People and agents |
| [`.ahto/term/`](.ahto/README.md) | Tabs, rules and skills that travel with the project | Ahto Term |
| [`.ahto/networks/`](.ahto/networks/README.md) | Which private network the project belongs to | ahto and Ahto Term |
| [`.mcp.json`](.mcp.json) | Connects agents to the ahto on your machine | Claude Code and others |
| [`scripts/`](scripts) | Copy the kit, and check the records | You and your CI |

Every part works without the others. `AGENTS.md` and `atlas/` need no tool at all.

## Use it

Copy the kit into a project you have:

```sh
git clone https://github.com/inorbithr/starter-kit.git
cd starter-kit
scripts/add-to.sh ~/code/my-project
```

It never writes over a file that is there. It says what it copied and what it left alone.

Then change three things:

1. **`AGENTS.md`**: write how your project is built and tested.
2. **`.ahto/term/types/`**: put in your own test command.
3. **`atlas/adr/0001-…`**: keep it if you agree with it, or write your own first decision.

Open a tab in the project with Ahto Term. It lists what the project brings, and nothing that acts runs before you approve it.

## The idea behind it

- **Write it down once.** A rule in a chat is gone tomorrow. A rule in the repository is read by the next agent too.
- **Let a program hold the line.** "Never force push" in a prompt is a wish. In `.ahto/term/workflows.toml` it is a stop.
- **Say why.** Code shows what was done. `atlas/` says why, so nobody undoes it by mistake.
- **No secrets.** Everything here is committed. Name an environment variable, never its value.

## Ahto Term

Ahto Term is in private preview. Without it, the files in `.ahto/term/` do nothing and are in nobody's way.

## License

[Apache 2.0](LICENSE)
