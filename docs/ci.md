# CI

Every pull request and every push to `main` runs the checks in [`ci/checks.json`](../ci/checks.json). [ahto](https://github.com/inorbithr/ahto), which CI downloads, plans and runs them. A check that passed on the same files before does not run again. All of it ends in one job, `gate`.

```mermaid
flowchart LR
  push([pull request or push to main]) --> checks[job checks<br>ahto check run]
  push --> pr[job pull-request<br>text, tests, guards]
  checks <--> store[(passes from before)]
  checks --> gate{job gate}
  pr --> gate
  gate -->|green| merge([you may merge])
```

## Set it up

**1. Copy the files.** From the starter kit, with your project in `~/code/my-project`:

```sh
scripts/add-to.sh ~/code/my-project
```

From `.github/` you get the two workflows and the pull request template. Who owns the code, issue forms and dependency updates are yours to write. It leaves a file of yours alone and says `kept`. If that is your own `.github/workflows/ci.yml`, compare the two by hand. The checks named `kit-` in this kit's `ci/checks.json` are about the kit itself and are not copied.

You want no CI from here? Delete `.github/workflows/ci.yml`, `.github/workflows/security.yml`, `ci/`, `scripts/ci-*` and `.github/PULL_REQUEST_TEMPLATE.md` in your project.

**2. Write your commands.** `build`, `lint` and `test` are empty at first. In a Go, Rust, Node or Python project they fail until you fill them in, and they print the line to use:

```sh
scripts/ci-todo.sh test
```

Paste each line into `ci/checks.json` over the one with the same name, then delete `scripts/ci-todo.sh`.

| Language | build | lint | test | It expects |
|---|---|---|---|---|
| Go | `go build ./...` | `test -z "$(gofmt -l .)" && go vet ./...` | `go test ./...` | `go.mod` at the top |
| Rust | `cargo build --locked` | `cargo fmt --check && cargo clippy --locked --all-targets -- -D warnings` | `cargo test --locked` | `Cargo.lock` committed |
| Node | `npm run build` | `npm run lint` | `npm test` | those scripts and `package-lock.json` |
| Python | `python3 -m compileall -q src` | `python3 -m ruff check .` | `python3 -m pytest` | code in `src/`, `pytest` and `ruff` in `requirements.txt` |

Each row was run on a very small project on Linux, outside GitHub. Any other language works the same way: a check is any shell command. Delete a line you do not need.

**3. Run it on your machine.** Commit, then:

```sh
scripts/ci-local.sh
```

It needs git, curl, [mise](https://mise.jdx.dev/installing-mise.html) 2026.12.2 or newer, and your language's own tools. In a fresh clone, `mise install` gets the programs of the project's [`mise.toml`](../mise.toml), and `mise run check` is this command. `ci-local.sh` also works alone: it asks mise for each program when a check needs it.

Without mise it says one line with where to get it and ends with 2. You can still write records with `scripts/new-record.sh`, check them with `scripts/check-atlas.sh` and the links with `scripts/check-docs.sh`, and break specs with `scripts/spec-check.sh` if you have Java 11 or newer. CI runs all checks for you.

**What is checked, and when.** mise checks a download against the sha256 in `mise.lock` when it installs a program, and CI refuses one that has none there. It does not read the installed file again before each run. Somebody who can write into mise's folder on your machine can change what runs.

The lock holds sums for Linux and macOS, x86_64 and arm64. It holds none for Windows, and the scripts were not run there. Use WSL.

**4. Open a pull request.** Its text needs a part that says what you ran (the template has the heading):

```md
## Tested
`scripts/ci-local.sh` passes.
Guards: this pull request sets CI up.
```

The second line is needed because this pull request adds the workflows.

**5. Require `gate`.** In the repository's settings on GitHub, protect `main` and make `gate` the only required check. On GitHub's free plan a private repository cannot require a check, so there `gate` can only warn you.

## The files

| File | What it does | Change it when |
|---|---|---|
| `ci/checks.json` | The checks, and the files each one reads | You add or change a command |
| `mise.toml`, `mise.lock` | The programs and their versions, the commands, and the sha256 of each download | You move to a newer version |
| `.github/workflows/ci.yml` | The three jobs | Your setup differs (see below) |
| `.github/workflows/security.yml` | Once a day: packages with known security holes, and keys anywhere in the history | You want another hour |
| `scripts/ci-local.sh` | The same checks on your machine | Rarely |
| `scripts/ci-pr.py`, `ci-pr-test.py` | The pull request's text, tests and guards, and their cases | A gate judges wrongly |
| `scripts/ci-secrets.sh`, `ci-dependencies.py`, `ci-workflows.sh`, `ci-merge-markers.sh` | One check each | Rarely |
| `scripts/ci-base.sh`, `ci-exec.sh` | Which commit to compare with, and how a program of `mise.toml` is run | Rarely |

Things you may need to change:

- **Another setup.** `ci.yml` gets a program or language only when a check that will run `needs` it: from mise when `mise.toml` names it, and Go from your `go.mod`. It uses `npm ci` and `requirements.txt`. For pnpm, yarn or an editable Python install, change that step. For another toolchain, add it to `mise.toml`, run `mise lock` and give the check `"needs": ["java"]`.
- **Your own `mise.toml`.** `add-to.sh` leaves it alone and writes the kit's programs and commands into `.config/mise/conf.d/starter-kit.toml`, with their sums in `.config/mise/mise.lock`. mise reads both files. Where both name the same program or task, yours wins. CI and these scripts refuse a program that has no sum in the lock.
- **No `atlas/`.** Delete the `records` line. It fails without the folder, and also on records that do not follow this kit's templates.
- **Variables.** A check gets a cleaned environment with no tokens or passwords. Name each variable of your own in `env`.
- **Inputs.** A stored pass is reused while the check's `inputs` are unchanged. If a test reads a `.md` file, something in `docs/`, or a toolchain version that no input holds, add it to the inputs.
- **Pins.** Actions and programs are pinned and do not update themselves.

## This kit's own run

The kit has one job more, `macos`: it runs `scripts/test.sh` there, and `gate` waits for it. It stands between `# kit>` and `# <kit` in `ci.yml`, so a project does not get it. The same tests run on Linux in the check `kit-scripts`. They copy the kit into an empty project and into one with files of its own, and each copy's `ci-local.sh` has to pass. A script without a test fails them.

## When a check stops you

| Check | How to go on |
|---|---|
| `secrets` | Replace the key, then take the commit out of the branch. A false find goes into `.gitleaksignore` |
| `dependencies` | Take a version without the security hole, or say why it cannot hurt in `osv-scanner.toml` |
| `text` | Add the `## Tested` part |
| `tests`: a test was removed, skipped or emptied | Put it back, or add a line `Tests: why` to the text |
| `guards`: something that decides whether a pull request passes was changed | Take it out, or add a line `Guards: why` |

`text`, `tests` and `guards` read words and patterns, so they can be wrong. They were run on 300 merged changes from each of 10 public projects (2684 changes by people):

- `tests` stopped 43 of them (1.6%). By a reading of commit subjects and samples, these did remove, skip or replace tests. It asks for one line.
- `guards` stopped about 268 (10%). They did change CI or lint settings, though most weakened nothing. A change that only moves a pinned version does not count.

`tests` misses a test whose expected value was made weaker, and a real test swapped for an empty one. It can stop a change that moves a check into a helper (outside Go). None of this replaces a review.

## Why all tests run

`ahto check affected` can pick the tests a change reaches. The kit does not use it. In real projects, one function at a time was broken and the command was asked which tests to run:

| Project | Language | Breaks that made a test fail | Answers that left a failing test out | Of those, no test picked at all |
|---|---|---|---|---|
| cobra | Go | 27 | 0 | 0 |
| gin | Go | 28 | 14 | 0 |
| flask | Python | 25 | 24 | 17 |
| bytes | Rust | 18 | 16 | 6 |
| ufo | TypeScript | 38 | 24 | 18 |

Java, C# and C++ tests are only listed by the command, not run.

Some answers said `no tests reach this change` and ended with success while tests failed. So the kit runs all your tests. What it saves is the checks whose files did not change.

Building the index it needs took 0.6 to 7 seconds and 3 to 77 MB for repositories of 380 to 5566 commits.

In a bigger repository `checks` takes as long as your slowest checks take. In a pull request, a check whose inputs equal `main`'s is skipped: `main`'s own run answers for it.

## What it costs

- A public repository pays nothing for GitHub's standard runners.
- A private repository uses your plan's minutes. GitHub rounds each job up to a whole minute, so a run is at least 3 minutes, plus your tests. The daily run is at least 1 minute a day.
- A run of this kit before it used mise: `checks` took 32 seconds and `macos` 27. With mise the programs that a check needs are downloaded in each run. That time has not been measured on GitHub yet.
- On your machine, a run with nothing changed takes well under a second.

No account or key is needed. `dependencies` sends package names and versions to osv.dev.

## What it does not do

It does not deploy, release or publish. It does not measure coverage. In your project it runs on one system, Linux, with one version of your language. It does not check the text of a pull request from Dependabot or Renovate. The language setup steps have not run on GitHub yet; their commands were run by hand in a Linux container.
