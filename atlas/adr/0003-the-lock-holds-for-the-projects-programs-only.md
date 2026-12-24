---
title: "The lock holds for the project's programs only"
number: 0003
status: accepted
date: 2026-12-24
owner: "The people who keep this project"
replaces: none
replaced-by: none
tasks: []
pulls: []
---

# The lock holds for the project's programs only

Diagram: art-a983e7f1a1cb5dc34053 ([whose programs the lock holds for](../artifacts/diagrams/whose-programs-the-lock-holds-for.svg))

![A person's shell, the two workflows and ci-exec.sh all call mise. mise leaves the person's own programs as they are. For the project's programs it reads mise.toml and mise.lock: no sum, no install.](../artifacts/diagrams/whose-programs-the-lock-holds-for.svg)

## Question

Since pull request 2, `mise.toml` said `locked = true` under `[settings]`, so that no program without a sha256 is installed. That setting is for all of mise, also for the programs that a person has for themselves in `~/.config/mise/config.toml`. In a folder with this file each new shell printed a warning for each of them, `go` and `kubectl` were not found, and `mise install`, the first command of the README, ended with an error. How do we stay strict about our programs and leave the others alone?

## Options

1. **Leave the setting as it is.** The strictest, and nothing to change. But everybody with programs of their own loses them in the folder.
2. **Take it out.** CI and `ci-exec.sh` ask for the lock themselves, and the person's programs are back. But `mise install`, `mise exec` and `mise run` by hand then fetch what has no sum and write it into `mise.lock` themselves.
3. **`[tool_config] locked = true`.** It holds for the programs that this project names, and for no others. But it does not reach the tools of a single task, nor may it stand beside a project's own `mise.toml`, where it would hold for theirs.

mise has `locked_scopes` too. A project cannot set it, so it is no option for the file.

## Decision

Option 3, and `MISE_LOCKED=1` once at the top of each workflow and script that calls mise, because it also holds in a project where `[tool_config]` cannot stand.

- **Once, not in each step.** `mise exec` fetches what is missing, so a step without the word was a gap. A test finds a workflow or script that calls mise without it.
- **`ci-exec.sh`** looks for the program with the lock for all, so that one of yours does not pass for the project's. It then starts it with the lock for the project only (`MISE_LOCKED_SCOPES=project`): a check may need your compiler.
- **The task `specs`** names a tool of its own, Java. It starts a hidden task with the lock on.
- **Beside a project's own `mise.toml`** `add-to.sh` writes neither `[settings]` nor `[tool_config]`.

## What was tried

On 2026-12-24 on macOS, with a home folder of its own and mise 2026.12.15. A program without a sum in the lock, or not in it at all:

| | `[settings] locked` | `[tool_config] locked` | Neither | Neither, with `MISE_LOCKED=1` |
|---|---|---|---|---|
| `mise install` | Refused | Refused | Fetched, lock changed | Refused |
| `mise exec` | Not fetched | Not fetched | Fetched, lock changed | Not fetched |
| `mise run` | Not fetched | Not fetched | Fetched, lock changed | Not fetched |
| `mise run`, a tool of the task | Refused | **Fetched** | Fetched, lock changed | Refused |
| The person's own programs | Not found, warnings | Found | Found | Not found, warnings |

With what we have now, 2026.12.2, the oldest that we allow, and 2026.12.9, the one in CI, refuse a program without a sum in the same way: `mise install`, `exec`, `run`, and the task `specs`. Sources, read on that day: mise's pages on [`tool_config`](https://mise.jdx.dev/configuration.html#tool-config) and the [strict lockfile mode](https://mise.jdx.dev/dev-tools/mise-lock.html#strict-lockfile-mode).

## What follows

- **Easier:** the folder does not change what a person has. `mise install` works for everybody.
- **Harder:** a new task with `tools` needs the same hidden second task as `specs`. No test finds one that forgets it.
- **Not reached:** `[tool_config]` holds for `mise.toml` and `mise.local.toml`, not for a `.tool-versions` file or a `mise.toml` in a subfolder. `mise install` and `mise run` by hand fetch what those name without a sum, while `ci-exec.sh` and `MISE_LOCKED=1` still refuse it.
- **Fetched when a check runs:** a program that a person names in their own configuration and has not installed yet, without a sum. If that fails, as it does offline, the check stops with 1. We accept that, because it is their own wish.
- **Stricter in one place:** in a project with its own `mise.toml`, a check on your machine no longer gets a program of that file that is not locked. CI refused it already. `mise lock` helps.
- **We decide again** when mise lets `[tool_config]` reach the tools of a task.

## Not proven

- **On GitHub** the workflows have not run with the variable at the top. It is the same variable that each step had.
- **On Linux** none of this was run by hand. The check `kit-scripts` runs the tests there.
