# Docs

How the kit works now. A page here changes in the same pull request as the thing it describes. Why it is so, and what was thought at the time, is written in [`atlas/`](../atlas/README.md).

In the order in which you will want them:

1. [Getting started](getting-started.md): from nothing to an agent that works by your rules.
2. [How it fits together](how-it-fits.md): what each part is for, who reads it and when.
3. [Tools](tools.md): the small programs that look at a push or a command, and how to write your own.
4. [Tasks](tasks.md): how to write work down so that a person and an agent both understand it.
5. [Specs](specs.md): when a TLA+ model is worth an hour, and how to read what it finds.
6. [CI](ci.md): the same checks on GitHub.
7. [Troubleshooting](troubleshooting.md): messages that came up, and what helped.

`scripts/check-docs.sh` checks that every link leads somewhere and that every page can be reached from here.
