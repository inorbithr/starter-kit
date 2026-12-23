---
name: write-a-spec
description: Model a protocol in TLA+ and let TLC look for an order of steps that breaks it. Use when several things happen at once and the order matters, such as a lock, a lease, a retry, two people who edit the same thing or a payment that may arrive twice, and when such a protocol changes.
---

1. Ask first whether it is worth it. One thing after another, a form, a page: write a test instead. Two things at once, or a crash between two steps that belong together: go on.
2. Find the sentence that must never be false, such as "nobody is charged twice". Write it into the record (`atlas/rfc/`), with the name that it will have in the spec.
3. Copy `atlas/templates/Spec.tla` and `Spec.cfg` to `atlas/specs/<Name>.tla` and `<Name>.cfg`. Write one action for each function of the code, and one for each thing that goes wrong: a crash, a lost message, a second click.
4. Keep it small: two workers, two orders, two crashes. If a run takes more than a minute, take something out.
5. Run `scripts/spec-check.sh <Name>`. When a property breaks, TLC prints the shortest way there, one state for each step. Compare each state with the one before it and say the way in plain words.
6. Prove that the spec can fail. Put the bug back as a second run, `<Name>.<case>.cfg`, whose first line is `\* expect: violated <Property>`. A spec that never failed proves little.
7. Turn the way there into an ordinary test of the code, with the same steps.
8. Write into the record what broke, in how many steps, and what you changed. A later change to the protocol changes the spec in the same pull request.
