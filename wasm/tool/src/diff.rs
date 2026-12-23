//! Reads what `git diff` prints.

/// Ahto Term hides secrets before a tool sees a diff, and this stands in their place. A private key
/// loses all its lines but one. A file on the never-send list loses its name.
pub const HIDDEN: &str = "\u{2022}\u{2022}\u{2022}\u{2022}";

/// How a line stands in a diff.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Kind {
    Added,
    Removed,
    Same,
}

pub struct Line<'a> {
    pub kind: Kind,
    /// Its number in the new file; for a removed line, the number of the line that follows it.
    pub number: usize,
    pub text: &'a str,
}

#[derive(Default)]
pub struct File<'a> {
    pub path: String,
    pub new: bool,
    pub deleted: bool,
    /// Its lines, one list for each `@@` part.
    pub hunks: Vec<Vec<Line<'a>>>,
    /// Whether Ahto Term has hidden something in it.
    pub hides: bool,
    /// The line where a private key was added, when Ahto Term has hidden it.
    pub hidden_key: Option<usize>,
}

impl<'a> File<'a> {
    pub fn lines(&self) -> impl Iterator<Item = &Line<'a>> {
        self.hunks.iter().flatten()
    }
    pub fn added(&self) -> impl Iterator<Item = &Line<'a>> {
        self.lines().filter(|l| l.kind == Kind::Added)
    }
    pub fn removed(&self) -> impl Iterator<Item = &Line<'a>> {
        self.lines().filter(|l| l.kind == Kind::Removed)
    }
    /// The last part of the path.
    pub fn name(&self) -> &str {
        self.path.rsplit('/').next().unwrap_or(&self.path)
    }
    /// What comes after the last dot of the name, in small letters.
    pub fn kind(&self) -> String {
        self.name().rsplit_once('.').map(|(_, e)| e.to_ascii_lowercase()).unwrap_or_default()
    }
}

/// `a/src/x`, `"b/caf\303\251"` or `/dev/null` as a plain path.
fn plain(name: &str) -> String {
    let name = name.trim_end_matches(['\t', '\r']);
    let mut out = Vec::new();
    if let Some(quoted) = name.strip_prefix('"').and_then(|n| n.strip_suffix('"')) {
        let b = quoted.as_bytes();
        let mut i = 0;
        while i < b.len() {
            let octal = b.get(i + 1..i + 4).filter(|d| b[i] == b'\\' && d.iter().all(|c| (b'0'..=b'7').contains(c)));
            if let Some(d) = octal {
                out.push(d.iter().fold(0u32, |n, c| n * 8 + u32::from(c - b'0')) as u8);
                i += 4;
            } else {
                if b[i] == b'\\' {
                    i += 1;
                }
                out.extend(b.get(i));
                i += 1;
            }
        }
    } else {
        out = name.as_bytes().to_vec();
    }
    let name = String::from_utf8_lossy(&out).into_owned();
    match name.split_once('/') {
        // git writes a/ and b/, and with diff.mnemonicPrefix also c/, i/, w/ and o/.
        Some(("a" | "b" | "c" | "i" | "w" | "o", rest)) => rest.to_string(),
        _ => name,
    }
}

#[inline(never)]
fn header(file: &mut File, line: &str) {
    if line.starts_with("new file mode") {
        file.new = true;
    } else if line.starts_with("deleted file mode") {
        file.deleted = true;
    } else if let Some(to) = line.strip_prefix("rename to ") {
        file.path = plain(&format!("b/{to}"));
    } else if let Some(to) = line.strip_prefix("+++ ").filter(|t| *t != "/dev/null") {
        file.path = plain(to);
    }
}

/// The path in `diff --git a/x b/x`, for a file with no `+++` line (an empty or a binary one).
#[inline(never)]
fn from_header(rest: &str) -> String {
    if let Some(open) = rest.strip_suffix('"') {
        if let Some(at) = open.rfind('"') {
            return plain(&rest[at..]);
        }
    }
    // Both halves hold the same name unless it was renamed, and then `rename to` says it.
    let half = rest.len() / 2;
    match rest.get(half..) {
        Some(second) if second.starts_with(' ') => plain(&second[1..]),
        _ => plain(rest.rsplit(' ').next().unwrap_or(rest)),
    }
}

#[inline(never)]
fn numbers(range: &str) -> (usize, usize) {
    let (start, count) = range[1..].split_once(',').unwrap_or((&range[1..], "1"));
    (start.parse().unwrap_or(0), count.parse().unwrap_or(0))
}

pub fn files(diff: &str) -> Vec<File<'_>> {
    let mut files: Vec<File> = Vec::new();
    // Lines of the open part that are still to come, in the old and in the new file.
    let (mut old_left, mut new_left, mut number) = (0usize, 0usize, 0usize);
    let mut hidden = None;
    // Asked once for the whole diff, and then only where it is true: a push can be 900 KB.
    let dots = diff.contains(HIDDEN);
    for line in diff.split('\n') {
        if let Some(rest) = line.strip_prefix("diff --git ") {
            // Inside a part every line starts with a space, + or -, so this is always a header.
            close(&mut files, hidden.take(), old_left, new_left);
            (old_left, new_left) = (0, 0);
            files.push(File { path: from_header(rest), ..File::default() });
            continue;
        }
        let Some(file) = files.last_mut() else { continue };
        if let Some(rest) = line.strip_prefix("@@ ") {
            close(&mut files, hidden.take(), old_left, new_left);
            let mut ranges = rest.split(' ');
            old_left = numbers(ranges.next().unwrap_or("-0")).1;
            (number, new_left) = numbers(ranges.next().unwrap_or("+0"));
            if let Some(file) = files.last_mut() {
                file.hunks.push(Vec::new());
            }
            continue;
        }
        if old_left == 0 && new_left == 0 {
            header(file, line);
            continue;
        }
        let (kind, text) = match line.as_bytes().first() {
            Some(b'+') => (Kind::Added, &line[1..]),
            Some(b'-') => (Kind::Removed, &line[1..]),
            Some(b' ') => (Kind::Same, &line[1..]),
            None => (Kind::Same, ""),
            Some(b'\\') => continue,
            Some(_) => {
                hidden = Some(number);
                continue;
            }
        };
        if kind != Kind::Added {
            old_left = old_left.saturating_sub(1);
        }
        if dots && kind != Kind::Removed && text.contains(HIDDEN) {
            file.hides = true;
            if hidden.is_none() && text.trim() == HIDDEN {
                hidden = Some(number);
            }
        }
        if let Some(hunk) = file.hunks.last_mut() {
            hunk.push(Line { kind, number, text });
        }
        if kind != Kind::Removed {
            new_left = new_left.saturating_sub(1);
            number += 1;
        }
    }
    close(&mut files, hidden, old_left, new_left);
    files
}

/// A hidden private key takes its lines out of the diff. When more new lines are missing than old
/// ones, the key was added. The first line of a hidden key loses its `+` too, or keeps it.
#[inline(never)]
fn close(files: &mut [File], hidden: Option<usize>, old_left: usize, new_left: usize) {
    if let (true, Some(file)) = (new_left > old_left, files.last_mut()) {
        let first = file.hunks.last().and_then(|h| h.iter().find(|l| l.kind == Kind::Added && l.text.contains(HIDDEN)).map(|l| l.number));
        file.hidden_key = file.hidden_key.or(hidden).or(first);
    }
}

/// For tests: a diff of one file. Each line starts with a space, `+` or `-`; `head` is "", "new"
/// or "deleted".
pub fn sample(path: &str, head: &str, lines: &[&str]) -> String {
    let count = |without: char| lines.iter().filter(|l| !l.starts_with(without)).count();
    let mode = if head.is_empty() { String::new() } else { format!("{head} file mode 100644\n") };
    let from = if head == "new" { "/dev/null".into() } else { format!("a/{path}") };
    let to = if head == "deleted" { "/dev/null".into() } else { format!("b/{path}") };
    format!(
        "diff --git a/{path} b/{path}\n{mode}index 1111111..2222222 100644\n--- {from}\n+++ {to}\n@@ -10,{} +10,{} @@ def x():\n{}\n",
        count('+'),
        count('-'),
        lines.join("\n")
    )
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn lines_have_the_numbers_of_the_new_file() {
        let text = sample("src/a.py", "", &[" one", "-two", "+three", "+four", " five"]) + &sample("b.txt", "new", &["+x"]);
        let f = files(&text);
        assert_eq!(f.len(), 2);
        assert_eq!(f[0].path, "src/a.py");
        assert_eq!(f[0].added().map(|l| (l.number, l.text)).collect::<Vec<_>>(), [(11, "three"), (12, "four")]);
        assert_eq!(f[0].removed().map(|l| l.text).collect::<Vec<_>>(), ["two"]);
        assert!(f[1].new && !f[0].new);
    }

    #[test]
    fn a_line_that_looks_like_a_header_is_a_line() {
        let text = sample("q.sql", "", &["--- a note", "+++ another", " diff"]);
        let f = files(&text);
        assert_eq!(f[0].path, "q.sql");
        assert_eq!(f[0].removed().next().unwrap().text, "-- a note");
        assert_eq!(f[0].added().next().unwrap().text, "++ another");
    }

    #[test]
    fn names_with_spaces_quotes_and_no_lines() {
        let f = |s: &str| files(s).remove(0).path;
        assert_eq!(f("diff --git a/my file.txt b/my file.txt\nnew file mode 100644\nindex 0..0\n"), "my file.txt");
        assert_eq!(f("diff --git \"a/caf\\303\\251.txt\" \"b/caf\\303\\251.txt\"\nnew file mode 100644\n"), "caf\u{e9}.txt");
        assert_eq!(f("diff --git a/a.txt b/b.txt\nsimilarity index 100%\nrename from a.txt\nrename to b.txt\n"), "b.txt");
        assert_eq!(f("diff --git i/a.txt w/a.txt\n--- i/a.txt\n+++ w/a.txt\n@@ -1 +1 @@\n-a\n+b\n"), "a.txt");
    }

    #[test]
    fn a_hidden_key_counts_only_when_it_was_added() {
        let cut = |old, new| format!("diff --git a/k b/k\n--- a/k\n+++ b/k\n@@ -1,{old} +1,{new} @@\n a\n[private key hidden]\n b\n");
        assert_eq!(files(&cut(2, 9))[0].hidden_key, Some(2));
        assert_eq!(files(&cut(9, 2))[0].hidden_key, None);
        // The other form: the whole block is four dots in one added line.
        let text = format!("diff --git a/k b/k\nnew file mode 100644\n--- /dev/null\n+++ b/k\n@@ -0,0 +1,8 @@\n+{HIDDEN}\ndiff --git a/a b/a\n--- a/a\n+++ b/a\n@@ -1 +1 @@\n-a = 1\n+a = {HIDDEN}\n");
        assert_eq!(files(&text).iter().map(|f| f.hidden_key).collect::<Vec<_>>(), [Some(1), None]);
    }
}
