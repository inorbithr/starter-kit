---
name: write-a-record
description: Write down a request, a proposal, a decision or a measurement in atlas/. Use when a decision is made that somebody could undo by mistake, before a larger piece of work, and after a measurement.
---

1. Pick the kind. What is wanted and how we see that it is done: `prd`. How to build it, before it is built: `rfc`. What was decided and why: `adr`. What was measured: `study`.
2. Look whether a record about this exists. Extend it instead of writing a second one. A decision that changed gets a new record that replaces the old one.
3. Run `scripts/new-record.sh <kind> "<short title>"`. It prints the file. Read the help lines in it.
4. Fill it in with short sentences. Write what was asked, what you found and where, what was decided and what was left out, and why. Delete the "May go" sections that would say nothing.
5. Under "Not proven", say what you believe but have not shown.
6. Draw the parts that change and how they talk to each other. In Ahto Term: `artifact_create` with a picture, then `artifact_export` into `atlas/artifacts/diagrams`. Name the `.svg` on the `Diagram:` line and show it in the text with `![what it shows](../artifacts/diagrams/<name>.svg)`. Without Ahto Term: write a Mermaid drawing into the record and `Diagram: below`. Nothing to draw: `Diagram: none, <the reason>`.
7. Leave the status at `draft`. A person changes it to `accepted`.
8. Run `scripts/check-atlas.sh` and fix each line it prints.
