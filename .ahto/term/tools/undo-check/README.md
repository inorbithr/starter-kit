# undo-check

`git reset --hard` is how an agent tidies up. It is also how this morning's work disappears.

It reads each shell command as a shell would, and asks a person before one that nobody can take back:

- work that is not committed: `git reset --hard`, `git clean -fd`, `git checkout .`, `git stash drop`
- files outside the project, your home folder, `.git`, and `rm -rf "$DIR"/*`, which is the whole disk when the variable is empty
- a database or its rows: `DROP TABLE`, `DELETE` without `WHERE`, `prisma migrate reset`
- what runs for others: `terraform destroy`, `kubectl delete namespace`, `docker compose down -v`, `npm unpublish`

It is quiet for what a build makes again (`node_modules`, `dist`, `target`), for temporary folders, for test databases, and for a command that only stands in a text, a comment or a commit message.

It does not see:

- what a script, a `make` target or your own program does
- whether there is anything to lose: `git reset --hard` asks in a clean folder too. After a `git stash` or a commit in the same line it does not
- what a variable holds

The two rules in `workflows.toml` ask it only about commands with certain words in them, like `rm ` or `reset`. A new word in the tool needs one there too; a test says so.

Source and tests: [wasm/undo-check](https://github.com/inorbithr/starter-kit/tree/main/wasm/undo-check).
