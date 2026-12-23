# Atlas

The project's memory: what was asked, what was decided and why. Plain files beside the code, reviewed like code.

| Folder | Write one when | Template |
|---|---|---|
| `prd/` | Something new is wanted. Says for whom, why, and how we know it is done | [prd](templates/prd.md) |
| `rfc/` | There is more than one good way to build it, and it is not built yet | [rfc](templates/rfc.md) |
| `adr/` | A decision was made that somebody could undo by mistake | [adr](templates/adr.md) |
| `studies/` | Something was measured or tried out | [study](templates/study.md) |

A small fix needs no record.

## Rules

1. **One subject, one record.** Extend the one that exists.
2. **The file name is the number and a short name**: `0002-how-we-sign-in.md`. Numbers are used once in each folder.
3. **Say what is not proven.** An honest gap is worth more than a sure tone.
4. **Every record has a `Diagram:` line.** It names a picture, or says why there is none.

`scripts/check-atlas.sh` checks the numbers, the first lines and the diagrams. Run it in your CI.

## The Diagram line

One of these:

```
Diagram: art-0123456789abcdef0123
Diagram: ![how it fits](../img/how-it-fits.svg)
Diagram: below
Diagram: none, one file changed
```

The first is a live diagram in Ahto Term. `below` means a [Mermaid](https://mermaid.js.org) drawing in the same file; GitHub shows those.
