# Atlas

The project's memory: what was asked, what was decided and why, as people thought then. Plain files beside the code, reviewed like code.

| Folder | Write one when | A good one |
|---|---|---|
| `prd/` | Something new is wanted. For whom, why, and how we see that it is done | [example](https://github.com/inorbithr/starter-kit/blob/main/examples/breadbox/atlas/prd/0001-fewer-forgotten-orders.md) |
| `rfc/` | There is more than one good way to build it, and it is not built yet | [example](https://github.com/inorbithr/starter-kit/blob/main/examples/breadbox/atlas/rfc/0001-a-reminder-job-beside-the-shop.md) |
| `adr/` | A decision was made that somebody could undo by mistake | [example](https://github.com/inorbithr/starter-kit/blob/main/examples/breadbox/atlas/adr/0001-reminders-go-out-by-e-mail.md) |
| `studies/` | Something was measured or tried out | [example](https://github.com/inorbithr/starter-kit/blob/main/examples/breadbox/atlas/studies/0001-how-long-do-500-reminders-take.md) |

A small fix needs no record. `docs/` says how the project works now, and is changed with the code. The records here say why.

`specs/` holds something else: [small models](specs/README.md) of steps that must not go wrong, which a program checks.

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
2. **A decision is not rewritten.** When it changes, write a new one that replaces it. The old one stays, so that nobody has to guess.
3. **Each must-have has a number and a check.** `**M1** what`, then `Check: how somebody sees it`.
4. **Say what is not proven.** An honest gap is worth more than a sure tone.
5. **Every record has a `Diagram:` line.** It names a picture, or says why there is none.
6. **Links lead somewhere.** A link to a file of the project that is not there is an error.

`scripts/check-atlas.sh` checks all of this except whether it is true. It is the one place with the rules: change them there.

## Diagrams

A picture that only one person can open is no picture, so diagrams are saved here and shown in the text. The `Diagram:` line is one of these:

```
Diagram: [how it fits](../artifacts/diagrams/how-it-fits.svg)
Diagram: below
Diagram: none, one file changed
```

- **A saved diagram** is two files in `artifacts/diagrams/`: the `.svg` that people see, and the `.json` that it can be changed from. The record also shows it, with `![what it shows](../artifacts/diagrams/how-it-fits.svg)`. In Ahto Term an agent draws it and saves both files with `ahto-term artifact export art-... --slug how-it-fits`. The `art-` id may stand behind the file name, but not alone.
- **`below`** means a [Mermaid](https://mermaid.js.org) drawing in the same file. It needs no tool: GitHub draws it.
