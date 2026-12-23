//! test-guard: did this change make the tests weaker? A test that is skipped, taken out or made to
//! say yes to everything, and a CI step that may fail now.

use tool::diff::{files, File, Kind, Line};
use tool::{first_and_more, json, Value};

tool::tool!(answer);

const LISTED: usize = 20;

fn answer(input: &Value) -> Value {
    let files = files(input["diff"].as_str().unwrap_or_default());
    let problems = check(&files);
    let reason = if problems.is_empty() { "no test got weaker".to_string() } else { first_and_more(&problems) };
    json!({
        "ok": problems.is_empty(),
        "reason": reason,
        "problems": problems.iter().take(LISTED).collect::<Vec<_>>(),
        "files": files.len(),
    })
}

fn check(files: &[File]) -> Vec<String> {
    let mut problems = Vec::new();
    let code_went = code_went(files);
    for file in files.iter().filter(|f| !f.deleted) {
        let path = &file.path;
        let kind = file.kind();
        // A new file of CI made nothing weaker.
        if ci(file) && !file.new {
            if let Some(at) = more(file, |l| may_fail(l.text)) {
                problems.push(format!("{path}:{at} lets a failing step pass"));
            }
        }
        if !is_test(file) && kind != "rs" {
            continue;
        }
        if let Some(at) = skipped(file, &kind) {
            problems.push(format!("{path}:{at} skips a test"));
        }
        if let Some(at) = more(file, |l| alone(&kind, l.text)) {
            problems.push(format!("{path}:{at} runs one test and leaves the others out"));
        }
        if let Some(at) = more(file, |l| always_true(l.text)) {
            problems.push(format!("{path}:{at} has a check that is always true"));
        }
        if let Some((at, n)) = checks_gone(file, &kind).filter(|_| !code_went) {
            let what = if n == 1 { "one check".to_string() } else { format!("{n} checks") };
            problems.push(format!("{path}:{at} lost {what} from a test that stays"));
        }
    }
    problems.extend(tests_gone(files).filter(|_| !code_went));
    problems
}

/// Whether the file holds tests, by the names that the common test runners look for.
fn is_test(file: &File) -> bool {
    let name = file.name();
    let stem = name.split('.').next().unwrap_or(name);
    let code = CODE.contains(&file.kind().as_str());
    code && (file.path.split('/').rev().skip(1).any(|p| ["test", "tests", "__tests__", "spec", "e2e"].contains(&p))
        || name.contains(".test.")
        || name.contains(".spec.")
        || name.contains(".cy.")
        || stem.starts_with("test_")
        || ["_test", "_spec", "Test", "Tests", "Spec"].iter().any(|e| stem.ends_with(e)))
}

const CODE: &[&str] = &[
    "js", "jsx", "ts", "tsx", "mjs", "cjs", "vue", "svelte", "py", "go", "rs", "java", "kt", "kts", "cs", "rb", "php", "swift", "ex", "exs", "dart",
    "scala", "c", "cc", "cpp", "m",
];

fn is_js(kind: &str) -> bool {
    ["js", "jsx", "ts", "tsx", "mjs", "cjs", "vue", "svelte"].contains(&kind)
}

/// A line of code, without the lines that are only a comment.
#[inline(never)]
fn code(line: &str) -> &str {
    let line = line.trim_ascii();
    if !line.starts_with(['/', '*', '#']) {
        return line;
    }
    if line.starts_with("//") || line.starts_with("* ") || line.starts_with("/*") || (line.starts_with('#') && !line.starts_with("#[")) {
        return "";
    }
    line
}

/// The line of the first match, when more matching lines were added than taken out: a test that
/// only moved is not a new finding.
fn more(file: &File, hit: impl Fn(&Line) -> bool) -> Option<usize> {
    let (mut came, mut went, mut first) = (0, 0, None);
    for line in file.lines().filter(|l| l.kind != Kind::Same && hit(l)) {
        if line.kind == Kind::Added {
            came += 1;
            first = first.or(Some(line.number));
        } else {
            went += 1;
        }
    }
    first.filter(|_| came > went)
}

/// `it.skip("name"`, `xit("name"`: with a name, because `test.skip(condition, ...)` asks first.
#[inline(never)]
fn js_call(line: &str, names: &[&str]) -> bool {
    let line = code(line);
    names.iter().any(|n| line.strip_prefix(n).is_some_and(|rest| rest.starts_with(['"', '\'', '`'])))
}

#[inline(never)]
fn skip_mark(kind: &str, line: &str) -> bool {
    let c = code(line);
    if c.len() < 4 {
        return false;
    }
    let starts = |marks: &[&str]| marks.iter().any(|m| c.starts_with(m));
    match kind {
        k if is_js(k) => js_call(
            line,
            &[
                "it.skip(",
                "test.skip(",
                "describe.skip(",
                "xit(",
                "xtest(",
                "xdescribe(",
                "it.fails(",
                "test.fails(",
                "it.failing(",
                "test.failing(",
                "test.fixme(",
            ],
        ),
        "py" => {
            starts(&["pytest.skip(", "self.skipTest(", "@unittest.skip(", "@skip(", "@unittest.expectedFailure"])
                || c == "@pytest.mark.skip"
                || c == "@pytest.mark.xfail"
                || starts(&["@pytest.mark.skip("])
                // xfail(sys.platform == "win32", reason="...") asks first.
                || c.strip_prefix("@pytest.mark.xfail(").is_some_and(|r| r.is_empty() || [")", "reason", "strict", "raises", "run"].iter().any(|w| r.starts_with(w)))
        }
        "go" => starts(&["t.Skip(", "t.Skipf(", "t.SkipNow(", "b.Skip("]),
        "rs" => starts(&["#[ignore"]),
        "java" | "kt" | "kts" | "scala" => starts(&["@Disabled", "@Ignore"]) && !starts(&["@DisabledOn", "@DisabledIf", "@IgnoreExtraProperties"]),
        "cs" => c.contains("(Skip = ") || starts(&["[Ignore"]),
        "rb" => starts(&["xit ", "xdescribe ", "xcontext ", "pending ", "skip "]) || c == "skip",
        "php" => c.contains("->markTestSkipped(") || c.contains("->markTestIncomplete("),
        "swift" => starts(&["throw XCTSkip("]) || c.contains("@Test(.disabled("),
        "ex" | "exs" => starts(&["@tag :skip", "@tag skip:"]),
        "dart" => c.contains("skip: true") || c.contains("skip: '"),
        _ => false,
    }
}

/// A skip that was added. One inside an `if`, or after an error that was caught, is a question about
/// the machine, and stays quiet.
fn skipped(file: &File, kind: &str) -> Option<usize> {
    more(file, |l| skip_mark(kind, l.text))?;
    const ASKS: &[&str] = &["if ", "if(", "} else", "else:", "else {", "elif ", "case ", "guard ", "unless ", "rescue", "except", "catch", "} catch"];
    let deep = |text: &str| text.len() - text.trim_start().len();
    for hunk in &file.hunks {
        let lines: Vec<&Line> = hunk.iter().filter(|l| l.kind != Kind::Removed && !code(l.text).is_empty()).collect();
        for (at, line) in lines.iter().enumerate() {
            if line.kind != Kind::Added || !skip_mark(kind, line.text) {
                continue;
            }
            // The line that it stands in: the nearest one above that begins further left.
            let around = lines[..at].iter().rev().find(|l| deep(l.text) < deep(line.text)).map_or("", |l| code(l.text));
            let asks = ASKS.iter().any(|w| around.starts_with(w)) || (kind == "rb" && [" if ", " unless "].iter().any(|w| line.text.contains(w)));
            if !asks {
                return Some(line.number);
            }
        }
    }
    None
}

#[inline(never)]
fn alone(kind: &str, line: &str) -> bool {
    is_js(kind) && js_call(line, &["it.only(", "test.only(", "describe.only(", "fit(", "fdescribe("])
}

#[inline(never)]
fn always_true(line: &str) -> bool {
    let c = code(line).trim_end_matches(';');
    if c.len() > 60 || !c.ends_with([')', 'e']) {
        return false;
    }
    let c: String = c.chars().filter(|c| !c.is_whitespace()).collect();
    [
        "expect(true).toBe(true)",
        "expect(true).toBeTruthy()",
        "expect(true).toEqual(true)",
        "expect(1).toBe(1)",
        "assert!(true)",
        "assertTrue(true)",
        "self.assertTrue(True)",
        "$this->assertTrue(true)",
        "XCTAssertTrue(true)",
        "assert(true)",
        "Assert.True(true)",
    ]
    .contains(&c.as_str())
        || code(line) == "assert True"
}

/// The name of a test, when the line begins one.
#[inline(never)]
fn test_name(kind: &str, line: &str) -> Option<String> {
    let c = code(line);
    let until = |rest: &str, ends: &[char]| rest.split(ends).next().map(str::to_string);
    match kind {
        k if is_js(k) => {
            let rest = ["it(", "test(", "it.skip(", "test.skip(", "xit(", "it.only(", "test.only("].iter().find_map(|n| c.strip_prefix(n))?;
            let quote = rest.chars().next().filter(|q| ['"', '\'', '`'].contains(q))?;
            until(&rest[1..], &[quote])
        }
        "py" => until(c.trim_start_matches("async ").strip_prefix("def ")?, &['(']).filter(|n| n.starts_with("test")),
        "go" => until(c.strip_prefix("func ")?, &['(']).filter(|n| n.starts_with("Test")),
        "rs" => ["#[test]", "#[tokio::test"].iter().any(|m| c.starts_with(m)).then(String::new),
        "java" | "kt" | "kts" | "scala" => ["@Test", "@ParameterizedTest"].iter().any(|m| c.starts_with(m)).then(String::new),
        "cs" => ["[Fact", "[Test", "[Theory"].iter().any(|m| c.starts_with(m)).then(String::new),
        "swift" => until(c.strip_prefix("func ")?, &['(']).filter(|n| n.starts_with("test")),
        "rb" => c.strip_prefix("it ").filter(|r| r.starts_with(['"', '\''])).map(str::to_string),
        "php" => until(c.strip_prefix("public function ")?, &['(']).filter(|n| n.starts_with("test")),
        _ => None,
    }
}

#[inline(never)]
fn is_check(line: &str) -> bool {
    let c = code(line);
    // Asked for every line of a push, and no check is shorter than this.
    if c.len() < 7 || !c.contains(['(', '.', '!', ' ']) {
        return false;
    }
    let c = c.strip_prefix("await ").or_else(|| c.strip_prefix("return ")).unwrap_or(c);
    let marks = [
        "expect(",
        "expect.",
        "assert",
        "self.assert",
        "t.Error",
        "t.Fatal",
        "require.",
        "Assert.",
        "XCTAssert",
        "#expect(",
        "#require(",
        "$this->assert",
    ];
    marks.iter().any(|m| c.starts_with(m)) || c.contains(".should")
}

/// Checks that were taken out while their test stayed. A part of the diff that also takes out a
/// test, or adds any check, is somebody rewriting, not weakening.
fn checks_gone(file: &File, kind: &str) -> Option<(usize, usize)> {
    let mut gone = file.removed().filter(|l| is_check(l.text));
    let first = gone.next()?;
    let rewritten = file.added().any(|l| is_check(l.text)) || file.removed().any(|l| test_name(kind, l.text).is_some());
    (!rewritten).then(|| (first.number, 1 + gone.count()))
}

/// Whether more code went away than came. Its tests and checks may go with it.
fn code_went(files: &[File]) -> bool {
    files.iter().any(|f| {
        let ends = f.kind();
        if is_test(f) || !CODE.contains(&ends.as_str()) || f.removed().next().is_none() {
            return false;
        }
        let count = |kind| {
            f.lines().filter(|l| l.kind == kind && !code(l.text).is_empty() && !is_check(l.text) && test_name(&ends, l.text).is_none()).count()
        };
        count(Kind::Removed) > count(Kind::Added)
    })
}

/// One test with a list of cases: it often takes the place of several.
#[inline(never)]
fn has_cases(line: &str) -> bool {
    ["@pytest.mark.parametrize", ".each(", ".each`", "@ParameterizedTest", "[Theory", "[TestCase", "#[case", "arguments:", "t.Run("]
        .iter()
        .any(|w| code(line).contains(w))
}

/// Tests that are in no file any more, and whose checks did not move into another one.
fn tests_gone(files: &[File]) -> Option<String> {
    let looked: Vec<(&File, String)> = files.iter().map(|f| (f, f.kind())).filter(|(f, kind)| is_test(f) || kind == "rs").collect();
    let names: Vec<(String, &str)> =
        looked.iter().flat_map(|(f, kind)| f.removed().filter_map(|l| test_name(kind, l.text)).map(|n| (n, f.path.as_str()))).collect();
    if names.is_empty() || looked.iter().any(|(f, _)| f.added().any(|l| has_cases(l.text))) {
        return None;
    }
    let came: Vec<String> = files.iter().flat_map(|f| f.added().filter_map(|l| test_name(&f.kind(), l.text))).collect();
    let checks = |kind| looked.iter().map(|(f, _)| f.lines().filter(|l| l.kind == kind && is_check(l.text)).count()).sum::<usize>();
    let went = checks(Kind::Removed);
    if names.len() <= came.len() || (went > 0 && checks(Kind::Added) >= went) {
        return None;
    }
    let left = names.len() - came.len();
    let (name, path) = names.into_iter().find(|(n, _)| !came.contains(n))?;
    let what = if left == 1 { "one test is gone".to_string() } else { format!("{left} tests are gone") };
    Some(if name.is_empty() { format!("{what}, from {path}") } else { format!("{what}, such as \"{name}\" from {path}") })
}

fn ci(file: &File) -> bool {
    let p = file.path.as_str();
    p.starts_with(".github/workflows/") || [".gitlab-ci.yml", "package.json", "Makefile", "azure-pipelines.yml", "justfile"].contains(&file.name())
}

#[inline(never)]
fn may_fail(line: &str) -> bool {
    let c = code(line);
    if !c.contains([':', '|', '-']) {
        return false;
    }
    let test = ["test", "lint", "check", "pytest", "vitest", "jest"].iter().any(|w| c.contains(w));
    c == "continue-on-error: true" || c == "allow_failure: true" || (test && (c.contains("|| true") || c.contains("--passWithNoTests")))
}

#[cfg(test)]
mod tests;
