# Breadbox, an example

Four records about one small change in a made-up product. Breadbox is a web shop where customers order bread in the evening and pick it up the next morning. The people, numbers and links are made up too.

Read them in this order:

1. [What is wanted](atlas/prd/0001-fewer-forgotten-orders.md): fewer orders that nobody picks up.
2. [How it could be built](atlas/rfc/0001-a-reminder-job-beside-the-shop.md): a job that sends reminders.
3. [What was measured](atlas/studies/0001-how-long-do-500-reminders-take.md): whether that job is fast enough.
4. [What was decided](atlas/adr/0001-reminders-go-out-by-e-mail.md): e-mail, not text messages.

Two things stand beside the records. [Reminder.tla](atlas/specs/Reminder.tla) is a small model in which a checker found that the first idea sends some reminders twice. [reminders.py](reminders.py) is the part of the job that came out of it, with [the test](test_reminders.py) that repeats what the checker found.

```sh
scripts/check-atlas.sh examples/breadbox
scripts/spec-check.sh examples/breadbox
python3 -m unittest discover examples/breadbox
```
