# Tasks

An agent forgets everything when its session ends. A task does not. This page is about writing one so that a person knows what will be better, and an agent knows when it is done.

Everything here needs [ahto](https://ahto.dev), which keeps the tasks on your machine.

## A good task

> **A customer gets a reminder on the morning of the pickup**
>
> People order in the evening and forget their bread.
>
> For the worker: the plan is atlas/rfc/0001. Start in reminders.py.
>
> - [ ] test_second_run_sends_nothing passes
> - [ ] The log of one real morning shows the last e-mail before 7:00

1. **The title says what is true afterwards**, for whom. Not "Implement reminder service".
2. **The text says why**, in two or three sentences that somebody outside the project understands.
3. **"For the worker" says where to start**: the record, the file, what was tried already.
4. **The list says how anybody can see that it is done.** "Works well" is not on it. A test, a number or something to look at is.
5. **One result, one task.** When the title needs an "and", make two.

## Step by step

**1. Make the project, once.** `--folder .` ties it to the folder, so that an agent who works here finds it.

```sh
ahto task add "Breadbox" --folder .
```

```
ID                          STATE    HOURS  DUE  TITLE
01MAHADSRPVP0N7Y7C9T9GGTNC  backlog  -      -    Breadbox
```

**2. Add a task below it.** `ready` means that somebody may start; without it the task waits in the backlog.

```sh
ahto task add "A customer gets a reminder on the morning of the pickup" \
  --parent 01MAHADSRPVP0N7Y7C9T9GGTNC --state ready \
  --body "People order in the evening and forget their bread.

For the worker: the plan is atlas/rfc/0001. Start in reminders.py." \
  --accept "test_second_run_sends_nothing passes" \
  --accept "The log of one real morning shows the last e-mail before 7:00"
```

**3. Ask what comes next.** The list leaves out what still waits for another task.

```sh
ahto task ready --folder .
```

```
ID                          STATE  HOURS  DUE  TITLE
01MAHADT68YXF94DNKR6TT1JP5  ready  -      -    A customer gets a reminder on the morning of the pickup
```

**4. Say that you started,** so that nobody else starts it too.

```sh
ahto task state 01MAHADT68YXF94DNKR6TT1JP5 doing
```

**5. Finish it with proof.** Without any, ahto refuses:

```sh
ahto task state 01MAHADT68YXF94DNKR6TT1JP5 done
```

```
ahto: evidence: done needs evidence or a pr: what shows it is done; force_reason skips this rule
```

```sh
ahto task state 01MAHADT68YXF94DNKR6TT1JP5 done --evidence "test_second_run_sends_nothing: Ran 2 tests, OK"
```

ahto keeps the evidence and does not check it. Read it as you would read a pull request.

## The same for an agent

An agent has the same steps as tools. The kit's [`.mcp.json`](../.mcp.json) offers them.

| Step | Command | Tool |
|---|---|---|
| What is there | `ahto task list --folder .` | `task_list_tasks` with `folder` |
| What comes next | `ahto task ready --folder .` | `task_list_next` with `folder` |
| Read one | `ahto task get <id>` | `task_get_task` |
| Add one | `ahto task add` | `task_add_task` |
| Start or finish | `ahto task state <id>` | `task_set_state`, with `evidence` |
| This one waits for that one | `ahto task link <this> <that>` | `task_add_link` |

Reading works right away. For writing, ahto wants a token, so that a web page in your browser can not change your tasks. Put this into the file that your shell reads at its start, and open a new terminal:

```sh
export AHTO_WRITE_TOKEN="$(ahto write-token)"
```

Then tell your agents to use them, with two lines in `AGENTS.md`:

```markdown
- Work comes from ahto tasks. Read the task before you start, set it to doing, and do nothing beside it.
- Set it to done only with evidence: the last lines of the test run, or the pull request.
```

In Ahto Term you see the same tasks as a board, and a plan by days.

## Task or record?

A task says what to do next, and is over when it is done. A [record](../atlas/README.md) says why something is as it is, and stays. Put the task's id into the record's `tasks:` line, and the record's path into the task.
