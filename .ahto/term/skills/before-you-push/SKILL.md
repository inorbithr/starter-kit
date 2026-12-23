---
name: before-you-push
description: What to check before work is called done or pushed. Use before every push and before you say that you are finished.
---

1. Read your whole diff once: `git diff main...HEAD`. Take out what does not belong to the task.
2. Run the tests that `AGENTS.md` names, and read their last lines.
3. Run `scripts/check-atlas.sh`.
4. Look for names, addresses, keys and paths of your own machine in the diff.
5. Say in a few lines what changed, what you tested and what you did not.
6. Push to a branch. A push to main needs a person's yes. Never use `--force`.
