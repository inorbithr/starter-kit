<picture>
  <source media="(max-width: 600px) and (prefers-color-scheme: dark)" srcset="docs/img/banner-narrow-dark.svg">
  <source media="(max-width: 600px)" srcset="docs/img/banner-narrow-light.svg">
  <source media="(prefers-color-scheme: dark)" srcset="docs/img/banner-wide-dark.svg">
  <img src="docs/img/banner-wide-light.svg" alt="ahto starter kit" width="100%">
</picture>

**Everything you need to start building with coding agents, today.** Copy this kit into a project. Every agent that opens it then knows how you work, what was decided, and what it must never do.

<picture>
  <source media="(max-width: 600px) and (prefers-color-scheme: dark)" srcset="docs/img/scene-narrow-dark.svg">
  <source media="(max-width: 600px)" srcset="docs/img/scene-narrow-light.svg">
  <source media="(prefers-color-scheme: dark)" srcset="docs/img/scene-wide-dark.svg">
  <img src="docs/img/scene-wide-light.svg" alt="One change in four steps. The agent reads AGENTS.md and a decision in atlas. It changes the code and its tests pass. A rule stops its forced push. A person is asked before the push to main." width="100%">
</picture>

## Use it

```sh
git clone https://github.com/inorbithr/starter-kit.git
cd starter-kit
scripts/add-to.sh ~/code/my-project
```

It never writes over a file of yours. For a small start, `scripts/add-to.sh --small ~/code/my-project` copies the instructions (`AGENTS.md`, `CLAUDE.md`, `.mcp.json`), `atlas/` with its check scripts and a first page of `docs/`; run it again without `--small` for the rest.

Then open `AGENTS.md` in your project and write down how it is built and tested. That is all: start your agent.

The full copy brings the programs that its checks use, in `mise.toml`. With [mise](https://mise.jdx.dev/installing-mise.html), a fresh clone needs two commands, here and in your project:

```sh
mise install     # the programs, at the versions and sha256 of mise.lock
mise run check   # what CI runs
```

[Getting started](docs/getting-started.md) goes on from there.

## A page that every agent reads

An agent starts each day knowing nothing about yesterday. [`AGENTS.md`](AGENTS.md) tells it the commands, the habits and the few things that are never fine. It is short on purpose: every agent reads all of it, every time.

## A memory beside the code

Code shows what was done. [`atlas/`](atlas/README.md) says why, so that nobody undoes it by mistake.

```sh
scripts/new-record.sh adr "How we sign in"
```

There are four kinds: what is wanted, how it could be built, what was decided, what was measured. See [a good one of each](examples/breadbox/README.md). A script checks that no part is missing. For the few things where the order of steps matters, there are [specs](docs/specs.md) that a program tries to break.

## Rules that hold when nobody looks

Ahto Term enforces the rules in [`workflows.toml`](.ahto/term/workflows.toml), and it is in private preview. What works today without it: the [three tools](docs/tools.md#without-ahto-term), [CI](docs/ci.md) and the instructions.

"Never force push" in a prompt is a wish. In Ahto Term it is a stop, even before you approve the project. Once you have approved it, you are asked before a push to main. A rule reads the command, so what a script does inside is not seen.

Three [small tools](docs/tools.md) look closer. One finds the key or the breakpoint in a push. One asks when tests got weaker. One asks before work, files or data are gone for good.

`.ahto/` also brings [tabs and skills](.ahto/README.md) to everybody who opens the project in Ahto Term.

## Answers instead of searching

[`.mcp.json`](.mcp.json) connects agents to [ahto](https://github.com/inorbithr/ahto) on your own machine. Who calls this function, which tests cover it, why is it like this: one question, not twenty searches. It keeps [tasks](docs/tasks.md) too, so that an agent knows what comes next and when it is done.

## One gate before main

On GitHub, [one job](docs/ci.md) says whether a pull request may be merged. It looks for keys, for packages with known security holes and for tests that were removed or skipped, and it runs your own build and tests. What passed on the same files before does not run again.

A second one says [who merges](docs/ci.md#who-merges). A person, until you decide that finished work may merge itself. A stranger's change and a change to the rules wait for your yes either way.

## What you need

| Part | Works with |
|---|---|
| `AGENTS.md`, `atlas/`, `docs/` | Any agent, any editor |
| `.github/`, `ci/`, `mise.toml` | GitHub Actions. They download ahto, which runs the checks, and the scanners. With mise, `mise run check` runs the same on Linux and macOS |
| `.mcp.json` | [ahto](https://ahto.dev), open source |
| `.ahto/` | Ahto Term, in private preview. Without it, only the [tools](docs/tools.md#without-ahto-term) are of use |

Delete what you do not want. Two parts lean on others: CI needs ahto, which it downloads by itself, and its `records` check needs `atlas/`, so delete that line with the folder. All pages are in [docs/](docs/README.md).

[Contributing](CONTRIBUTING.md), [security](SECURITY.md), [code of conduct](CODE_OF_CONDUCT.md). [Apache 2.0](LICENSE). Early days: things will still move.
