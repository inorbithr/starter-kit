//! Good cases must pass without a word, bad ones must be caught. No key here is real, and none
//! stands in this file in one piece: a key scanner would be right to complain.

use super::*;
use tool::diff::sample;

/// 40 characters that look like a key and belong to nobody.
const BODY: &str = "R7tKq2Zw9LmX4vBn8JhD3sFy6GpC5aQe1UoWiTzN";

fn one(path: &str, head: &str, lines: &[&str]) -> Vec<String> {
    check(&files(&sample(path, head, lines)), &Rules::default(), &|_| None)
}
/// As Ahto Term shows it: `shown` in the diff, `real` in the file, in line 11.
fn hidden(path: &str, shown: &str, real: &str) -> Vec<String> {
    let text = format!("{}{real}\n", "a line\n".repeat(10));
    let diff = sample(path, "", &[" before", &format!("+{shown}"), " after"]);
    check(&files(&diff), &Rules::default(), &|p| (p == path).then(|| text.clone()))
}
fn line(path: &str, text: &str) -> Vec<String> {
    one(path, "", &[" before", &format!("+{text}"), " after"])
}

#[test]
fn good_pushes_pass() {
    let dots = "\u{2022}\u{2022}\u{2022}\u{2022}";
    let cases: Vec<(&str, Vec<String>)> = vec![
        ("ordinary code", line("src/shop.py", "total = price * count")),
        ("a key from the environment", line("src/pay.ts", "const key = process.env.STRIPE_KEY")),
        ("a made-up key in the docs", line("README.md", &format!("export GITHUB_TOKEN=ghp_{}", "x".repeat(36)))),
        ("the example key of AWS", line("docs/aws.md", &format!("AKIA{}", "IOSFODNN7EXAMPLE"))),
        ("a password in a local address", line("compose.yml", "DATABASE_URL: postgres://shop:shop@localhost:5432/shop")),
        ("a password in a container's address", line("compose.yml", "DATABASE_URL: postgres://shop:bread1@db:5432/shop")),
        ("an address with a variable", line("app.py", "url = f\"postgres://{user}:{password}@{host}.example.com/shop\"")),
        ("an address with a shell variable", line("run.sh", "psql postgres://shop:${DB_PASSWORD}@db.shop.net/shop")),
        ("code that looks for private keys", line("src/keys.py", concat!("if text.startswith('-----BEGIN ", "PRIVATE KEY-----'):"))),
        ("an example of .env", one(".env.example", "new", &["+STRIPE_KEY="])),
        ("a public key", one("deploy.pub", "new", &["+ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIJx grace"])),
        ("a certificate", one("certs/ca.pem", "new", &["+-----BEGIN CERTIFICATE-----", &format!("+{BODY}{BODY}")])),
        ("a file about debugging", line("docs/debugging.md", "Write `debugger;` where you want to stop.")),
        ("debugger in a longer line", line("src/a.js", "const debuggerName = 'x'")),
        ("console.log, which many programs keep", line("src/server.js", "console.log(`listening on ${port}`)")),
        ("print", line("cli.py", "print(result)")),
        ("a heading underlined with equals signs", line("README.md", "=======")),
        ("half a conflict in a text about git", line("docs/git.md", "<<<<<<< HEAD")),
        ("a key taken out", one("a.py", "", &[&format!("-key = 'ghp_{}'", &BODY[..36]), "+key = os.environ['KEY']"])),
        ("a private file taken out", one(".env", "deleted", &["-A=1"])),
        (
            "a Google key that Firebase puts into every page",
            one("web/fire.js", "new", &[&format!("+  apiKey: 'AIza{}',", &BODY[..35]), "+  authDomain: 'shop.firebaseapp.com',"]),
        ),
        ("a checksum", line("go.sum", "example.com/x v1.0.0 h1:47DEQpj8HBSa+/TImW+5JCeuQeRkm5NMpJWZG3hSuFU=")),
        ("a word that begins like a key", line("a.css", ".hf_wrapper-large-with-a-long-name-for-the-header-v2 {}")),
        ("a secret that has no shape, hidden by Term", line("a.py", &format!("password = '{dots}'"))),
        ("a package that a test needs", one("tests/fixtures/old/node_modules/left/index.js", "new", &["+x"])),
        ("a harmless value that Term hid", hidden("compose.yml", &format!("PORT={dots}"), "PORT=8080")),
        ("a password from the environment that Term hid", hidden("a.py", &format!("password = {dots}"), "password = os.environ['PASSWORD']")),
        ("a hidden line in a file that is another one now", hidden("a.py", &format!("token = '{dots}'"), "something else")),
        ("a file on the never-send list that was there before", one(&format!("{dots} never-send list"), "", &["+x"])),
        ("a build folder in a name", line("docs/node_modules.md", "about node_modules")),
        ("an environment file that was there before", one(".env.production", "", &["+PORT=80"])),
        ("the debug key of Android, public by design", one("android/debug.keystore", "new", &["+x"])),
    ];
    let wrong: Vec<_> = cases.iter().filter(|(_, p)| !p.is_empty()).collect();
    assert!(wrong.is_empty(), "{wrong:#?}");
    println!("push-check: {} good cases passed", cases.len());
}

#[test]
fn bad_pushes_are_caught() {
    let dots = "\u{2022}\u{2022}\u{2022}\u{2022}";
    let key = |begins: &str, n: usize| format!("{begins}{}{}", BODY, BODY)[..begins.len() + n].to_string();
    let mut cases: Vec<(&str, Vec<String>, &str)> = vec![
        ("a GitHub token", line("a.py", &format!("token = '{}'", key("ghp_", 36))), "a.py:11 holds a GitHub token"),
        ("a GitHub token, hidden by Term", line("a.py", &format!("token = 'ghp_{dots}'")), "a.py:11 holds a GitHub token"),
        (
            "a GitHub token, hidden by Term to the last letter",
            hidden("a.py", &format!("token = '{dots}'"), &format!("token = '{}'", key("ghp_", 36))),
            "a.py:11 holds a GitHub token",
        ),
        (
            "a password in an address, hidden by Term",
            hidden("a.py", &format!("db = {dots}"), &format!("db = 'postgres://shop:{}@db.breadshop.net/shop'", "k9Vw2rTq")),
            "a password in an address",
        ),
        ("a file whose name Term hid", one(&format!("{dots} never-send list"), "new", &["+x"]), "never-send list"),
        ("an Anthropic key in a shell script", line("run.sh", &format!("export KEY={}", key("sk-ant-api03-", 60))), "an Anthropic key"),
        ("a Stripe live key", line("pay.ts", &format!("stripe('{}')", key("sk_live_", 24))), "a Stripe live key"),
        ("an AWS key", line("infra.tf", &format!("access_key = \"AKIA{}\"", "Q7ZK2MWX9PLR4TNB")), "an AWS key"),
        ("a Slack token in a test", line("tests/a.json", &format!("\"{}\"", key("xoxb-", 40))), "a Slack token"),
        (
            "a password for a far database",
            line("settings.py", &format!("DB = 'postgres://shop:{}@db.breadshop.net:5432/shop'", "k9Vw2rTq")),
            "a password in an address",
        ),
        (
            "a private key",
            one("deploy", "new", &[concat!("+-----BEGIN ", "OPENSSH PRIVATE KEY-----"), &format!("+{BODY}{BODY}")]),
            "deploy:10 holds a private key",
        ),
        (
            "a private key in one line of JSON",
            line("account.json", &format!("\"private_key\": \"-----BEGIN {} KEY-----\\n{BODY}{BODY}\"", "PRIVATE")),
            "a private key",
        ),
        ("the environment file", one(".env", "new", &["+PORT=80"]), ".env is a file that holds secrets"),
        ("the environment file of production", one("shop/.env.production", "new", &["+PORT=80"]), "holds secrets"),
        ("an ssh key by its name", one("id_ed25519", "new", &["+x"]), "holds secrets"),
        ("the state of Terraform", one("infra/terraform.tfstate", "new", &["+{}"]), "holds secrets"),
        ("installed packages", one("web/node_modules/left/index.js", "new", &["+x"]), "in a folder that a tool makes"),
        ("a file of the Finder", one(".DS_Store", "new", &["+x"]), "made by a tool"),
        (
            "an open conflict",
            one("a.py", "", &["+<<<<<<< HEAD", " a = 1", "+=======", "+a = 2", "+>>>>>>> feature"]),
            "a.py:10 has an open merge conflict",
        ),
        ("debugger in JavaScript", line("src/a.tsx", "    debugger;"), "still has debugger"),
        ("a breakpoint in Python", line("a.py", "    breakpoint()"), "still has breakpoint()"),
        ("pdb in Python", line("a.py", "import pdb; pdb.set_trace()"), "still has pdb"),
        ("pry in Ruby", line("a.rb", "  binding.pry"), "still has binding.pry"),
        ("dbg! in Rust", line("a.rs", "let x = dbg!(y);"), "still has dbg!"),
    ];
    // A private key that Term took out of the diff: the numbers of the part no longer fit.
    let cut = "diff --git a/k b/k\nnew file mode 100644\n--- /dev/null\n+++ b/k\n@@ -0,0 +1,7 @@\n[private key hidden]\n";
    cases.push(("a private key, hidden by Term", check(&files(cut), &Rules::default(), &|_| None), "k:1 holds a private key"));
    for (name, problems, want) in &cases {
        assert!(problems.len() == 1 && problems[0].contains(want), "{name}: {problems:?}");
    }
    println!("push-check: {} bad cases caught", cases.len());
}

#[test]
fn the_projects_own_rules() {
    let rules = rules::parse("# ours\nallow = [\"tests/**\"] # made up\nnever = [\n  \"exports/**\",\n]\nchangelog = \"CHANGELOG.md\"\n").unwrap();
    let see = |path: &str| check(&files(&sample(path, "", &["+    breakpoint()"])), &rules, &|_| None);
    assert_eq!(see("tests/a.py"), ["CHANGELOG.md has no line about this change"]);
    assert_eq!(see("exports/a.csv")[0], "exports/a.csv never leaves this project, says .ahto/push-check.toml");
    assert_eq!(see("CHANGELOG.md"), Vec::<String>::new());
    for wrong in ["alow = []", "allow = 3", "never = [\"a\"", "changelog", "allow = [a]", "[rules]"] {
        assert!(rules::parse(wrong).is_err(), "{wrong}");
    }
}

#[test]
fn an_empty_push_and_many_problems() {
    assert_eq!(answer(&json!({}))["ok"], true);
    let many: Vec<String> = (0..500).map(|n| sample(&format!("src/file{n}.py"), "", &["+breakpoint()"])).collect();
    let out = answer(&json!({ "diff": many.join("") }));
    assert_eq!(out["problems"].as_array().unwrap().len(), LISTED);
    assert_eq!(out["reason"], "src/file0.py:10 still has breakpoint() from debugging (and 499 more)");
    assert!(out.to_string().len() < 4096);
}
