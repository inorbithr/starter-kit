---
title: "Fewer forgotten orders"
number: 0001
status: accepted
date: 2026-03-02
owner: "Grace Hill"
replaces: none
replaced-by: none
tasks: ["breadbox-41"]
pulls: ["https://example.com/breadbox/pull/58"]
---

# Fewer forgotten orders

Diagram: none, the parts are drawn in [the proposal](../rfc/0001-a-reminder-job-beside-the-shop.md)

## Problem

Customers order in the evening and forget by the morning. In February, 74 of 1,310 orders were never picked up (5.6 %). The bakery had baked them, and gave them away.

Oliver, who works the counter: "Most of them call at noon and say they are sorry. Nobody does it on purpose."

## Must

- **M1** A customer who ordered gets one reminder on the morning of the pickup, before the shop opens at 7:00.
  Check: `test_reminder_before_opening` passes, and the log of one real morning shows the last one sent before 7:00.
- **M2** Nobody gets the same reminder twice, also when the job runs again after a crash.
  Check: `test_second_run_sends_nothing` passes.
- **M3** A customer can turn reminders off, with one click and without signing in.
  Check: `test_unsubscribe_link` passes.
- **M4** An order that was cancelled gets no reminder.
  Check: `test_cancelled_order` passes.

## Nice to have

- The reminder names the shelf where the bag stands.

## Not part of this

- Paying in advance. It would help more, but half of the customers pay in cash today.
- Reminders for the weekly subscription. Those customers forget less than 1 % of the time.

## How we see that it helped

Forgotten orders: 5.6 % in February, below 3 % in May. Grace looks on 1 June.

## Risks

- **People find it annoying.** One message for each order, never more, and M3 from the first day.

## Not proven

- That customers forget, and do not change their mind. We asked 9 of the 74.
