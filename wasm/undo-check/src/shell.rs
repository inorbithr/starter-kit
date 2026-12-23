//! Reads a shell line far enough to know which programs run with which words. It is not a shell:
//! it does not know what a variable holds, and it does not open the scripts that a line starts.

/// One program that a line runs.
#[derive(Default, Debug)]
pub struct Run {
    /// Variables that are set in front of it, like `RAILS_ENV=test`.
    pub set: Vec<String>,
    words: Vec<String>,
}

impl Run {
    /// The program without its folder: `rm` for `/bin/rm`.
    pub fn name(&self) -> &str {
        self.words.first().map_or("", |w| w.rsplit('/').next().unwrap_or(w))
    }
    pub fn args(&self) -> &[String] {
        self.words.get(1..).unwrap_or_default()
    }
    pub fn has(&self, word: &str) -> bool {
        self.args().iter().any(|a| a == word)
    }
    pub fn any(&self, words: &[&str]) -> bool {
        words.iter().any(|w| self.has(w))
    }
    /// The words that are no options.
    pub fn words(&self) -> Vec<&str> {
        self.args().iter().map(String::as_str).filter(|a| !a.starts_with('-')).collect()
    }
}

/// Programs that run the program behind them. The number is how many words of their own follow.
const FRONT: &[(&str, usize)] = &[
    ("sudo", 0),
    ("doas", 0),
    ("env", 0),
    ("command", 0),
    ("exec", 0),
    ("nohup", 0),
    ("time", 0),
    ("nice", 0),
    ("caffeinate", 0),
    ("xargs", 0),
    ("timeout", 1),
    ("npx", 0),
    ("bunx", 0),
    ("uv", 1),
    ("poetry", 1),
    ("bundle", 1),
    ("pnpm", 0),
    ("yarn", 0),
    ("then", 0),
    ("do", 0),
    ("else", 0),
    ("if", 0),
    ("while", 0),
    ("!", 0),
    ("{", 0),
];

pub fn runs(command: &str) -> Vec<Run> {
    let mut out = Vec::new();
    read(command, &mut out, 0);
    out
}

fn read(command: &str, out: &mut Vec<Run>, depth: usize) {
    if depth > 4 {
        return;
    }
    let mut inner = Vec::new();
    for words in split(command, &mut inner) {
        add(words, out, depth);
    }
    for text in inner {
        read(&text, out, depth + 1);
    }
}

fn add(mut words: Vec<String>, out: &mut Vec<Run>, depth: usize) {
    let mut run = Run::default();
    loop {
        let Some(first) = words.first() else { return };
        let assigns = first.split_once('=').is_some_and(|(n, _)| !n.is_empty() && n.chars().all(|c| c.is_ascii_alphanumeric() || c == '_'));
        if assigns {
            run.set.push(words.remove(0));
            continue;
        }
        let name = first.rsplit('/').next().unwrap_or(first).to_string();
        let Some((_, own)) = FRONT.iter().find(|(n, _)| *n == name) else { break };
        // `pnpm unpublish` is the program itself; `pnpm prisma ...` runs another one.
        if ["pnpm", "yarn"].contains(&name.as_str()) && words.get(1).is_none_or(|w| w == "unpublish") {
            break;
        }
        if ["uv", "poetry", "bundle"].contains(&name.as_str()) && !words.get(1).is_some_and(|w| w == "run" || w == "exec") {
            break;
        }
        words.remove(0);
        while words.first().is_some_and(|w| w.starts_with('-') && w.len() > 1) {
            let option = words.remove(0);
            if ["-n", "-I", "-u", "-P", "-L"].contains(&option.as_str()) && !words.is_empty() {
                words.remove(0);
            }
        }
        words.drain(..(*own).min(words.len()));
    }
    run.words = words;
    // A shell inside the line, here or on another machine: read what it is told to run.
    let name = run.name().to_string();
    if ["sh", "bash", "zsh", "dash", "fish"].contains(&name.as_str()) {
        let at = run.args().iter().position(|a| a.starts_with('-') && !a.starts_with("--") && a.ends_with('c'));
        if let Some(text) = at.and_then(|i| run.args().get(i + 1)) {
            read(&text.clone(), out, depth + 1);
        }
    } else if name == "eval" {
        read(&run.args().join(" "), out, depth + 1);
    } else if name == "ssh" {
        let mut args = run.args().iter();
        while let Some(a) = args.next() {
            if ["-i", "-p", "-l", "-o", "-F", "-J"].contains(&a.as_str()) {
                args.next();
            } else if !a.starts_with('-') {
                break;
            }
        }
        read(&args.cloned().collect::<Vec<_>>().join(" "), out, depth + 1);
    } else if ["docker", "podman", "kubectl", "docker-compose"].contains(&name.as_str()) && run.has("exec") {
        // `docker exec db psql -c "..."`: start at the first program that we know.
        let known = ["psql", "mysql", "mariadb", "redis-cli", "mongosh", "mongo", "sh", "bash", "rm", "rails", "dropdb"];
        if let Some(i) = run.args().iter().position(|a| known.contains(&a.rsplit('/').next().unwrap_or(a))) {
            add(run.args()[i..].to_vec(), out, depth + 1);
        }
    }
    out.push(run);
}

/// The programs of a line with their words, quotes taken off. What stands in `$( )` or in backticks
/// goes to `inner`, and the text behind `<<END` goes with the program when that is a shell or a
/// database client, and is left out when not.
fn split(command: &str, inner: &mut Vec<String>) -> Vec<Vec<String>> {
    let mut all = vec![Vec::new()];
    let mut word = String::new();
    let mut open = false; // a word has begun, also an empty one in quotes
    let mut here: Vec<(String, usize)> = Vec::new();
    let c: Vec<char> = command.chars().collect();
    let mut i = 0;
    macro_rules! end_word {
        () => {
            if open {
                all.last_mut().expect("never empty").push(std::mem::take(&mut word));
                open = false;
            }
        };
    }
    while i < c.len() {
        match c[i] {
            '\\' => {
                if c.get(i + 1) != Some(&'\n') {
                    word.extend(c.get(i + 1));
                    open = true;
                }
                i += 2;
            }
            '\'' => {
                open = true;
                i += 1;
                while i < c.len() && c[i] != '\'' {
                    word.push(c[i]);
                    i += 1;
                }
                i += 1;
            }
            '"' => {
                open = true;
                i += 1;
                while i < c.len() && c[i] != '"' {
                    if c[i] == '\\' && c.get(i + 1).is_some_and(|n| "\"\\$`".contains(*n)) {
                        i += 1;
                        word.push(c[i]);
                    } else if c[i] == '$' && c.get(i + 1) == Some(&'(') {
                        i = nested(&c, i + 1, inner);
                        word.push_str("$RESULT");
                        continue;
                    } else {
                        word.push(c[i]);
                    }
                    i += 1;
                }
                i += 1;
            }
            '$' if c.get(i + 1) == Some(&'(') => {
                open = true;
                word.push_str("$RESULT");
                i = nested(&c, i + 1, inner);
            }
            '`' => {
                let end = (i + 1..c.len()).find(|j| c[*j] == '`').unwrap_or(c.len());
                inner.push(c[i + 1..end].iter().collect());
                word.push_str("$RESULT");
                open = true;
                i = end + 1;
            }
            '<' if c.get(i + 1) == Some(&'<') && c.get(i + 2) != Some(&'<') => {
                end_word!();
                i += 2;
                if c.get(i) == Some(&'-') {
                    i += 1;
                }
                while c.get(i) == Some(&' ') {
                    i += 1;
                }
                let mut name = String::new();
                while i < c.len() && !c[i].is_whitespace() && !";|&<>)".contains(c[i]) {
                    if !"'\"\\".contains(c[i]) {
                        name.push(c[i]);
                    }
                    i += 1;
                }
                here.push((name, all.len() - 1));
            }
            '\n' if !here.is_empty() => {
                end_word!();
                i += 1;
                for (name, of) in here.drain(..) {
                    let mut text = String::new();
                    while i < c.len() {
                        let end = (i..c.len()).find(|j| c[*j] == '\n').unwrap_or(c.len());
                        let line: String = c[i..end].iter().collect();
                        i = end + 1;
                        if line.trim() == name {
                            break;
                        }
                        text.push_str(&line);
                        text.push('\n');
                    }
                    let reader: &mut Vec<String> = &mut all[of];
                    let program =
                        reader.iter().find(|w| !w.contains('=') && *w != "sudo").map_or("", |w| w.rsplit('/').next().unwrap_or(w)).to_string();
                    if ["sh", "bash", "zsh", "ssh"].contains(&program.as_str()) {
                        inner.push(text);
                    } else if ["psql", "mysql", "mariadb", "sqlite3", "mongosh", "docker", "kubectl"].contains(&program.as_str()) {
                        reader.push(text);
                    }
                }
                all.push(Vec::new());
            }
            ';' | '\n' | '|' | '&' | '(' | ')' => {
                // `2>&1` and `&>file` are no new program.
                if c[i] == '&' && (c.get(i + 1) == Some(&'>') || (i > 0 && c[i - 1] == '>')) {
                    i += 1;
                    continue;
                }
                end_word!();
                all.push(Vec::new());
                i += 1;
            }
            '#' if !open => {
                while i < c.len() && c[i] != '\n' {
                    i += 1;
                }
            }
            ' ' | '\t' | '\r' => {
                end_word!();
                i += 1;
            }
            '>' | '<' => {
                // A redirection: its file is no word of the program.
                if word.chars().all(|c| c.is_ascii_digit()) {
                    word.clear();
                    open = false;
                }
                end_word!();
                while c.get(i).is_some_and(|x| "<>&| ".contains(*x)) {
                    i += 1;
                }
                while i < c.len() && !c[i].is_whitespace() && !";|&()".contains(c[i]) {
                    i += 1;
                }
            }
            x => {
                word.push(x);
                open = true;
                i += 1;
            }
        }
    }
    if open {
        all.last_mut().expect("never empty").push(word);
    }
    all.retain(|w| !w.is_empty());
    all
}

/// From an opening bracket to the one that closes it; what stands between goes to `inner`.
fn nested(c: &[char], from: usize, inner: &mut Vec<String>) -> usize {
    let mut depth = 0;
    for (j, x) in c.iter().enumerate().skip(from) {
        match x {
            '(' => depth += 1,
            ')' => {
                depth -= 1;
                if depth == 0 {
                    inner.push(c[from + 1..j].iter().collect());
                    return j + 1;
                }
            }
            _ => {}
        }
    }
    inner.push(c[(from + 1).min(c.len())..].iter().collect());
    c.len()
}
