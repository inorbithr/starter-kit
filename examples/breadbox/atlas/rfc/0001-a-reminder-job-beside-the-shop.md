---
title: "A reminder job beside the shop"
number: 0001
status: built
date: 2026-03-05
owner: "Oliver Marsh"
replaces: none
replaced-by: none
tasks: ["breadbox-42", "breadbox-43"]
pulls: ["https://example.com/breadbox/pull/58"]
---

# A reminder job beside the shop

Diagram: [the job and what it talks to](../artifacts/diagrams/a-reminder-job-beside-the-shop.svg)

## In short

Customers forget orders, and nothing in the shop reminds them. We add one small job that runs every morning at 5:30 and sends one e-mail for each open order. It costs one new table, about 200 lines of code and one more thing that can fail before sunrise.

## Problem

[Fewer forgotten orders](../prd/0001-fewer-forgotten-orders.md) wants a reminder before 7:00 (M1), never twice (M2), that can be turned off (M3), and none for a cancelled order (M4). The shop's code only runs when somebody opens a page, so it can not do anything at 5:30.

## Proposal

![A timer starts the reminder job. The job reads the open orders, writes each one into the table reminders, and only then sends the e-mail. The customer can turn reminders off in the shop.](../artifacts/diagrams/a-reminder-job-beside-the-shop.svg)

1. The job reads today's orders that are open and whose customer wants reminders (M3, M4).
2. For each one it adds a row to `reminders`. The order's number is unique there, so a second run can not add it again (M2).
3. Only then it sends the e-mail, and writes the time into the row.

![The first run adds order 1204 and sends one e-mail. The second run tries to add it again, and the table says that it is there already.](../artifacts/diagrams/one-reminder-and-a-crash.svg)

The second run starts with arrow 6. The job had stopped too early to know what it had done, and the table remembers for it.

If the job dies between 2 and 3, that one customer gets no reminder. We prefer that to sending it twice.

## Why the row comes first

Our first idea was the other way round: send, then write the row. It looked safer, because nobody is forgotten. We wrote both orders down as a small model, [Reminder.tla](../specs/Reminder.tla), and let the checker try every way in which the steps can follow each other. It broke `NeverTwice` in three steps:

1. The job sends the e-mail for order 1204.
2. The job stops before it writes the row.
3. The job starts again, finds no row for 1204, and sends the e-mail again.

With the row first, `NeverTwice` holds in all 37 states. The price has a name too: `NobodyForgotten` breaks, and the model keeps that as a known gap. The three steps are now the test `test_crash_between_the_two_steps`.

## Other ways

- **Send it when the order is made, for later.** The mail service can wait and send. No job at all, but a cancelled order would still get its reminder, because we can not call it back.
- **A list on paper for the counter.** Free, and Oliver would do it. But calling 45 people before 7:00 takes longer than the baking.
- **Change nothing.** It costs about 74 loaves a month.

## Risks

- **The job does not run, and nobody sees it.** It writes one line when it ends. The shop's morning page turns red when that line is missing at 6:00.
- **Private data.** The job reads names and e-mail addresses that the shop already has. The new table holds only the order's number and a time.

## Rolling out and taking back

1. Create the table. The shop does not use it yet.
2. Run the job for a week with `REMINDERS=print`: it writes what it would send, and sends nothing.
3. Turn it on for the customers of one pickup point, for three days.
4. Turn it on for all.

The way back: set `REMINDERS=off`. It works from the next morning, and no data has to be changed. An e-mail that is sent can not be taken back.

## How it is tested

The four tests named in the PRD, and `test_crash_between_the_two_steps`, which ends the job between its two steps and runs it again.

## Not proven

- That 5:30 is early enough on a day with many more orders. [The study](../studies/0001-how-long-do-500-reminders-take.md) measured 500, and we have never had more than 96.
