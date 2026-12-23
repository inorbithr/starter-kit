---
title: "Reminders go out by e-mail"
number: 0001
status: accepted
date: 2026-03-10
owner: "Grace Hill"
replaces: none
replaced-by: none
tasks: ["breadbox-41"]
pulls: ["https://example.com/breadbox/pull/58"]
---

# Reminders go out by e-mail

Diagram: none, it changes one arrow in [the proposal](../rfc/0001-a-reminder-job-beside-the-shop.md)

## Question

The morning reminder needs a way to reach the customer. Everybody who orders leaves an e-mail address, and about two in three also a phone number. The job is ready and waits for this decision.

## Options

1. **E-mail.** We have every address, it costs nothing extra, and it can hold the link to turn it off. But not everybody reads e-mail before breakfast.
2. **Text message.** It is read within minutes. But a third of the customers have left no number, and 1,300 messages a month cost about 90 euros, before we know that a reminder helps at all.
3. **Both.** It reaches the most people. But two messages about one loaf is what the PRD promises not to do.

## Decision

We send e-mail only, because it reaches every customer and we can try it without a new bill.

## What follows

- **Easier:** no second service, no phone numbers in a new place.
- **Harder:** we do not know who has read it. We only see whether the order was picked up.
- **We decide again** if forgotten orders are still above 4 % on 1 June.

## Not proven

- That an e-mail at 5:45 is read before the shop opens. Nobody has asked the customers.
