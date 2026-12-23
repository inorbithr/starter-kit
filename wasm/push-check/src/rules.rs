//! The project's own rules, `.ahto/push-check.toml`. Three keys, all optional:
//!
//! ```toml
//! allow = ["tests/fixtures/**"]   # files that are not looked at
//! never = ["exports/**"]          # files that never leave
//! changelog = "CHANGELOG.md"      # every push adds a line here
//! ```
//!
//! Anything else is refused, so that a typing mistake does not switch a rule off in silence.

#[derive(Debug, Default, PartialEq)]
pub struct Rules {
    pub allow: Vec<String>,
    pub never: Vec<String>,
    pub changelog: Option<String>,
}

pub fn parse(text: &str) -> Result<Rules, String> {
    let mut rules = Rules::default();
    let mut lines = text.lines().enumerate();
    while let Some((n, line)) = lines.next() {
        let mut line = uncomment(line).trim().to_string();
        if line.is_empty() {
            continue;
        }
        while line.contains('[') && !line.ends_with(']') {
            let Some((_, more)) = lines.next() else { return Err(format!("line {}: the list has no end", n + 1)) };
            line.push_str(uncomment(more).trim());
        }
        let wrong = || format!("line {}: write allow = [\"...\"], never = [\"...\"] or changelog = \"...\"", n + 1);
        let (key, value) = line.split_once('=').ok_or_else(wrong)?;
        let value = value.trim();
        match key.trim() {
            "allow" => rules.allow = list(value).ok_or_else(wrong)?,
            "never" => rules.never = list(value).ok_or_else(wrong)?,
            "changelog" => rules.changelog = Some(word(value).ok_or_else(wrong)?),
            _ => return Err(wrong()),
        }
    }
    Ok(rules)
}

/// The line without its comment; a `#` inside quotes stays.
fn uncomment(line: &str) -> &str {
    let mut quoted = false;
    for (at, c) in line.char_indices() {
        match c {
            '"' => quoted = !quoted,
            '#' if !quoted => return &line[..at],
            _ => {}
        }
    }
    line
}

fn word(s: &str) -> Option<String> {
    let inside = s.strip_prefix('"')?.strip_suffix('"')?;
    (!inside.is_empty() && !inside.contains(['"', '\\'])).then(|| inside.to_string())
}

fn list(s: &str) -> Option<Vec<String>> {
    let inside = s.strip_prefix('[')?.strip_suffix(']')?.trim();
    let inside = inside.strip_suffix(',').unwrap_or(inside);
    if inside.is_empty() {
        return Some(Vec::new());
    }
    inside.split(',').map(|w| word(w.trim())).collect()
}
