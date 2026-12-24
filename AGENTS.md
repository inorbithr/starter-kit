# How to work in this project

For every coding agent. Change this file to fit your project: keep it short, because every agent reads all of it, every time.

## The project

- What it is: *one sentence.*
- Build: *the command.*
- Test: *the command. Say which tests to run for a small change.*

## Before you change code

1. Look whether it exists already. Extend what is there before you add a second one.
2. Ask ahto first, if it runs (`.mcp.json` names it): `explain_symbol` for what a function is and who calls it, `impact` for what a change touches, `relevant_tests` for the tests to run. Search by hand when ahto has no answer.
3. Read the record in `atlas/` that belongs to it. It says why the code is as it is.

ahto answers from commits. Read a file you have just changed from disk.

## While you work

- Make small changes and test each one.
- Do not loosen a check to make it pass. Fix the cause.
- Say what you ran and what it said. If you did not test something, say that.

## Before you say it is done

- The tests pass, and you have seen them pass.
- `scripts/check-atlas.sh` passes.
- A decision that somebody could undo by mistake has a record in `atlas/`.
- A change that a user notices changes its page in `docs/` in the same pull request.
- A change to a protocol that has a spec in `atlas/specs/` changes the spec too, and `scripts/spec-check.sh` passes.

## Who merges

A person, unless `ci/merge.json` says `"merge": "author"`: then you do, when everything is green, as the skill `before-you-push` in `.ahto/term/skills/` says. A stranger's change, a change to the rules or a weaker check always waits for the owner's yes. Never give that yes yourself, and never take a label `hold` away that somebody else set.

## Never

- No password, token or key in a file, a commit or a message.
- No force push, and no push to main without a person's yes.
- No customer's name or data in code, tests or records. Make examples up.
