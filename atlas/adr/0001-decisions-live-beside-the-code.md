---
title: "Decisions live beside the code"
number: 0001
status: accepted
date: 2026-12-23
owner: "The people who keep this project"
replaces: none
replaced-by: none
tasks: []
pulls: []
---

# Decisions live beside the code

Diagram: below

## Question

Where do we write down why something is as it is, so that the next person and the next agent find it? A chat ends, and an agent starts every day knowing nothing about yesterday.

## Options

1. **Files in this repository.** Every agent can read them, and they change in the same review as the code. But there are no comments beside the text, and nobody without access to the repository can read them.
2. **A wiki.** It is comfortable to write in. But an agent does not see it, and it does not go back in time with the code.
3. **Commit messages only.** They need nothing new. But a decision is hard to find in them, and one that was thrown out leaves no trace.

## Decision

They live in `atlas/`, as plain Markdown files, because an agent reads files and because the old code then has the reasons of its time beside it.

```mermaid
flowchart LR
    person[A person asks] --> agent[An agent works]
    agent -->|reads first| atlas[(atlas/)]
    agent -->|changes| code[(code)]
    agent -->|writes why| atlas
    atlas -->|the next agent starts here| agent
```

## What follows

- **Easier:** any editor and any agent can read them, with no tool and no account.
- **Harder:** somebody has to keep them true. A record that is wrong is worse than none.
- **We decide again** if people stop writing them.

## Not proven

- That records stay up to date by themselves. `scripts/check-atlas.sh` sees whether a record has its parts. It can not see whether the text is still true.
