---
title: "Finished pull requests merge, rule changes wait for the owner"
number: 0002
status: accepted
date: 2026-12-24
owner: "The people who keep this project"
replaces: none
replaced-by: none
tasks: []
pulls: []
---

# Finished pull requests merge, rule changes wait for the owner

Diagram: art-39e59b7df3622118e6cf ([who decides a merge](../artifacts/diagrams/who-decides-a-merge.svg))

![Three kinds of pull request go to the check rules, which reads main's list. An ordinary one goes on to GitHub's ruleset. The other two wait for the owner's yes first. The label hold stops all of them.](../artifacts/diagrams/who-decides-a-merge.svg)

## Question

Every pull request waited for a person, also when there was nothing left to decide. Agents write most of them. Who may merge, and when, so that finished work does not wait and an agent cannot change the rules it works under?

Three things were missing. Nothing in words said who merges. GitHub takes `ci.yml` from the pull request itself, so a change could soften its own judge. And nobody was told when `main` had broken an open pull request.

## Options

1. **A person says yes to each one.** Nothing gets in unseen. But most answers are a yes to what the checks have judged already, and a yes that is given without looking protects nobody.
2. **The author merges whatever is green.** The fastest. But an agent could then change a check and merge that itself.
3. **The author merges what is green, except for strangers' changes and changes to the rules.** It needs a program that decides which is which, because the author would be judging their own work. More of our own pull requests ask than option 2 would, as many of them touch `scripts/`.
4. **GitHub's own review by code owners,** for the rule files only. It needs no program of ours. But nobody can approve their own pull request, and here the owner and the agents share one account. It is the better wall once agents have accounts of their own; `docs/ci.md` says what that needs.

## Decision

Option 3, by the owner on 2026-12-24. For somebody who copies the kit, a person's yes stays the default, and merging what is green is one word in `ci/merge.json`: a kit must not switch on for others what they did not choose.

- **One list.** `rule_files` in `ci/merge.json`, always read from `main`. `scripts/ci-pr.py` had a list of its own in its code. It reads this one now.
- **One judge.** The check `rules` runs `main`'s copy of `scripts/ci-merge.py` with `pull_request_target`. It checks out nothing of the pull request, runs nothing of it and may only read. The arrangement is that of ahto's `gate-files`.
- **Only what a program sees counts as a weaker check:** a test that `ci-pr.py` finds removed, switched off or emptied, a rule file, or a line `Tests:` or `Guards:` in the text.
- **The yes** is a line in a comment with the full commit, the same as in ahto. It needs no right to write for the job.
- **`hold`** is a label, and it stops a merge through the same required check.
- **One commit, one result.** GitHub shows the result of a commit on every pull request that has it as its head. So `hold` and the lines `Tests:` and `Guards:` of the other open ones count too.
- **What it cannot see waits for the yes.** It never counts as fine.
- **GitHub merges,** with auto-merge and required checks. No program of the kit has the right to.
- **The mark for conflicts** is a workflow of its own, because it is the only one that needs the right to write.

## What follows

- **Easier:** finished work does not wait, and a question to the owner means that there is something to decide. A project that copies the kit gets the same judge, with the switch off.
- **Harder:** `gate` and the reviewer carry what a person's look carried before. The owner has to set `rules` as a required check by hand, after this is on `main`, and in a public repository two policies before that. A gap in the list is a gap in `main`.
- **We decide again** when something gets into `main` that the owner would have stopped, when the owner is asked mostly about nothing, or when agents have accounts of their own.

## Tried on GitHub

On 2026-12-24, after this was on `main`, with [pull request 5](https://github.com/inorbithr/starter-kit/pull/5), which was made for it and closed:

| What | `rules` |
|---|---|
| The first run of `merge.yml` | None. The run ended with `startup_failure` and had no job |
| The same commit after the two policies, an ordinary change | Green |
| With the label `hold` | Red |
| The label taken away | Green |
| A new file in `ci/` | Red, and it named the file and the line for the yes |

**What nobody had seen before:** in a public repository GitHub blocks `pull_request_target` until an Actions policy allows it ([GitHub's page](https://docs.github.com/en/actions/reference/security/securely-using-pull_request_target), read on 2026-12-24). So there is one policy for each of the two workflows, for that file only and with only its own events. One policy for all workflows would have opened the event for a later workflow too, and stopped every event that it does not name. `rules` became required after the tries. [The order](../../docs/ci.md#the-order) is for everybody who copies the kit.

`conflicts` ran after the push to `main` and was green. There was nothing to mark.

## Not proven

- **An owner's yes** on a real change to the rules. The cases are made up.
- **A real conflict.** `conflicts` has not set its label or written its comment on a real pull request.
- **Required checks stop mistakes.** They do not stop somebody who may push here and means harm.
- **Agents who work with the owner's account** can write the yes. A rule in Ahto Term asks a person first. It reads the command, not what a script does inside.
- **The reviewer's tab** was not watched at work. Ahto Term's own program reads the rule and the type without a complaint, and says that it types the line once the push goes on.
