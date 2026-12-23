# Atlas

The project's memory: what was asked, what was decided and why. Plain files beside the code, reviewed like code.

| Folder | Write one when | A good one |
|---|---|---|
| `prd/` | Something new is wanted. For whom, why, and how we see that it is done | [example](https://github.com/inorbithr/starter-kit/blob/main/examples/breadbox/atlas/prd/0001-fewer-forgotten-orders.md) |
| `rfc/` | There is more than one good way to build it, and it is not built yet | [example](https://github.com/inorbithr/starter-kit/blob/main/examples/breadbox/atlas/rfc/0001-a-reminder-job-beside-the-shop.md) |
| `adr/` | A decision was made that somebody could undo by mistake | [example](https://github.com/inorbithr/starter-kit/blob/main/examples/breadbox/atlas/adr/0001-reminders-go-out-by-e-mail.md) |
| `studies/` | Something was measured or tried out | [example](https://github.com/inorbithr/starter-kit/blob/main/examples/breadbox/atlas/studies/0001-how-long-do-500-reminders-take.md) |

A small fix needs no record.

## Write one

```sh
scripts/new-record.sh adr "How we sign in"     # prd, rfc, adr or study
scripts/check-atlas.sh
```

The first command copies the [template](templates), fills in the number, the date and your name, and prints the file. In the template, each section has a line of help that GitHub does not show. A section with "May go" can be deleted. A small change fits on one page.

## The lines at the top

| Line | What it holds |
|---|---|
| `title` | The same words as the first heading |
| `number` | The same as in the file name. Each folder counts for itself, and a number is used once |
| `status` | See below. A draft may have gaps, every other status may not |
| `date` | The day it was written |
| `owner` | Who answers questions about it |
| `replaces`, `replaced-by` | Another record, like `adr/0001`, or `none`. Both records say it |
| `tasks`, `pulls` | Lists in brackets: tasks and pull requests that belong to it, or `[]` |

| Kind | Status |
|---|---|
| prd | `draft`, `accepted`, `done`, `dropped`, `replaced` |
| rfc | `draft`, `accepted`, `built`, `rejected`, `replaced` |
| adr | `draft`, `accepted`, `rejected`, `replaced` |
| study | `draft`, `done`, `replaced` |

## Rules

1. **One subject, one record.** Extend the one that exists.
2. **A decision is not rewritten.** When it changes, write a new one that replaces it. The old one stays, so that nobody wonders.
3. **Each must-have has a number and a check.** `**M1** what`, then `Check: how somebody sees it`.
4. **Say what is not proven.** An honest gap is worth more than a sure tone.
5. **Every record has a `Diagram:` line.** It names a picture, or says why there is none.

`scripts/check-atlas.sh` checks all of this except whether it is true. It is the one place with the rules: change them there.

## The Diagram line

One of these:

```
Diagram: below
Diagram: ![how it fits](../img/how-it-fits.svg)
Diagram: art-0123456789abcdef0123
Diagram: none, one file changed
```

`below` means a [Mermaid](https://mermaid.js.org) drawing in the same file; GitHub shows those. `art-` is a live diagram in Ahto Term.
