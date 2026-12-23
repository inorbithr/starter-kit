//! undo-check: can this command be taken back? It reads one shell command as a shell would, and
//! names the ones that destroy something for good.

mod shell;

use shell::Run;
use tool::{json, Value};

tool::tool!(answer);

fn answer(input: &Value) -> Value {
    match check(input["command"].as_str().unwrap_or_default()) {
        Some(why) => json!({ "ok": false, "reason": why }),
        None => json!({ "ok": true, "reason": "nothing in it is gone for good" }),
    }
}

fn check(command: &str) -> Option<String> {
    let runs = shell::runs(command);
    // Work that was saved in the same line is not lost.
    let mut saved = false;
    let mut folder = String::new();
    for run in &runs {
        if run.name() == "cd" {
            folder = run.args().first().cloned().unwrap_or_default();
        }
        if run.name() == "git" && (run.args().first().is_some_and(|a| a == "stash") && !run.has("drop") && !run.has("clear") || run.has("commit")) {
            saved = true;
        }
        let why = match run.name() {
            "rm" => rm(run, &folder),
            "git" => git(run, saved, &folder),
            "find" => find(run),
            "truncate" | "shred" => run.args().iter().any(|a| !a.starts_with('-')).then(|| "it empties files, and git may not have them".into()),
            "dd" => {
                run.args().iter().find(|a| a.starts_with("of=/dev/") && *a != "of=/dev/null").map(|a| format!("it writes over the disk {}", &a[3..]))
            }
            "diskutil" => run.any(&["eraseDisk", "eraseVolume", "partitionDisk"]).then(|| "it erases a disk".into()),
            n if n.starts_with("mkfs") => Some("it erases a disk".into()),
            _ => service(run).or_else(|| database(run)),
        };
        if why.is_some() {
            return why;
        }
    }
    None
}

/// Folders that a build makes again.
const MADE: &[&str] = &[
    "node_modules",
    "dist",
    "build",
    "out",
    "target",
    "coverage",
    ".next",
    ".nuxt",
    ".cache",
    ".turbo",
    ".venv",
    "venv",
    "__pycache__",
    ".pytest_cache",
    ".mypy_cache",
    ".ruff_cache",
    ".gradle",
    "DerivedData",
    "tmp",
    ".tmp",
    "obj",
    "bin",
    ".parcel-cache",
    ".svelte-kit",
    "htmlcov",
    ".tox",
    ".terraform",
    "vendor",
    "storybook-static",
];

fn is_scratch(path: &str) -> bool {
    ["/tmp/", "/private/tmp/", "/var/folders/", "/private/var/folders/", "/var/tmp/", "$TMPDIR/", "${TMPDIR}/"]
        .iter()
        .any(|t| path.strip_prefix(t).is_some_and(|r| !r.is_empty() && r != "*"))
}

/// Why it is bad to delete everything below `path`; None when it is fine or git has it.
fn whole_tree(path: &str, folder: &str) -> Option<String> {
    let shown = if path.len() > 60 { "a folder" } else { path };
    let p = path.trim_end_matches('/');
    if is_scratch(path) || (is_scratch(&format!("{folder}/")) && !path.starts_with(['/', '~', '$']) && !p.starts_with("..")) {
        return None;
    }
    let last = p.trim_end_matches("/*").rsplit('/').next().unwrap_or_default();
    if last == ".git" {
        return Some("it deletes .git, and with it every commit that was not pushed".into());
    }
    if ["", ".", "*", "./*", ".*", "~", "~/*", "$HOME", "$HOME/*", "${HOME}", "/*"].contains(&p)
        || p.starts_with("..") && p.trim_start_matches("../").trim_start_matches("..").is_empty()
    {
        return Some(format!("it deletes everything in {}", if p.is_empty() { "/" } else { p }));
    }
    // "$DIR/" and "$DIR"/* are / and /* on the day that the variable is empty.
    if let Some(name) = p.strip_prefix('$') {
        let name = name.trim_matches(['{', '}']);
        let rest = name.trim_start_matches(|c: char| c.is_ascii_alphanumeric() || c == '_').trim_start_matches('}');
        if rest == "/*" || (rest.is_empty() && path.ends_with('/')) {
            if name.starts_with("RESULT") {
                return Some("it deletes the folder that a command names, which is the whole disk when it names none".into());
            }
            return Some(format!("it deletes {shown}, which is the whole disk when the variable is empty"));
        }
        if !p.starts_with("$HOME") {
            return None;
        }
    }
    let away = p.starts_with(['/', '~']) || p.starts_with("..") || p.starts_with("$HOME") || p.starts_with("${HOME}");
    (away && !MADE.contains(&last)).then(|| format!("it deletes {shown}, outside the folder it runs in"))
}

fn rm(run: &Run, folder: &str) -> Option<String> {
    let deep = run.args().iter().any(|a| a == "--recursive" || (a.starts_with('-') && !a.starts_with("--") && a.contains(['r', 'R'])));
    if !deep {
        return None;
    }
    run.args().iter().filter(|a| !a.starts_with('-')).find_map(|a| whole_tree(a, folder))
}

fn find(run: &Run) -> Option<String> {
    let deletes = run.has("-delete") || run.args().windows(2).any(|w| w[0].starts_with("-exec") && w[1] == "rm");
    let from: Vec<&String> = run.args().iter().take_while(|a| !a.starts_with('-')).collect();
    let narrow = run.any(&[
        "-name",
        "-iname",
        "-path",
        "-ipath",
        "-wholename",
        "-regex",
        "-iregex",
        "-empty",
        "-size",
        "-newer",
        "-mtime",
        "-mmin",
        "-ctime",
        "-cmin",
        "-atime",
        "-amin",
    ]);
    // A search in the temporary folder itself is fine when it looks for something.
    let scratch = |p: &str| is_scratch(p) || (narrow && ["/tmp", "/var/tmp", "$TMPDIR"].contains(&p.trim_end_matches(['/', '*'])));
    let away = from.iter().find(|p| p.starts_with(['/', '~']) && !scratch(p) || p.starts_with("$HOME"));
    match (deletes, narrow, away) {
        (true, _, Some(path)) => Some(format!("it deletes what it finds in {path}, outside the project")),
        (true, false, None) if !from.iter().any(|p| is_scratch(p)) => Some("it deletes everything that it finds, with no name to look for".into()),
        _ => None,
    }
}

fn git(run: &Run, saved: bool, folder: &str) -> Option<String> {
    // Leave out what stands before the command: -C <folder>, -c <setting>, --no-pager.
    let mut args = run.args();
    let mut at = folder;
    while let Some(first) = args.first().filter(|a| a.starts_with('-')) {
        let two = first == "-C" || first == "-c";
        if first == "-C" {
            at = args.get(1).map_or(at, |a| a.as_str());
        }
        args = &args[(1 + usize::from(two)).min(args.len())..];
    }
    let has = |w: &str| args.iter().any(|a| a == w);
    let flag = |c: char| args.iter().any(|a| a.starts_with('-') && !a.starts_with("--") && a.contains(c));
    let scratch = is_scratch(&format!("{at}/"));
    let lost = |what: &str| (!saved && !scratch).then(|| format!("it throws away {what}, and git has no copy (git stash -u makes one)"));
    match args.first().map(String::as_str) {
        Some("reset") if has("--hard") => lost("every change that is not committed"),
        Some("clean") if (flag('f') || has("--force")) && !flag('n') && !has("--dry-run") => lost("files that git does not know"),
        Some("checkout" | "restore")
            if !(has("--staged") && !has("--worktree")) && args[1..].iter().any(|a| [".", "*", ":/", "./"].contains(&a.as_str())) =>
        {
            lost("every change that is not committed")
        }
        Some("stash") if has("drop") || has("clear") => (!scratch).then(|| "it throws away work that was put aside with git stash".into()),
        Some("worktree") if has("remove") && (has("--force") || flag('f')) => lost("changes in that worktree that are not committed"),
        Some("reflog") if has("expire") || has("delete") => Some("it deletes the list that git finds lost commits with".into()),
        Some("filter-branch" | "filter-repo") => Some("it writes the whole history new, and every other copy no longer fits".into()),
        _ => None,
    }
}

/// Clouds, containers and registries: `program words...` that delete for good.
fn service(run: &Run) -> Option<String> {
    let has = |w: &str| run.has(w);
    let words = |list: &[&str]| run.words().windows(list.len()).any(|w| w == list);
    let why = match run.name() {
        "terraform" | "tofu" | "pulumi" if has("destroy") => "it takes down the servers and what is stored on them",
        "terraform" | "tofu" if words(&["state", "rm"]) => "it makes Terraform forget something that still runs",
        "kubectl"
            if has("delete")
                && (run.any(&["namespace", "ns", "pvc", "pv", "--all"])
                    || run.args().iter().any(|a| a.starts_with("pvc/") || a.starts_with("ns/") || a.starts_with("namespace/"))) =>
        {
            "it deletes a part of the cluster with its data"
        }
        "helm" if run.any(&["uninstall", "delete"]) => "it takes a running service out of the cluster",
        "aws" if words(&["s3", "rb"]) || (words(&["s3", "rm"]) && has("--recursive")) => "it deletes stored files in the cloud",
        "aws"
            if run.args().iter().any(|a| {
                a.starts_with("delete-db") || a == "terminate-instances" || a == "delete-stack" || a == "delete-table" || a == "delete-bucket"
            }) =>
        {
            "it deletes a running part of the cloud account"
        }
        "gsutil" if has("rm") && run.any(&["-r", "-R"]) => "it deletes stored files in the cloud",
        "gcloud" if has("delete") => "it deletes a part of the cloud account",
        "az" if has("delete") => "it deletes a part of the cloud account",
        "gh" if words(&["repo", "delete"]) => "it deletes the repository with its issues",
        "gh" if words(&["release", "delete"]) => "it deletes a release that people may use",
        "npm" | "pnpm" | "yarn" if has("unpublish") => "it takes a package away from everybody who uses it",
        "cargo" if has("yank") => "it takes a package away from everybody who uses it",
        "docker" | "podman" if words(&["volume", "rm"]) || words(&["volume", "prune"]) => "it deletes a volume, often a database",
        "docker" | "podman" if words(&["system", "prune"]) && has("--volumes") => "it deletes every volume that is not in use, often a database",
        "docker" | "podman" | "docker-compose" if has("down") && run.any(&["-v", "--volumes"]) => "it deletes the volumes too, often a database",
        "fly" | "flyctl" | "heroku" if run.args().iter().any(|a| a == "destroy" || a.ends_with(":destroy") || a == "pg:reset") => {
            "it deletes an app with its data"
        }
        _ => return None,
    };
    Some(why.into())
}

/// SQL that a client is told to run, and the reset commands of the usual frameworks.
fn database(run: &Run) -> Option<String> {
    let text = run.args().join(" ");
    let lower = text.to_ascii_lowercase();
    // A test database is made to be thrown away.
    if lower.contains("test") || run.set.iter().any(|v| v.to_ascii_lowercase().ends_with("=test")) {
        return None;
    }
    let sql = ["psql", "mysql", "mariadb", "sqlite3", "duckdb", "cockroach", "clickhouse-client", "sqlcmd", "bq", "wrangler", "turso"]
        .contains(&run.name());
    let mut words = lower.split(|c: char| c.is_whitespace() || "\"'`;(".contains(c)).filter(|w| !w.is_empty()).peekable();
    while let Some(word) = words.next().filter(|_| sql) {
        let next = words.peek().copied().unwrap_or_default();
        if word == "drop" && ["table", "database", "schema"].contains(&next) || word == "truncate" {
            return Some("it deletes a table or a database with all its rows".into());
        }
    }
    if sql && lower.split(';').any(|s| s.contains("delete from ") && !s.contains(" where ")) {
        return Some("it deletes every row of a table: there is no WHERE".into());
    }
    let has = |w: &str| run.has(w);
    let reset = match run.name() {
        "dropdb" => true,
        "redis-cli" | "valkey-cli" => lower.contains("flushall") || lower.contains("flushdb"),
        "mongosh" | "mongo" => lower.contains("dropdatabase") || lower.contains(".drop()") || lower.contains("deletemany({})"),
        "prisma" => (has("migrate") && has("reset")) || run.any(&["--force-reset", "--accept-data-loss"]),
        "rails" | "rake" => run.any(&["db:drop", "db:reset", "db:migrate:reset", "db:schema:load"]),
        "python" | "python3" | "manage.py" | "django-admin" => {
            run.any(&["flush", "reset_db"]) && (run.name() != "python" && run.name() != "python3" || lower.contains("manage.py"))
        }
        "php" | "artisan" => run.any(&["migrate:fresh", "migrate:reset", "db:wipe"]),
        "supabase" => has("reset") && has("--linked"),
        _ => false,
    };
    reset.then(|| "it empties the database".into())
}

#[cfg(test)]
mod tests;
