---
title: "How long do 500 reminders take?"
number: 0001
status: done
date: 2026-03-09
owner: "Oliver Marsh"
replaces: none
replaced-by: none
tasks: ["breadbox-44"]
pulls: []
---

# How long do 500 reminders take?

Diagram: none, one program and one service

## Question

The job starts at 5:30 and must end before 7:00. Is that enough for 500 orders, five times our best day? We expected about ten minutes, one second for each e-mail. If it is more than an hour, the job has to send several at once.

## Method

- Machine: the shop's own server, 2 cores, 4 GB, while the shop was open.
- Version: commit `4f2a9c1`, Python 3.14.
- Data: `make fake-orders N=500 SEED=7`, all sent to the mail service's test address, which answers like the real one but delivers nothing.
- Command: `time REMINDERS=test python -m breadbox.reminders`
- Five runs, one after the other, with an empty `reminders` table before each.

## Result

| Run | Time | Sent | Failed |
|---|---|---|---|
| 1 | 3 min 58 s | 500 | 0 |
| 2 | 3 min 41 s | 500 | 0 |
| 3 | 3 min 44 s | 500 | 0 |
| 4 | 9 min 12 s | 497 | 3 |
| 5 | 3 min 49 s | 500 | 0 |

In run 4 the service answered "too many requests" for five minutes. The job waited and went on, but gave up on three.

## What it means

Yes: 500 reminders fit into the time, also on a bad day, and one after the other is enough.

It does not show how the real address behaves at 5:30, when other shops send too. It also found a mistake: three customers would have got nothing, so the job now tries those again at the end.

## Not proven

- That the last fix works against the real service. It has a test with a made-up answer only.
