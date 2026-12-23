# Specs

A test tries the order of steps that you thought of. A TLA+ spec is a small model of the steps, and a checker (TLC) tries every order there is. It finds the one that you did not think of, and shows it.

## When it is worth it

| Worth an hour | Write a test instead |
|---|---|
| Two workers take jobs from one list | A form, a page, a report |
| A lock or a lease that can run out | One thing after another |
| A retry, or a message that may arrive twice | A calculation |
| Two people edit the same thing | Something that you can simply run again |
| A crash between two steps that belong together | |

Most projects need none. If you can not say in one sentence what must never happen, it is too early for a spec.

## See one work

It needs Java 11 or newer. The first run fetches TLC (2 MB), checks its sum and keeps it in your cache folder, not in the project.

```sh
scripts/spec-check.sh examples/breadbox
```

```
Reminder                 ok      holds (37 states, 1 s)
Reminder.forgotten       ok      NobodyForgotten is broken, as expected (23 states, 1 s)
Reminder.sendfirst       ok      NeverTwice is broken, as expected (14 states, 1 s)
specs: 3 of 3 runs passed
```

[Reminder.tla](../examples/breadbox/atlas/specs/Reminder.tla) is a job that sends one e-mail for each order and writes down that it did. It can crash between the two. Which one comes first?

- `Reminder` writes first. Nobody gets two e-mails, in all 37 states that can happen.
- `Reminder.sendfirst` is the first idea, send and then write. TLC breaks it.
- `Reminder.forgotten` is the price of writing first: after a crash one person gets no e-mail. It is known and accepted, so it is written down as a run that has to fail.

## Read what TLC says

```sh
scripts/spec-check.sh -v examples/breadbox Reminder.sendfirst
```

```
Error: Invariant NeverTwice is violated.
Error: The behavior up to this point is:
State 1: <Initial predicate>
/\ crashes = 0
/\ mails = ("1204" :> 0 @@ "1205" :> 0)
/\ table = {}
/\ hand = "nothing"

State 2: <Begin line 37, col 5 to line 41, col 24 of module Reminder>
/\ crashes = 0
/\ mails = ("1204" :> 1 @@ "1205" :> 0)
/\ table = {}
/\ hand = "1204"

State 3: <Crash line 52, col 5 to line 55, col 33 of module Reminder>
/\ crashes = 1
/\ mails = ("1204" :> 1 @@ "1205" :> 0)
/\ table = {}
/\ hand = "nothing"

State 4: <Begin line 37, col 5 to line 41, col 24 of module Reminder>
/\ crashes = 1
/\ mails = ("1204" :> 2 @@ "1205" :> 0)
/\ table = {}
/\ hand = "1204"
```

The first line names what broke. Then comes the shortest way there. Each state names the step that led to it, and lists every variable after it: `"1204" :> 1` means that order 1204 got one e-mail. Compare each state with the one before. Here: the e-mail goes out, the job crashes, nothing is in the table, so it goes out again.

[The proposal](../examples/breadbox/atlas/rfc/0001-a-reminder-job-beside-the-shop.md#why-the-row-comes-first) tells this in plain words, and [an ordinary test](../examples/breadbox/test_reminders.py) repeats the same steps against the real code.

## Write your own

```sh
cp atlas/templates/Spec.tla atlas/specs/Checkout.tla
cp atlas/templates/Spec.cfg atlas/specs/Checkout.cfg
sed -i.bak 's/MODULE Spec/MODULE Checkout/' atlas/specs/Checkout.tla && rm atlas/specs/Checkout.tla.bak
scripts/spec-check.sh Checkout
```

The template already runs, so you start from something that works. The skill [write-a-spec](../.ahto/term/skills/write-a-spec/SKILL.md) tells an agent the rest, step by step. Three habits matter most:

1. **Keep it small.** Two workers and two orders find almost every bug, in seconds.
2. **Prove that it can fail.** Keep the bug as `<Name>.<case>.cfg` with the first line `\* expect: violated <Property>`. That run passes only when exactly this property breaks.
3. **Change it with the code.** A spec that describes last year's protocol is worse than none.

A spec shows that the idea is right, not that the code follows it. That is what the test is for.

The script and the way of naming runs come from [ahto](https://github.com/inorbithr/ahto), which has bigger specs to read. To learn the language, start at [Leslie Lamport's page](https://lamport.azurewebsites.net/tla/tla.html).
