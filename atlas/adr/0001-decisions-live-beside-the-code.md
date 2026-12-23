---
title: "Decisions live beside the code"
status: accepted
date: 2026-12-23
---

# Decisions live beside the code

Diagram: below

## Asked

Where do we write down why something is as it is, so that the next person and the next agent find it?

## Decision

In this repository, in `atlas/`, as plain Markdown files. A change to a decision goes through the same review as a change to the code.

```mermaid
flowchart LR
    person[A person asks] --> agent[An agent works]
    agent -->|reads first| atlas[(atlas/)]
    agent -->|changes| code[(code)]
    agent -->|writes why| atlas
    atlas -->|the next agent starts here| agent
```

## Why, and what we give up

- **An agent reads files.** It has no access to a wiki, and a chat ends.
- **Code and reason stay together.** An old version of the code has the reasons of that time beside it.
- **It needs no tool.** Any editor and any agent can read it.

We give up the comfort of a wiki: no comments beside the text, no page for people without access to the repository.

## Not proven

- That records stay up to date by themselves. `scripts/check-atlas.sh` sees whether a record has its parts. It can not see whether the text is still true.
