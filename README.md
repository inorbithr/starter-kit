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

It never writes over a file of yours. Then open `AGENTS.md` in your project and write down how it is built and tested. That is all: start your agent.

The copy brings the programs that its checks use, in `mise.toml`. With [mise](https://mise.jdx.dev/installing-mise.html), a fresh clone needs two commands, here and in your project:

```sh
mise install     # the programs, at the versions and sha256 of mise.lock
mise run check   # what CI runs
```

[Getting started](docs/getting-started.md) goes on from there.

## A page that every agent reads

An agent starts each morning without yesterday. [`AGENTS.md`](AGENTS.md) tells it the commands, the habits and the few things that are never fine. It is short on purpose: every agent reads all of it, every time.

## A memory beside the code

Code shows what was done. [`atlas/`](atlas/README.md) says why, so that nobody undoes it by mistake.

```sh
scripts/new-record.sh adr "How we sign in"
```

There are four kinds: what is wanted, how it could be built, what was decided, what was measured. See [a good one of each](examples/breadbox/README.md). A script checks that no part is missing. For the few things where the order of steps matters, there are [specs](docs/specs.md) that a program tries to break.

## Rules that hold when nobody looks

"Never force push" in a prompt is a wish. In [`workflows.toml`](.ahto/term/workflows.toml) it is a stop, from the first minute. A push to main asks you first, once you have approved the project. A rule reads the command, so what a script does inside is not seen.

Three [small tools](docs/tools.md) look closer. One finds the key or the breakpoint in a push. One asks when tests got weaker. One asks before work, files or data are gone for good.

The same folder brings [tabs and skills](.ahto/README.md) to everybody who opens the project.

## Answers instead of searching

[`.mcp.json`](.mcp.json) connects agents to [ahto](https://github.com/inorbithr/ahto) on your own machine. Who calls this function, which tests cover it, why is it like this: one question, not twenty searches. It keeps [tasks](docs/tasks.md) too, so that an agent knows what comes next and when it is done.

## One gate before main

On GitHub, [one job](docs/ci.md) says whether a pull request may be merged. It looks for keys, for known holes in your packages and for tests that went, and runs your own build and tests. What passed on the same files before does not run again.

## What you need

| Part | Works with |
|---|---|
| `AGENTS.md`, `atlas/`, `docs/` | Any agent, any editor |
| `.github/`, `ci/`, `mise.toml` | GitHub Actions. With mise, `mise run check` runs the same on Linux and macOS |
| `.mcp.json` | [ahto](https://ahto.dev), open source |
| `.ahto/` | Ahto Term, in private preview. Without it, only the [tools](docs/tools.md#without-ahto-term) are of use |

Each part works without the others. Delete what you do not want. All pages are in [docs/](docs/README.md).

[Contributing](CONTRIBUTING.md), [security](SECURITY.md), [code of conduct](CODE_OF_CONDUCT.md). [Apache 2.0](LICENSE). Early days: things will still move.
