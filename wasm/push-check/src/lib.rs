//! push-check: what must not leave with a push. A key, a private file, a folder that is never
//! committed, an open merge conflict, a line that was only there for debugging.

mod keys;
mod rules;

use rules::Rules;
use tool::diff::{files, File, HIDDEN};
use tool::{first_and_more, json, Value};

tool::tool!(answer);

const RULES: &str = ".ahto/push-check.toml";
/// More problems than this are counted, not listed: the answer has to stay small.
const LISTED: usize = 20;

fn answer(input: &Value) -> Value {
    let rules = match own_rules() {
        Ok(rules) => rules,
        Err(why) => return json!({ "ok": false, "reason": format!("{RULES} can not be used: {why}"), "problems": [], "files": 0 }),
    };
    let files = files(input["diff"].as_str().unwrap_or_default());
    let problems = check(&files, &rules, &|path| tool::read(path).ok().flatten());
    let mut notes = Vec::new();
    if files.iter().any(|f| f.path == RULES) {
        notes.push(format!("this push also changes {RULES}, the rules of this check"));
    }
    let mut reason = first_and_more(&problems);
    if problems.is_empty() {
        reason = notes.first().cloned().unwrap_or_else(|| "nothing in it looks private or unfinished".into());
    }
    json!({
        "ok": problems.is_empty(),
        "reason": reason,
        "problems": problems.iter().take(LISTED).collect::<Vec<_>>(),
        "notes": notes,
        "files": files.len(),
    })
}

fn own_rules() -> Result<Rules, String> {
    Ok(tool::read(RULES)?.map(|text| rules::parse(&text)).transpose()?.unwrap_or_default())
}

/// The lines that a push adds to a file, with what Ahto Term has hidden in them.
///
/// It hides keys before a tool sees the diff, and does not say what it hid: `token = ghp_...` and
/// `port = 8080` can look the same. So the lines with dots in them are read again from the file in
/// the folder. A line that differs from the pushed one stays as it was.
fn added<'a>(file: &'a File, text: &'a str) -> Vec<(usize, &'a str)> {
    if !file.hides {
        return file.added().map(|l| (l.number, l.text)).collect();
    }
    let lines: Vec<&str> = text.lines().collect();
    let same = |shown: &str, real: &str| {
        let mut rest = real;
        shown.split(HIDDEN).all(|part| match rest.find(part.trim()) {
            Some(at) => {
                rest = &rest[at + part.trim().len()..];
                true
            }
            None => false,
        })
    };
    let real = |l: &tool::diff::Line<'a>| {
        // A private key that was hidden above this line has moved the numbers.
        let near = lines.get(l.number.saturating_sub(1)).copied().filter(|r| same(l.text, r));
        near.or_else(|| lines.iter().copied().find(|r| same(l.text, r))).unwrap_or(l.text)
    };
    file.added().map(|l| (l.number, if l.text.contains(HIDDEN) { real(l) } else { l.text })).collect()
}

fn check(files: &[File], rules: &Rules, read: &dyn Fn(&str) -> Option<String>) -> Vec<String> {
    let mut problems = Vec::new();
    for file in files.iter().filter(|f| !f.deleted) {
        let path = &file.path;
        if rules.allow.iter().any(|g| tool::glob(g, path)) {
            continue;
        }
        if rules.never.iter().any(|g| tool::glob(g, path)) {
            problems.push(format!("{path} never leaves this project, says {RULES}"));
            continue;
        }
        // Ahto Term hides the names on its never-send list. `allow = ["never-send"]` lets them go.
        if path.contains(HIDDEN) {
            if file.new && !rules.allow.iter().any(|g| g == "never-send") {
                problems.push("a new file is on the never-send list, so its name is hidden here".into());
            }
            continue;
        }
        if let Some(why) = file.new.then(|| private(path, file.name())).flatten() {
            problems.push(format!("{path} {why}"));
            continue;
        }
        if let Some(at) = file.hidden_key {
            problems.push(format!("{path}:{at} holds a private key"));
        }
        let firebase = keys::is_firebase(file);
        let text = file.hides.then(|| read(path)).flatten().unwrap_or_default();
        let (lines, kind) = (added(file, &text), file.kind());
        for (at, (number, line)) in lines.iter().enumerate() {
            let next = lines.get(at + 1).map_or("", |l| l.1);
            let key = keys::find(line, next, firebase).map(|what| format!("holds {what}"));
            let problem = key.or_else(|| leftover(&kind, line).map(|what| format!("still has {what} from debugging")));
            problems.extend(problem.map(|p| format!("{path}:{number} {p}")));
        }
        // One half alone is a line of text about git; both together are an open conflict.
        let marker = |m: &str| lines.iter().find(|l| l.1.starts_with(m)).map(|l| l.0);
        if let (Some(at), Some(_)) = (marker("<<<<<<< "), marker(">>>>>>> ")) {
            problems.push(format!("{path}:{at} has an open merge conflict"));
        }
    }
    if let Some(log) = &rules.changelog {
        let missing = !files.is_empty() && !files.iter().any(|f| f.path == *log && f.added().next().is_some());
        if missing {
            problems.push(format!("{log} has no line about this change"));
        }
    }
    problems
}

/// A file that is private, or that nobody commits on purpose, by its name. Asked for new files
/// only: what is in the repository already is somebody's decision.
fn private(path: &str, name: &str) -> Option<&'static str> {
    const FOLDERS: &[&str] = &["node_modules", "__pycache__", ".venv", "venv", ".terraform"];
    let lower = name.to_ascii_lowercase();
    let ends = |list: &[&str]| list.iter().any(|e| lower.ends_with(e));
    // Tools that work on packages keep small ones for their tests.
    let sample = path.split('/').any(|p| ["fixtures", "__fixtures__", "testdata"].contains(&p));
    if !sample && path.split('/').rev().skip(1).any(|p| FOLDERS.contains(&p)) {
        return Some("is in a folder that a tool makes; add the folder to .gitignore");
    }
    if [".DS_Store", "Thumbs.db"].contains(&name) || lower.ends_with(".pyc") {
        return Some("is made by a tool; add it to .gitignore");
    }
    let env = name == ".env" || (name.starts_with(".env.") && ends(&[".local", ".production", ".prod"]));
    let keys = ["id_rsa", "id_dsa", "id_ecdsa", "id_ed25519", ".netrc", ".pgpass", ".git-credentials"].contains(&name);
    let store = ends(&[".p12", ".pfx", ".jks", ".keystore", ".kdbx"]) && lower != "debug.keystore";
    let state = ends(&[".tfstate", ".tfstate.backup"]);
    (env || keys || store || state).then_some("is a file that holds secrets")
}

/// A line that only a person at a debugger needs. The whole line, so that a text about it is fine.
#[inline(never)]
fn leftover(kind: &str, line: &str) -> Option<&'static str> {
    let line = line.trim();
    let whole = |words: &'static [&'static str]| words.iter().copied().find(|w| line == *w || line.strip_suffix(';') == Some(w));
    match kind {
        "js" | "jsx" | "ts" | "tsx" | "mjs" | "cjs" | "vue" | "svelte" => whole(&["debugger"]),
        "py" => {
            if line.starts_with("import pdb") || line.starts_with("import ipdb") {
                return Some("pdb");
            }
            whole(&["breakpoint()", "pdb.set_trace()", "ipdb.set_trace()"])
        }
        "rb" | "rake" | "erb" => whole(&["binding.pry", "binding.irb", "byebug", "debugger"]),
        "ex" | "exs" => whole(&["IEx.pry", "IEx.pry()"]),
        "php" => ["var_dump(", "dd("].into_iter().find(|w| line.starts_with(w)).map(|_| "a dump of a variable"),
        "rs" => (line.starts_with("dbg!(") || line.contains("= dbg!(")).then_some("dbg!"),
        _ => None,
    }
}

#[cfg(test)]
mod tests;
