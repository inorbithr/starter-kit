# How it fits together

```mermaid
flowchart LR
  you([You]) -->|write| agents[AGENTS.md]
  you -->|decide| atlas[(atlas/)]
  agents -->|read at every start| agent[Agent]
  atlas -->|read before a change| agent
  ahto[ahto] -->|who calls this, why is it so| agent
  agent -->|a command| rules{Rules}
  rules -->|harmless| go[It runs]
  rules -->|a question| you
  rules -->|never| stop[Stopped, with the reason]
```

A sentence in `AGENTS.md` is a request, and an agent mostly follows it. A rule is a program between the agent and your machine, and also holds when the agent forgot. Write a sentence first. Make it a rule when breaking it once would hurt.

## What each part is for

| Part | Who reads it | When | Works with |
|---|---|---|---|
| [`AGENTS.md`](../AGENTS.md) | Every agent. `CLAUDE.md` only points to it | At the start of every session | Any agent that knows this file |
| [`atlas/`](../atlas/README.md) | People, and agents that change something | Before the change | Anything that reads files |
| `docs/` | People who use the project | When they want to know how it works now | Anything that reads files |
| [`.mcp.json`](../.mcp.json) | Claude Code. For others, `ahto setup` | At the start | [ahto](https://ahto.dev) |
| [`.ahto/term/workflows.toml`](../.ahto/term/workflows.toml) | Ahto Term | Before each command, push and request | Ahto Term |
| [`.ahto/term/tools/`](tools.md) | Ahto Term. `scripts/run-tool.mjs` without it | When a rule asks them | Ahto Term, or Node |
| `.ahto/term/skills/` | Agents in Ahto Term | When the job comes up | Ahto Term; anybody can read them |
| `scripts/` | You, agents and [CI](ci.md) | Before a push | A shell |

## Who can do what

**Without ahto or Ahto Term** you have the instructions, the records with their check, the docs with theirs, the specs, the tools by hand or in a git hook, and CI, which downloads ahto for itself.

**Only ahto** answers questions about the whole history: who calls this function, what breaks when it changes, which tests cover it, why it is so. It also keeps [tasks](tasks.md). It is open source and runs on your machine.

**Only Ahto Term** stands between an agent and your machine: it stops a command, asks you first, or hides a secret before a request goes to a model. It also opens the kit's tabs. It is in private preview.

## docs or atlas?

`docs/` says how it works now, and is changed with the code. `atlas/` says why, as people thought then, and is not rewritten: a new decision gets a new record. If you are unsure, ask whether the sentence will be wrong after the next change. If yes, it belongs in `docs/`.
