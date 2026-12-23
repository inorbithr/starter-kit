//! Keys by their shape. Each service gives its keys a fixed beginning, so a match is almost
//! always a real one. A password in a plain assignment has no shape and is not looked for: too
//! many examples and tests look just like it.

use tool::diff::{File, HIDDEN};

struct Shape {
    begins: &'static str,
    /// How many characters follow it at least.
    length: usize,
    what: &'static str,
}

const fn shape(begins: &'static str, length: usize, what: &'static str) -> Shape {
    Shape { begins, length, what }
}

/// The longer beginning stands before the shorter one.
const SHAPES: &[Shape] = &[
    shape("AKIA", 16, "an AWS key"),
    shape("ASIA", 16, "an AWS key"),
    shape("ghp_", 36, "a GitHub token"),
    shape("gho_", 36, "a GitHub token"),
    shape("ghu_", 36, "a GitHub token"),
    shape("ghs_", 36, "a GitHub token"),
    shape("ghr_", 36, "a GitHub token"),
    shape("github_pat_", 22, "a GitHub token"),
    shape("glpat-", 20, "a GitLab token"),
    shape("sk-ant-", 20, "an Anthropic key"),
    shape("sk-proj-", 20, "an OpenAI key"),
    shape("sk_live_", 20, "a Stripe live key"),
    shape("rk_live_", 20, "a Stripe live key"),
    shape("xoxb-", 20, "a Slack token"),
    shape("xoxp-", 20, "a Slack token"),
    shape("xapp-", 20, "a Slack token"),
    shape("AIza", 35, "a Google key"),
    shape("npm_", 36, "an npm token"),
    shape("hf_", 30, "a Hugging Face token"),
    shape("SG.", 50, "a SendGrid key"),
];

#[inline(never)]
pub fn find(line: &str, next: &str, firebase: bool) -> Option<&'static str> {
    let bytes = line.as_bytes();
    // Every byte of a push goes through here. Ahto Term counts the whole body of a loop as work
    // each time, also the branches that are not taken, so the rare part is a function of its own.
    for at in 0..bytes.len() {
        let rare = match bytes[at] {
            b':' => bytes.get(at + 1) == Some(&b'/'),
            b'-' | b'A' | b'S' | b'g' | b'h' | b'n' | b'r' | b's' | b'x' => at == 0 || !bytes[at - 1].is_ascii_alphanumeric(),
            _ => false,
        };
        if rare {
            let what = begins(&line[at..], next, firebase);
            if what.is_some() {
                return what;
            }
        }
    }
    None
}

/// What begins right here, if anything.
#[inline(never)]
fn begins(here: &str, next: &str, firebase: bool) -> Option<&'static str> {
    if let Some(rest) = here.strip_prefix("://") {
        return password_in_address(rest).then_some("a password in an address");
    }
    if let Some(rest) = here.strip_prefix("-----BEGIN ") {
        return private_key(rest, next).then_some("a private key");
    }
    by_shape(here, firebase)
}

/// Whether a key begins here.
fn by_shape(here: &str, firebase: bool) -> Option<&'static str> {
    let s = SHAPES.iter().find(|s| here.starts_with(s.begins))?;
    if s.begins == "AIza" && firebase {
        return None;
    }
    let rest = &here[s.begins.len()..];
    if rest.starts_with(HIDDEN) {
        return Some(s.what);
    }
    // These have letters and digits only, and names in code often have more.
    let plain = s.begins.len() <= 4 && s.begins.ends_with('_');
    let key: String = rest.chars().take_while(|c| c.is_ascii_alphanumeric() || (!plain && "_-.".contains(*c))).collect();
    // An AWS key has one length and no small letters.
    let exact = !s.what.contains("AWS") || (key.len() == 16 && !key.bytes().any(|b| b.is_ascii_lowercase()));
    (key.len() >= s.length && exact && !made_up(&key)).then_some(s.what)
}

/// `EXAMPLE`, `xxxx`, `1234567890` or the same few characters: somebody wrote it for a reader.
fn made_up(key: &str) -> bool {
    let lower = key.to_ascii_lowercase();
    let mut seen = [false; 128];
    lower.bytes().for_each(|b| seen[usize::from(b) & 127] = true);
    ["example", "xxxx", "your", "12345", "abcdef", "test", "fake", "dummy", "placeholder"].iter().any(|w| lower.contains(w))
        || seen.iter().filter(|s| **s).count() < 9
        || !lower.bytes().any(|b| b.is_ascii_digit())
}

/// The first line of a private key, with key material behind it. The words alone are fine: they
/// stand in every program that reads keys.
fn private_key(after_begin: &str, next: &str) -> bool {
    let Some((kind, rest)) = after_begin.split_once("-----") else { return false };
    let material = |s: &str| s.chars().take_while(|c| c.is_ascii_alphanumeric() || matches!(c, '+' | '/' | '=')).count() >= 40;
    let rest = rest.trim_start_matches("\\r").trim_start_matches("\\n");
    kind.ends_with("PRIVATE KEY") && (material(rest) || material(next.trim_start_matches(['+', ' ', '"', '\''])))
}

/// `postgres://shop:hunter2@db.example.com`: a password for a machine that is somewhere else.
fn password_in_address(rest: &str) -> bool {
    let end = rest.find(|c: char| c.is_whitespace() || "\"'`/<>)".contains(c)).unwrap_or(rest.len());
    let Some((login, host)) = rest[..end].rsplit_once('@') else { return false };
    let Some((user, password)) = login.split_once(':') else { return false };
    let host = host.split(':').next().unwrap_or_default().to_ascii_lowercase();
    let far = host.contains('.')
        && !host.starts_with("127.")
        && !host.ends_with(".local")
        && !host.ends_with(".test")
        && !host.ends_with(".internal")
        && !host.contains("example");
    let filled = |c: char| "${}<>%*[]()".contains(c);
    let lower = password.to_ascii_lowercase();
    let simple = ["", "pass", "password", "secret", "changeme", "token", "pwd", "x", "xxx", "xxxx"].contains(&lower.as_str());
    far && !simple && password != user && !password.contains(filled) && !password.contains(HIDDEN)
}

/// Firebase puts a Google key into every web app on purpose. It only names the project.
pub fn is_firebase(file: &File) -> bool {
    ["google-services.json", "GoogleService-Info.plist"].contains(&file.name())
        || file.lines().any(|l| l.text.contains("firebaseapp.com") || l.text.contains("authDomain"))
}
