---
name: before-you-push
description: What to check before work is called done, pushed or merged, and who merges. Use before every push, before every merge and before you say that you are finished.
---

1. Read your whole diff once: `git diff main...HEAD`. Take out what does not belong to the task.
2. Run the tests that `AGENTS.md` names, and read their last lines.
3. Run `scripts/check-atlas.sh`. After a change in `docs/` also `scripts/check-docs.sh`, after one in `atlas/specs/` also `scripts/spec-check.sh`.
4. Look for names, addresses, keys and paths of your own machine in the diff.
5. Say in a few lines what changed, what you tested and what you did not.
6. Commit first. Then push in a command by itself, to a branch: a rule reads what the push carries, and it can not do that when the same line still changes the branch.
7. A push to main needs a person's yes. Never use `--force`. When a rule stops you, say so and fix the cause. Do not look for a way around it.

## Then: who merges

Read `git show origin/main:ci/merge.json`. Without that file, or with `"merge": "person"`, a person merges: say that it is ready, and stop.

With `"merge": "author"` you merge your own pull request, without a question, when all of this is true:

- `gh pr checks <number> --required` lists both `gate` and `rules`. When `rules` is not there, nothing on GitHub holds the pull request back, so a person merges.
- It is no draft, and nobody holds it: no label `hold`, no open question. A reviewer who is at work has said `pass` to your newest commit.

```sh
gh pr merge <number> --auto --squash --match-head-commit <full commit>
```

GitHub then merges it once every required check is green. Never use `--admin`.

GitHub would merge a later push the same way, before the reviewer has seen it. So before you push to it again, switch that off, and give the command above again only after the reviewer's word on the newest commit:

```sh
gh pr merge <number> --disable-auto
```

When `rules` is red, it says why: the change comes from a stranger, touches the rules or weakens a check. Ask the owner, and name the pull request, the commit and the reasons. Only the owner writes the line that opens it. Then start that job again with the command it prints. A new commit needs a new yes.
