# Troubleshooting

Only messages that really came up, with what helped. Add yours the same way: the exact words, what they mean, what to do.

## Copying and checking

**`... is not the top folder of a git repository. Run 'git init' there first.`** The kit goes into the top folder, where `.git` is. Give `add-to.sh` that folder.

**`"Decision" is empty`**, from `check-atlas.sh`. A record that is not a draft may have no gaps. Write the section, or set `status: draft` until you can.

**`the link getting-started.md leads nowhere`**, from `check-docs.sh`. The page was renamed or never written. Links are relative to the page that they stand in.

**`The specs are checked with Java 11 or newer, and it is not here.`** Only `spec-check.sh` needs Java, and only when a project has specs.

## GitHub

**`startup_failure`** on `.github/workflows/merge.yml`. The run has no job and no log, and the check `rules` never reports. In a public repository GitHub blocks the event `pull_request_target` until a policy allows it. `conflicts.yml` needs one too. Make [the two policies](ci.md#the-two-policies), then push or edit the pull request's text. When `rules` is required already, every pull request waits until then.

## mise

**`This needs mise, which gets the programs of mise.toml`** Install it from the address in the message, 2026.12.2 or newer, and run the command again. Your shell does not need to "activate" mise: the scripts call it by name, so it has to be on `PATH`, also for a git hook or an agent.

**`mise version 2026.12.0 is required`** Your mise is too old to read the lock. Update it.

**`Config files in ... are not trusted.`** mise asks before it reads a project's file that can run things. Read `mise.toml`, then run `mise trust` in the project. It trusts that project and no other.

**`mise WARN  Failed to resolve tool version list for go: [~/.config/mise/config.toml] go@latest: go@latest is not in the lockfile`** in each new shell, and your own `go` is not found in this folder. The project has an older `mise.toml` of this kit. Its line `locked = true` under `[settings]` holds for your programs too. Take that line out and put these two above `[settings]`. Do not follow the hint in the message.

```toml
[tool_config]
locked = true
```

**`... is not in the lockfile`** or **`No lockfile checksum found`** A program in `mise.toml` has no sum in `mise.lock`, so it is not installed. Run `mise lock` and commit the lock.

## ahto

**`Failed to connect`** next to `ahto` in `claude mcp list`. Nothing answers at the address in `.mcp.json`. Start it with `ahto serve --background`, or set `AHTO_MCP_URL` when it runs somewhere else. Each session looks once, at its start: open a new one.

**`this write needs the gateway's write token in the Ahto-Write header`** An agent may read tasks and not write them, because the token is missing. See [the same for an agent](tasks.md#the-same-for-an-agent).

**ahto knows an older version of a function.** It answers from commits, not from files that you have just changed. While `ahto serve` runs, it looks for new commits every five minutes, or as often as you said with `ahto crawl . --sync-every 1m`.

**`ahto: lake: another ahto process is writing this lake`** `ahto serve` is running, and only one ahto process can write at a time. You do not need the crawl: the server takes new commits by itself. For another repository, stop it with `ahto serve --stop`, crawl, and start it again.

**`ahto: evidence: done needs evidence or a pr`** That is on purpose and not a fault: say what shows that the task is done, with `--evidence`.

## Ahto Term

**`... its workflow could not finish (the tool “push-check” waits for your approval; nothing runs before you approve it), so it was refused`** Tools are approved one by one, also in a project that you have approved. Press **Approve** in the notification, or open **File > Manage Tools**. The agent can then try again.

**`... its workflow could not finish (Term cannot tell what this push sends: “git commit -m x” in the same line may change the branch before it is pushed ...)`** The rule reads what a push carries, and a line that commits and pushes at once changes that. The agent has to commit first and push in a line by itself. The message ends with "Ask for it again when Ahto Term is back", which is misleading here: asking again does not help, splitting the line does.

**`... “--tags” sends more than one branch or tag, and one check reads one`** Push the branch and the tags in two commands.

**A push is refused because its diff is larger than 900 KB.** That is the most that a tool is given. Often a generated file is the reason. If the push is right, push it yourself in a shell of your own: rules apply only to agents.

**The rule for `git push origin "$BRANCH"` asks every time.** The rule sees the command and not what the variable holds. Write the branch's name. The same goes for `git push origin "$BRANCH" -f`: with the `-f` at the end it asks and does not stop.

**A forced push came through.** A rule reads the command. It does not see what a script does inside. Protect the branch on your git host too: that is the wall, the rule is the reminder.
