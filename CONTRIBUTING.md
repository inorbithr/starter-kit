# Contributing

Thanks for helping. This kit is copied into other people's projects, so small and plain beats clever.

## Set up

You need git, curl, a POSIX shell and [mise](https://mise.jdx.dev/installing-mise.html), 2026.12.2 or newer. mise gets everything else, at the versions of [`mise.toml`](mise.toml). After cloning, two commands:

```sh
mise install     # the programs, once
mise run check   # the checks that CI runs, after a commit
```

| Command | What it does |
|---|---|
| `mise run test` | The tests of the scripts |
| `mise run check` | What CI runs on this commit |
| `mise run specs`, `mise run docs` | Break the specs, or check the links of the pages |
| `mise run record <kind> "<title>"` | A new record in `atlas/` |
| `mise run tools:build` | Build the compiled tools of `wasm/` |
| `mise run add <folder>` | Copy the kit into a project |

`mise tasks` lists them too. The scripts in [`scripts/`](scripts) hold all the logic, so each task is one line.

## The rules that matter

- **Every script has a test.** [`scripts/test.sh`](scripts/test.sh) holds them: a case that passes, and each way it must fail. A new script without one fails the run.
- **Scripts run on Linux and macOS.** That means `sh`, also as bash 3.2, and the BSD tools of a Mac.
- **What a project gets is a list** in [`scripts/add-to.sh`](scripts/add-to.sh). A file about the kit itself stays out of it: a check named `kit-` in `ci/checks.json`, in `ci.yml` what stands between `# kit>` and `# <kit`, and each record but the first. The switch in `ci/merge.json` is copied as `person`.
- **Docs change with the code.** A changed command or file updates `docs/` in the same pull request.
- **Downloads are pinned.** An action by its commit, a program in `mise.toml` by its version and in `mise.lock` by its sha256. A workflow or script that calls mise says `MISE_LOCKED` once, at its top; a test holds that.
- **The compiled tools match their source.** Change `wasm/`, then run `wasm/build.sh` on Linux x86_64 and commit the modules. [docs/tools.md](docs/tools.md) says why.
- **A bigger change starts in [`atlas/`](atlas/README.md):** what was asked, what was found, what was decided.

## Move a version

Dependabot does not read `mise.toml`, so this is done by hand.

1. Change the version in `mise.toml`. The compiler of `wasm/` has its version in `wasm/rust-toolchain.toml` and nowhere else.
2. Write the sums of all four platforms: `mise lock --platform linux-x64,linux-arm64,macos-x64,macos-arm64`.
3. Read the diff of `mise.lock`, run `mise install` and `mise run check`, and commit both files together.

A program that is not in `mise.lock` with a sum is not installed. Rust is the one without: rustup fetches and checks it itself.

## A pull request

Keep it to one change. Its text says what you ran, under `## Tested`. A change to what decides whether it passes (workflows, `ci/`, the scripts) also needs a line `Guards: why`. [docs/ci.md](docs/ci.md) explains both. The required checks are `gate` and `rules`, and `scripts/ci-local.sh --text <file>` tells you before you push.

**Who merges.** In this repository the author does, once both are green. The owner says yes first to a pull request from somebody who may not push here, and to one that changes the rules or weakens a check: `rules` stays red until then. [Who merges](docs/ci.md#who-merges) has the details.

By contributing, you agree that your contribution is licensed under the [Apache License 2.0](LICENSE), as its section 5 says.

## Coding agents

The kit is set up for them: [AGENTS.md](AGENTS.md) holds the rules. Whatever you use, you answer for what you send: run the tests and read the diff.

## Elsewhere

A question or an idea goes into an issue. A security problem does not: [SECURITY.md](SECURITY.md) says how to report it privately. We follow a [code of conduct](CODE_OF_CONDUCT.md).
