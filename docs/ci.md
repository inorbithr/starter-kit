# CI

Every pull request and every push to `main` runs the checks in [`ci/checks.json`](../ci/checks.json). [ahto](https://github.com/inorbithr/ahto), which CI downloads, plans and runs them. A check that passed on the same files before does not run again. All of it ends in one job, `gate`. A second job, `rules`, says whether the owner has to be asked: see [Who merges](#who-merges).

```mermaid
flowchart LR
  push([pull request or push to main]) --> checks[job checks<br>ahto check run]
  push --> pr[job pull-request<br>text, tests, guards]
  checks <--> store[(passes from before)]
  checks --> gate{job gate}
  pr --> gate
  pull([pull request]) --> rules[job rules<br>main's copy, reads only]
  gate -->|green| merge([it may be merged])
  rules -->|green| merge
```

## Set it up

**1. Copy the files.** From the starter kit, with your project in `~/code/my-project`:

```sh
scripts/add-to.sh ~/code/my-project
```

From `.github/` you get four workflows and the pull request template. Who owns the code, issue forms and dependency updates are yours to write. It leaves a file of yours alone and says `kept`. If that is your own `.github/workflows/ci.yml`, compare the two by hand. A project with an older copy of the kit does the same for `ci/checks.json`, `scripts/ci-pr.py` and `scripts/ci-pr-test.py`: `scripts/ci-merge.py` needs the new ones. The checks named `kit-` in this kit's `ci/checks.json` are about the kit itself and are not copied.

You want no CI from here? Delete `ci.yml`, `security.yml`, `merge.yml` and `conflicts.yml` in `.github/workflows/`, `ci/`, `scripts/ci-*` and `.github/PULL_REQUEST_TEMPLATE.md` in your project.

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

**What is checked, and when.** mise checks a download against the sha256 in `mise.lock` when it installs a program. One that has none there is refused: in CI, by `scripts/ci-exec.sh`, and by `[tool_config]` in `mise.toml` when you run mise by hand. By hand it does not reach what a `.tool-versions` file or a `mise.toml` in a subfolder names: `mise install` and `mise run` fetch that without a sum, unless you set `MISE_LOCKED=1`. mise does not read the installed file again before each run. Somebody who can write into mise's folder on your machine can change what runs.

**Your own programs stay yours.** The lock is for the project's programs. What you have in `~/.config/mise/config.toml` works in this folder as everywhere else. `mise install` also gets what is missing of those. For the project's alone:

```sh
MISE_LOCKED=1 MISE_IGNORED_CONFIG_PATHS=~/.config/mise mise install
```

The lock holds sums for Linux and macOS, x86_64 and arm64. It holds none for Windows, and the scripts were not run there. Use WSL.

**4. Open a pull request.** Its text needs a part that says what you ran (the template has the heading):

```md
## Tested
`scripts/ci-local.sh` passes.
Guards: this pull request sets CI up.
```

The second line is needed because this pull request adds the workflows.

**5. Say who the owner is.** Write `.github/CODEOWNERS` with a line `* @your-name`. Whom it names for `.github/` can say yes to a change of the rules. Name a person: a team cannot write a comment.

**6. Set up GitHub, in this order:** the files on `main`, two policies if the repository is public, one try, and only then `gate` and `rules` as required. [What to set on GitHub](#what-to-set-on-github) has the list and [the order](#the-order). On GitHub's free plan a private repository cannot require a check, so there both can only warn you.

## Who merges

| The pull request | What happens |
|---|---|
| **An ordinary change**, by somebody who may push here, from a branch of this repository | `rules` is green at once. Who merges is your choice, see below |
| **A change to the rules or a weaker check**, by anybody, the owner too | `rules` is red until the owner says yes to that exact commit |
| **A stranger's**: from a fork, by a robot, or by somebody who may not push here | The same |

**The choice** is one line in [`ci/merge.json`](../ci/merge.json):

- `"merge": "person"` is what you get. A person looks and merges.
- `"merge": "author"`: the author, also when it is an agent, merges without a question once every required check is green. The skill [before-you-push](../.ahto/term/skills/before-you-push/SKILL.md) has the command. This kit's own repository works like that.

The line tells people and agents what to do. The settings below are what holds them to it.

**What is a rule?** The list `rule_files` in the same file, and nowhere else: `ci/`, `scripts/`, every path with a part that begins with a dot, `CODEOWNERS`, the files `AGENTS` and `CLAUDE`, the page and the templates of `atlas/`, and what mise, Rust and the scanners read. It holds itself. A deleted file counts, and so does the old name of a moved one. Add what decides in your project, such as a `Makefile`. The second list, `rule_files_once_there`, names linter settings: the first ones of a project are no loss, a change to them is a question. In both, `*` stays inside a folder, `**/` is any folder or none, and a name that ends with `/` is a file or a whole folder. Capital letters make no difference.

**What is a weaker check?** What `scripts/ci-pr.py` sees: a test that was removed, switched off or emptied. And a pull request whose text has a line `Tests:` or `Guards:`, because such a line says that a check changed. It does not see everything: see [When a check stops you](#when-a-check-stops-you).

**The yes** is a comment on the pull request, by a person whom `CODEOWNERS` names, with this line. The red job prints it, with the commit:

```
gate: yes <the full commit>
```

Then run the job again; it prints that command too. A new commit needs a new yes. A comment that was edited does not count.

**To stop a pull request,** also one that is green, give it the label `hold`. It turns `rules` red, with an owner's yes too. Take the label away and `rules` looks again by itself. GitHub lets only people with the triage role or more set labels, so a stranger cannot.

**Two pull requests with the same head commit** share one result on GitHub. So the label `hold` and a line `Tests:` or `Guards:` on the other one count here too. A yes counts only where it was written. A stranger can open such a pull request too, from a fork with a commit of ours as its head. Its red result then lands on ours and only delays it: close theirs and run our job again.

**When it cannot see all,** it does not guess. A list of files that GitHub cuts, at 3000, or more than 200 files that may hold tests wait for the yes. A stranger's tests are not read, because it is held anyway and GitHub answers only so many questions in an hour. When GitHub does not answer, or the pull request changes while it looks, the job is red and says so.

**When main breaks a pull request,** the workflow `conflicts` gives it the label `conflict` and one comment that says how to repair it. Both follow by themselves: after each push to `main`, after a push to a pull request with that label, and every six hours. GitHub itself refuses to merge a conflict.

### Why a pull request cannot judge itself

GitHub takes `ci.yml` from the pull request, so a change could soften its own `gate`. It takes `merge.yml`, the script and the list from `main`, and these hold every change to `ci.yml`. `merge.yml` checks out nothing of the pull request and runs nothing of it. It reads the files as text through GitHub's API, and its token can only read. `conflicts.yml` is the one that may write, on pull requests only, and it reads no file of theirs.

### What to set on GitHub

All of it is in the repository's settings. The kit cannot set it for you.

| Where | Set | Without it |
|---|---|---|
| Actions > **Policies**, in a public repository: [two policies](#the-two-policies), one for `merge.yml` and one for `conflicts.yml` | Each names that one file and the events it may use | GitHub blocks both on a pull request: the run ends with `startup_failure`, has no job, and `rules` never reports |
| Rules > Rulesets, for the default branch: **Require status checks to pass** | `gate` and `rules`, both with the source **GitHub Actions** | Nothing here stops a merge. The red marks, the yes and `hold` only warn |
| The same ruleset: **Require a pull request before merging**, **Block force pushes** | On | A push to `main` goes past every check |
| The same ruleset: **Bypass list** | Empty | Whoever is on it can merge what is red |
| General > Pull Requests: **Allow auto-merge** and **Allow squash merging** | On, for `"merge": "author"` | GitHub refuses the command of the skill. A person merges |
| The same ruleset: **Required approvals** | 0 for `"merge": "author"`. 1 for `"merge": "person"` in a team. Nobody can approve their own pull request, so 0 when you work alone | With 0, "a person merges" is a sentence in `AGENTS.md` and no wall |
| Actions > General: **Workflow permissions** | Read | A workflow that names no rights gets more than it needs |
| Actions > General: **Approval for running fork pull request workflows** | For all external contributors | A stranger's code runs in `ci.yml` before anybody looked |

#### The two policies

In a public repository GitHub blocks the event `pull_request_target` until a policy allows it. That is a good default: a workflow with this event that runs a stranger's code can give away the repository. These two [run nothing of the pull request](#why-a-pull-request-cannot-judge-itself). A private repository does not need the policies. Make them before you turn one public.

In Settings > Actions > Policies, make one policy for each file, with the enforcement **Active**, that file as the only target, and these events:

| Target | Events |
|---|---|
| `.github/workflows/merge.yml` | `pull_request_target`, `merge_group` |
| `.github/workflows/conflicts.yml` | `push`, `schedule`, `pull_request_target` |

Never leave the target out. Such a policy is for every workflow, and an event that it does not name stops working, `push` in `ci.yml` too.

Or from a shell, in the project's folder, as somebody who administers the repository:

```sh
allow() {
  gh api 'repos/{owner}/{repo}/actions/policies' --input - <<END
{"name": "$1 may use pull_request_target", "enforcement": "active",
 "conditions": {"workflow_path": {"include": [".github/workflows/$1.yml"], "exclude": []}},
 "rules": [{"type": "restrict_action_events", "parameters": {"allowed_events": [$2]}}]}
END
}
allow merge '"pull_request_target", "merge_group"'
allow conflicts '"push", "schedule", "pull_request_target"'
```

`gh api 'repos/{owner}/{repo}/actions/policies'` shows what is there. GitHub's own pages: [Securely using pull_request_target](https://docs.github.com/en/actions/reference/security/securely-using-pull_request_target) and [Governing execution of GitHub Actions workflows](https://docs.github.com/en/actions/how-tos/administer/control-workflow-execution).

#### The order

1. **The files on `main`.** Both workflows run only from there.
2. **The policies**, in a public repository.
3. **One try**, on a pull request of your own that you do not merge. Look at `rules` each time:
   - An ordinary change, such as a word in a page of `docs/`: green.
   - The label `hold`: red. Take it away: green again.
   - A changed rule file, such as a new file in `ci/`: red, and the job names the file.
4. **Then require `rules`.** Before it reports, every pull request would wait for ever. One that was open earlier needs a push or an edit first.

### What this does not stop

- **Agents who use the owner's account.** GitHub cannot tell them from the owner, so one could write the yes, take `hold` away or change the settings. In Ahto Term a rule asks a person before a command with that line runs, which is good against mistakes. A real wall is an account of their own for the agents, and it is one only when all of this is true:
  - That account may write and not administer.
  - The owner's own login is not on the machine user that the agents run as.
  - `CODEOWNERS` names only the rule files, `/.github/` among them. With `*` every change would wait for a review.
  - **Require review from Code Owners** is on.
- **Required checks stop mistakes.** They do not stop somebody who may push here and means harm.
- **A rule that is not on the list.** A `package.json` or a `pyproject.toml` can switch checks off too. They are not on it, because they change with every new package.
- **An older `main`.** The checks ran against `main` as it was. **Require branches to be up to date** closes that, and then each merge sends the others around again.
- **The moment between.** When a text is edited or a label is set after everything was green, GitHub starts `rules` again. Until that run is there, some seconds, the old result stands.

## The reviewer's tab

In Ahto Term the kit brings a tab type, `Starter: reviewer`: an agent that reads and changes nothing. Open it once. Each time an agent in the project pushes, a rule in [`workflows.toml`](../.ahto/term/workflows.toml) tells it, and it answers `pass <commit>`, or `hold <commit>` with the reason. Ahto Term has no trigger for a new commit, so one that is not pushed is not read, and neither is a push from outside Ahto Term. When no such tab is open, the push goes on.

Its word is advice for the author and no check on GitHub. To stop a merge for real, set the label `hold`.

## The files

| File | What it does | Change it when |
|---|---|---|
| `ci/checks.json` | The checks, and the files each one reads | You add or change a command |
| `mise.toml`, `mise.lock` | The programs and their versions, the commands, and the sha256 of each download | You move to a newer version |
| `.github/workflows/ci.yml` | The three jobs | Your setup differs (see below) |
| `ci/merge.json` | Who merges, and which files are the rules | You decide otherwise, or a file of yours decides whether checks pass |
| `.github/workflows/merge.yml`, `conflicts.yml` | The jobs `rules` and `conflicts` | Rarely |
| `scripts/ci-merge.py`, `ci-merge-test.py` | What those two run, and its cases | It judges wrongly |
| `.github/workflows/security.yml` | Once a day: packages with known security holes, and keys anywhere in the history | You want another hour |
| `scripts/ci-local.sh` | The same checks on your machine | Rarely |
| `scripts/ci-pr.py`, `ci-pr-test.py` | The pull request's text, tests and guards, and their cases | A gate judges wrongly |
| `scripts/ci-secrets.sh`, `ci-dependencies.py`, `ci-workflows.sh`, `ci-merge-markers.sh` | One check each | Rarely |
| `scripts/ci-base.sh`, `ci-exec.sh` | Which commit to compare with, and how a program of `mise.toml` is run | Rarely |

Things you may need to change:

- **Another setup.** `ci.yml` gets a program or language only when a check that will run `needs` it: from mise when `mise.toml` names it, and Go from your `go.mod`. It uses `npm ci` and `requirements.txt`. For pnpm, yarn or an editable Python install, change that step. For another toolchain, add it to `mise.toml`, run `mise lock` and give the check `"needs": ["java"]`.
- **Your own `mise.toml`.** `add-to.sh` leaves it alone and writes the kit's programs and commands into `.config/mise/conf.d/starter-kit.toml`, with their sums in `.config/mise/mise.lock`. mise reads both files. Where both name the same program or task, yours wins. It does not lock your programs. But CI and these scripts refuse one that has no sum in a lock, so run `mise lock` once for yours. `mise install` by hand is as strict only with `MISE_LOCKED=1`.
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
| `rules`: held | The owner says yes, or the reason goes away. With the label `hold`: ask who set it |
| `rules`: it cannot tell | Run the job again. It says what was missing |
| `rules` never reports, and the run of `merge.yml` ends with `startup_failure` | A public repository without [the policies](#the-two-policies). Make them, then push or edit the text |

After a line `Tests:` or `Guards:` the pull request also waits for the owner's yes.

`text`, `tests` and `guards` read words and patterns, so they can be wrong. They were run on 300 merged changes from each of 10 public projects (2684 changes by people):

- `tests` stopped 43 of them (1.6%). By a reading of commit subjects and samples, these did remove, skip or replace tests. It asks for one line.
- `guards` stopped about 268 (10%). They did change CI or lint settings, though most weakened nothing. A change that only moves a pinned version does not count. The list was shorter then: today all of `scripts/` and every path with a dot is on it, so it stops more.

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
- A private repository uses your plan's minutes. GitHub rounds each job up to a whole minute, so a run is at least 3 minutes, plus your tests, and 1 more for `rules`. An edit of the text or a label starts `rules` again. The daily run is at least 1 minute a day, `conflicts` at least 4.
- A run of this kit before it used mise: `checks` took 32 seconds and `macos` 27. With mise the programs that a check needs are downloaded in each run. That time has not been measured on GitHub yet.
- On your machine, a run with nothing changed takes well under a second.

No account or key is needed. `dependencies` sends package names and versions to osv.dev.

## What it does not do

It does not deploy, release or publish. It does not measure coverage. In your project it runs on one system, Linux, with one version of your language. It does not check the text of a pull request from Dependabot or Renovate, and those always wait for the owner's yes. The language setup steps have not run on GitHub yet; their commands were run by hand in a Linux container.
