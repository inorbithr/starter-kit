# Security policy

The files of this kit run in your project: on your machine, in your CI, and in front of your coding agents. So we take a hole in them seriously.

## Scope

The scripts, the workflows, the compiled tools in `.ahto/term/tools` with their source in `wasm/`, and the rules in `.ahto/`. A rule that reads a command does not see what a script does inside. That limit is known and is not a report.

## Reporting a vulnerability

Do not open a public issue or pull request for it.

Report it privately through GitHub: on the **Security** tab of this repository, choose **Report a vulnerability** ([direct link](https://github.com/inorbithr/starter-kit/security/advisories/new)). Only the maintainers see it.

Please say what an attacker can do, what they need first, and the smallest way to reproduce it.

We answer as soon as we can, keep you informed, and credit you unless you ask us not to. We will not take legal action against research done in good faith on repositories that you own.

## Supported versions

Only the newest `main` gets fixes. A project that copied the kit takes a fix by copying the file again.
