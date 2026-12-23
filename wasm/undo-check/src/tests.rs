//! Good commands must pass without a word, bad ones must be caught.

use super::*;

#[test]
fn good_commands_pass() {
    let cases = [
        "git status",
        "git reset HEAD~1",
        "git reset --soft HEAD~1",
        "git reset app.py",
        "git checkout main",
        "git checkout -b fix",
        "git checkout -- app.py",
        "git restore app.py",
        "git restore --staged .",
        "git clean -nd",
        "git stash",
        "git stash && git reset --hard origin/main",
        "git stash pop",
        "git branch -D old",
        "git add -A && git commit -m wip && git reset --hard origin/main",
        "git worktree remove ../fix",
        "git commit -m 'reset --hard is off; rm -rf / too'",
        "rm app.pyc",
        "rm -rf node_modules",
        "rm -rf dist build && npm run build",
        "rm -rf ./target/debug",
        "rm -rf \"$TMPDIR/shop\"",
        "rm -rf /tmp/shop-test",
        "cd /tmp/shop && rm -rf *",
        "rm -rf ../other/node_modules",
        "rm -rf src/old",
        "rm -rf \"$OUT\"",
        "echo 'rm -rf /'",
        "grep -rn 'git reset --hard' docs",
        "cat <<'END' > notes.md\nrm -rf /\ngit reset --hard\nEND",
        "find . -name '*.pyc' -delete",
        "find src -type f",
        "find . -type f -mtime +7 -delete",
        "find /tmp -name 'shop*' -delete",
        "find /tmp/shop -delete",
        "npm test # rm -rf ~",
        "docker compose down",
        "docker volume ls",
        "docker system prune",
        "kubectl delete pod web-1",
        "kubectl get ns",
        "terraform plan",
        "terraform plan -destroy",
        "aws s3 ls",
        "aws s3 rm s3://shop/old.csv",
        "psql -c 'select * from bread'",
        "psql -c \"delete from orders where id = 3\"",
        "psql shop_test -c 'drop table bread'",
        "grep -n 'DROP TABLE' migrations/1.sql",
        "dropdb shop_test",
        "RAILS_ENV=test rails db:reset",
        "npx prisma migrate dev",
        "python manage.py migrate",
        "gh repo view",
        "npm publish --dry-run",
        "ssh web 'ls /srv'",
        "make clean",
        "for f in a b; do rm -rf \"build/$f\"; done",
        "x=$(git rev-parse HEAD); echo $x",
        "dd if=/dev/zero of=disk.img count=1",
        "node -e \"db.drop()\"",
        "git -C /tmp/shop reset --hard",
    ];
    let wrong: Vec<_> = cases.iter().filter_map(|c| check(c).map(|why| (*c, why))).collect();
    assert!(wrong.is_empty(), "{wrong:#?}");
    println!("undo-check: {} good commands passed", cases.len());
}

#[test]
fn bad_commands_are_caught() {
    let cases = [
        ("git reset --hard", "not committed"),
        ("git reset --hard origin/main", "not committed"),
        ("cd web && git reset --hard HEAD~3", "not committed"),
        ("git -C ../shop reset --hard", "not committed"),
        ("git clean -fd", "does not know"),
        ("git clean -xdf", "does not know"),
        ("git checkout -- .", "not committed"),
        ("git checkout .", "not committed"),
        ("git restore .", "not committed"),
        ("git stash drop", "git stash"),
        ("git stash clear", "git stash"),
        ("git worktree remove --force ../fix", "worktree"),
        ("git reflog expire --expire=now --all && git gc --prune=now", "lost commits"),
        ("git filter-branch --force HEAD", "whole history"),
        ("rm -rf /", "everything in /"),
        ("rm -rf ~", "everything in ~"),
        ("rm -fr .", "everything in ."),
        ("rm -r -f *", "everything in *"),
        ("rm -rf .git", ".git"),
        ("rm -rf ../shop", "outside"),
        ("rm -rf ~/projects/shop", "outside"),
        ("sudo rm -rf /var/lib/postgresql", "outside"),
        ("rm -rf \"$DIR\"/*", "variable is empty"),
        ("rm -rf $DIR/", "variable is empty"),
        ("rm -rf \"$(pwd)\"/*", "names none"),
        ("find /tmp -delete", "outside the project"),
        ("bash -c 'cd web; rm -rf ~/shop'", "outside"),
        ("echo $(rm -rf ~/shop)", "outside"),
        ("bash <<'END'\ngit reset --hard\nEND", "not committed"),
        ("find . -delete", "everything that it finds"),
        ("find ~ -name '*.log' -exec rm {} +", "outside"),
        ("dd if=a.img of=/dev/disk4", "over the disk"),
        ("terraform destroy -auto-approve", "servers"),
        ("kubectl delete namespace shop", "cluster"),
        ("helm uninstall shop", "cluster"),
        ("aws s3 rm s3://shop --recursive", "cloud"),
        ("aws rds delete-db-instance --db-instance-identifier shop", "cloud account"),
        ("gh repo delete shop --yes", "repository"),
        ("npm unpublish shop@1.0.0", "package"),
        ("docker compose down -v", "volumes"),
        ("docker volume rm shop_data", "volume"),
        ("docker system prune -a --volumes", "volume"),
        ("psql -c 'DROP TABLE orders'", "all its rows"),
        ("psql \"$URL\" -c \"TRUNCATE orders\"", "all its rows"),
        ("psql -c 'delete from orders'", "no WHERE"),
        ("psql <<'END'\ndrop database shop;\nEND", "all its rows"),
        ("docker exec -it db psql -U shop -c 'drop schema public cascade'", "all its rows"),
        ("sqlite3 shop.db 'delete from orders;'", "no WHERE"),
        ("dropdb shop", "empties the database"),
        ("redis-cli FLUSHALL", "empties the database"),
        ("npx prisma migrate reset --force", "empties the database"),
        ("bundle exec rails db:reset", "empties the database"),
        ("python manage.py flush --no-input", "empties the database"),
        ("ssh web 'rm -rf /srv/shop'", "outside"),
        ("git ls-files -o | xargs rm -rf ~/x", "outside"),
        ("if true; then git reset --hard; fi", "not committed"),
        ("/bin/rm -rf ~/shop", "outside"),
        ("heroku pg:reset -a shop", "with its data"),
        ("shred -u notes.txt", "empties files"),
        ("truncate -s 0 orders.log", "empties files"),
        ("sudo mkfs.ext4 /dev/sdb1", "erases a disk"),
        ("diskutil eraseDisk JHFS+ Shop disk4", "erases a disk"),
        ("cargo yank shop@1.0.0", "package"),
        ("aws ec2 terminate-instances --instance-ids i-1", "cloud account"),
        ("php artisan migrate:fresh", "empties the database"),
        ("php artisan db:wipe", "empties the database"),
        ("npx prisma db push --accept-data-loss", "empties the database"),
        ("rails db:schema:load", "empties the database"),
        ("fly apps destroy shop", "with its data"),
        ("gcloud sql instances delete shop", "cloud account"),
    ];
    // The rules only ask the tool about commands with certain words in them.
    let rules = include_str!("../../../.ahto/term/workflows.toml").split("Ask before work or files").nth(1).expect("the rule is there");
    let words: Vec<&str> = rules.split("command ~ \"").skip(1).filter_map(|r| r.split('"').next()).collect();
    assert!(words.len() > 20);
    for (command, want) in cases {
        assert!(words.iter().any(|w| command.to_lowercase().contains(w)), "no rule asks the tool about: {command}");
        let why = check(command);
        assert!(why.as_deref().is_some_and(|w| w.contains(want)), "{command}: {why:?}");
    }
    println!("undo-check: {} bad commands caught", cases.len());
}

#[test]
fn what_it_does_not_see() {
    // A script, a program of your own, and what a variable holds.
    for command in ["sh cleanup.sh", "make reset", "python -c \"import shutil; shutil.rmtree('/')\"", "$RM -rf /", "rm -rf \"$DIR\""] {
        assert_eq!(check(command), None, "{command}");
    }
}

#[test]
fn odd_input_does_not_break_it() {
    for command in [
        "",
        "'",
        "\"",
        "$(",
        "`",
        "((((",
        "<<",
        "<<END",
        "a <<END\n",
        "\\",
        "rm",
        "git",
        "git -C",
        "ssh",
        "bash -c",
        "$(((1+2)))",
        ">",
        "2>&1",
        "&&",
        "rm -rf",
        "eval",
        "\u{1f35e} | \u{e9}",
    ] {
        assert_eq!(check(command), None, "{command}");
    }
    assert_eq!(answer(&json!({}))["ok"], true);
}
