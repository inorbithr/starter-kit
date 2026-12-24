# .ahto

What this project brings to ahto and Ahto Term. It is committed, so everybody who opens the project has the same.

| File | What it does |
|---|---|
| `term/types/*.toml` | Kinds of tabs: an agent that builds, an agent that reviews each push, the tests |
| `term/workflows.toml` | Rules: what is stopped, and what a person is asked about |
| `term/tools/<name>/` | Small programs that a rule asks: is there a key in this push, can this command be taken back |
| `term/improver.toml` | Files and folders that never go to a model |
| `term/skills/<name>/SKILL.md` | How to do a job here, step by step, for an agent |
| `term/local/` | Your own changes. Git ignores this folder |
| `networks/` | Which private network this project belongs to |

## The first time

1. Open a tab in the project. A quiet bar says that the project brings settings.
2. Press **Review**. You see each item, with its exact command.
3. Press **Approve**. A later change asks again and shows only what is new.
4. Approve each tool when a notification asks. Until then a command that needs the tool is refused.

A rule that only stops something works before you approve. A rule that does something waits for you.

## Change something for yourself only

Put a file with the same name into `term/local/`. An entry with the same id or name takes the place of the shared one.

## No secrets

Everything here is committed. Never write a password, a token or a key into these files.
