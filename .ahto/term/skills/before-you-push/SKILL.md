---
name: before-you-push
description: What to check before work is called done or pushed. Use before every push and before you say that you are finished.
---

1. Read your whole diff once: `git diff main...HEAD`. Take out what does not belong to the task.
2. Run the tests that `AGENTS.md` names, and read their last lines.
3. Run `scripts/check-atlas.sh`. After a change in `docs/` also `scripts/check-docs.sh`, after one in `atlas/specs/` also `scripts/spec-check.sh`.
4. Look for names, addresses, keys and paths of your own machine in the diff.
5. Say in a few lines what changed, what you tested and what you did not.
6. Commit first. Then push in a command by itself, to a branch: a rule reads what the push carries, and it can not do that when the same line still changes the branch.
7. A push to main needs a person's yes. Never use `--force`. When a rule stops you, say so and fix the cause. Do not look for a way around it.
