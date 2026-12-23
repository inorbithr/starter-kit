---
name: write-a-record
description: Write down a request, a proposal, a decision or a measurement in atlas/. Use when a decision is made that somebody could undo by mistake, before a larger piece of work, and after a measurement.
---

1. Pick the kind. What is wanted and how we know it is done: `prd`. How to build it, before it is built: `rfc`. What was decided and why: `adr`. What was measured: `studies`.
2. Look whether a record about this exists. Extend it instead of writing a second one.
3. Copy the template from `atlas/templates/` to `atlas/<kind>/<next free number>-<short-name>.md`.
4. Fill it in with short sentences. Write what was asked, what you found and where, what was decided and what was left out, and why.
5. Say what is not proven.
6. Draw the parts that change, or write on the `Diagram:` line why there is nothing to draw.
7. Run `scripts/check-atlas.sh`.
