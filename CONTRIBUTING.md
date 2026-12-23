# Contributing

Thanks for helping. This kit is copied into other people's projects, so small and plain beats clever.

## Set up

You need git, curl, a POSIX shell and Python 3.9 or newer. Node runs the small tools and draws the pictures. Rust is needed only for `wasm/`, in the version that [`wasm/rust-toolchain.toml`](wasm/rust-toolchain.toml) names.

```sh
scripts/test.sh       # the tests of the scripts
scripts/ci-local.sh   # the checks that CI runs, after a commit
```

## The rules that matter

- **Every script has a test.** [`scripts/test.sh`](scripts/test.sh) holds them: a case that passes, and each way it must fail. A new script without one fails the run.
- **Scripts run on Linux and macOS.** That means `sh`, also as bash 3.2, and the BSD tools of a Mac.
- **What a project gets is a list** in [`scripts/add-to.sh`](scripts/add-to.sh). A file about the kit itself stays out of it: a check named `kit-` in `ci/checks.json`, and in `ci.yml` what stands between `# kit>` and `# <kit`.
- **Docs move with the code.** A changed command or file updates `docs/` in the same pull request.
- **Downloads are pinned.** An action by its commit, a program in `ci/tools.txt` by its sha256.
- **The compiled tools match their source.** Change `wasm/`, then run `wasm/build.sh` on Linux x86_64 and commit the modules. [docs/tools.md](docs/tools.md) says why.
- **A bigger change starts in [`atlas/`](atlas/README.md):** what was asked, what was found, what was decided.

## A pull request

Keep it to one change. Its text says what you ran, under `## Tested`. A change to what decides whether it passes (workflows, `ci/`, the check scripts) also needs a line `Guards: why`. [docs/ci.md](docs/ci.md) explains both. The required check is `gate`, and `scripts/ci-local.sh --text <file>` tells you before you push.

By contributing, you agree that your contribution is licensed under the [Apache License 2.0](LICENSE), as its section 5 says.

## Coding agents

The kit is set up for them: [AGENTS.md](AGENTS.md) holds the rules. Whatever you use, you answer for what you send: run the tests and read the diff.

## Elsewhere

A question or an idea goes into an issue. A security problem does not: [SECURITY.md](SECURITY.md) says how to report it privately. We follow a [code of conduct](CODE_OF_CONDUCT.md).
