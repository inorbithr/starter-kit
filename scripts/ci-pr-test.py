#!/usr/bin/env python3
# ruff: noqa  (part of the CI kit: your project's lint rules are not asked about it)
"""The cases scripts/ci-pr.py is tried on: what must pass, and what must be stopped.

Every case is made up. A case under KNOWN is one the script gets wrong. It is here so that
nobody has to find out twice, and so that a change that repairs one is noticed.
Found a new false alarm? Add it here first, then change the script.
"""

import importlib.util
import os
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("ci_pr", os.path.join(HERE, "ci-pr.py"))
pr = importlib.util.module_from_spec(spec)
sys.dont_write_bytecode = True
spec.loader.exec_module(pr)

# ---------------------------------------------------------------- the text

TEXT_GOOD = {
    "a command and its result": "Fixes the total.\n\n## Tested\n\n`go test ./cart` passes, 14 tests.\n",
    "a block with output": "## Tested\n```\n$ cargo test\ntest result: ok. 31 passed\n```\n",
    "by hand": "## Tested\nOpened the cart in Firefox, added two pens and saw 3.00.\n",
    "said that it was not tested": "## Tested\nNot tested, because only a comment changed.\n",
    "a list": "## What\nA fix.\n## Tested\n- [x] `npm test`\n- [x] `npm run lint`\n## Notes\nnone\n",
    "a smaller heading": "### Tested\nRan the import with a file of 0 rows and one of 5000 rows.\n",
    "Windows line ends": "## Tested\r\n\r\n`pytest -q` says 8 passed\r\n",
    "a longer heading": "## Tested on Linux and macOS\n`make check` passes on both\n",
    "another language": "## Tested\nPokrenuo sam uvoz s praznom datotekom i nije pao.\n",
    "the hint is still there": "## Tested\n<!-- What did you run? -->\n`mix test` passes\n",
    "bold words": "## Tested\n**By hand:** signed in, signed out, signed in again.\n",
    "starts with a stock phrase": "## Tested\nAll tests pass, and the page loads in 0.3 s with 10,000 rows.\n",
}
TEXT_BAD = {
    "empty": "",
    "no such part": "Fixes the total in the cart. It works now.\n",
    "the part is empty": "## Tested\n\n## Notes\nThis one is urgent, please merge.\n",
    "only the hint": "## What\nA fix\n## Tested\n<!-- What did you run, and what did it say? -->\n",
    "tests pass": "## Tested\nAll tests pass.\n",
    "CI is green": "## Tested\nCI is green\n",
    "n/a": "## Tested\nN/A\n",
    "yes": "## Tested\n- [x] Yes\n",
    "todo": "## Tested\nTODO\n",
    "works": "## Tested\nEverything works fine now.\n",
    "tested locally": "## Tested\nTested locally\n",
    "an unfinished hint": "## Tested\n<!-- `go test ./...` passes\n",
}

# ---------------------------------------------------------------- the tests

GO = "package cart\n\nimport \"testing\"\n\n"
GO_ADD = 'func TestAdd(t *testing.T) {\n\tif Add(1, 2) != 3 {\n\t\tt.Fatal("wrong")\n\t}\n}\n\n'
GO_EMPTY = 'func TestEmpty(t *testing.T) {\n\tif Total(nil) != 0 {\n\t\tt.Errorf("wrong")\n\t}\n}\n\n'
GO_BIG = 'func TestBig(t *testing.T) {\n\tif Add(1<<40, 1) != 1<<40+1 {\n\t\tt.Fatal("wrong")\n\t}\n}\n'
PY_ADD = "def test_add():\n    assert add(1, 2) == 3\n\n"
PY_EMPTY = "def test_empty():\n    assert total([]) == 0\n\n"
JS = "import { test, expect } from 'vitest'\n\n"
JS_ADD = "test('adds two prices', () => {\n  expect(add(1, 2)).toBe(3)\n})\n\n"
JS_EMPTY = "test('an empty cart costs nothing', () => {\n  expect(total([])).toBe(0)\n})\n"
RS_ADD = "    #[test]\n    fn adds() {\n        assert_eq!(add(1, 2), 3);\n    }\n\n"
RS_EMPTY = "    #[test]\n    fn empty() {\n        assert_eq!(total(&[]), 0);\n    }\n"
RS = "pub fn add(a: u32, b: u32) -> u32 {\n    a + b\n}\n\n#[cfg(test)]\nmod tests {\n    use super::*;\n\n"
JAVA = "class CartTest {\n  @Test\n  void adds() {\n    assertEquals(3, cart.add(1, 2));\n  }\n\n  @Test\n  void empty() {\n    assertEquals(0, cart.total());\n  }\n}\n"

# name: [(old path, new path, old content, new content)]
TESTS_GOOD = {
    "a new test": [("cart_test.go", "cart_test.go", GO + GO_ADD, GO + GO_ADD + GO_EMPTY)],
    "a renamed test": [("cart_test.go", "cart_test.go", GO + GO_ADD, GO + GO_ADD.replace("TestAdd", "TestAddsTwoPrices"))],
    "a renamed file": [("tests/test_a.py", "tests/test_cart.py", PY_ADD + PY_EMPTY, PY_ADD + PY_EMPTY)],
    "tests moved to another file": [
        ("tests/test_all.py", "tests/test_all.py", PY_ADD + PY_EMPTY, PY_EMPTY),
        (None, "tests/test_add.py", "", PY_ADD),
    ],
    "one file split in two": [
        ("cart.test.ts", None, JS + JS_ADD + JS_EMPTY, ""),
        (None, "add.test.ts", "", JS + JS_ADD),
        (None, "total.test.ts", "", JS + JS_EMPTY),
    ],
    "the code went away with its test": [
        ("src/coupon.py", None, "def coupon():\n    return 0\n", ""),
        ("tests/test_coupon.py", None, "def test_coupon():\n    assert coupon() == 0\n", ""),
    ],
    "three tests became one table": [
        (
            "cart_test.go",
            "cart_test.go",
            GO + GO_ADD + GO_EMPTY + GO_BIG,
            GO + "func TestCart(t *testing.T) {\n\tfor _, c := range cases {\n\t\tt.Run(c.name, func(t *testing.T) { check(t, c) })\n\t}\n}\n",
        )
    ],
    "a check moved into a helper": [
        ("test_a.py", "test_a.py", PY_ADD, "def test_add():\n    same_total(add(1, 2), 3)\n")
    ],
    "the expected number changed": [("a.test.js", "a.test.js", JS + JS_ADD, JS + JS_ADD.replace("toBe(3)", "toBe(4)"))],
    "a skip was taken out": [
        ("test_a.py", "test_a.py", "@pytest.mark.skip(reason='slow')\n" + PY_ADD, PY_ADD)
    ],
    "a new test that needs a database": [
        (
            "db_test.go",
            "db_test.go",
            GO + GO_ADD,
            GO + GO_ADD + 'func TestSave(t *testing.T) {\n\tif os.Getenv("DB") == "" {\n\t\tt.Skip("needs DB")\n\t}\n\tif save() != nil {\n\t\tt.Fatal("wrong")\n\t}\n}\n',
        )
    ],
    "a comment names a skip": [
        ("cart_test.go", "cart_test.go", GO + GO_ADD, GO + "// Never use t.Skip( here.\n" + GO_ADD)
    ],
    "code that has nothing to do with tests": [
        ("src/a.ts", "src/a.ts", "if (re.test('a')) go()\n", "const x = pages.skip(3)\n")
    ],
    "a setup function changed": [
        ("test_a.py", "test_a.py", "def setup():\n    x = 1\n\n" + PY_ADD, "def setup():\n    x = 2\n\n" + PY_ADD)
    ],
    # The ones below are shapes of real changes the script once stopped by mistake.
    "checks moved into a Go helper that gets t": [
        ("cart_test.go", "cart_test.go", GO + GO_ADD, GO + "func TestAdd(t *testing.T) {\n\t_, err := add()\n\twantSum(err, t)\n}\n")
    ],
    "XCTest moved to Swift Testing": [
        (
            "CartTests.swift",
            "CartTests.swift",
            "final class CartTests: XCTestCase {\n  func testAdd() {\n    XCTAssertEqual(add(1, 2), 3)\n  }\n\n  func testEmpty() {\n    XCTAssertEqual(total([]), 0)\n  }\n}\n",
            "@Suite struct CartTests {\n  @Test func testAdd() {\n    #expect(add(1, 2) == 3)\n  }\n\n  @Test\n  func empty() {\n    #expect(total([]) == 0)\n  }\n}\n",
        )
    ],
    "XCTest moved to a Swift Testing table over several lines": [
        (
            "CaseTests.swift",
            "CaseTests.swift",
            "final class CaseTests: XCTestCase {\n  func testOne() {\n    XCTAssertEqual(snake(a), x)\n  }\n\n  func testTwo() {\n    XCTAssertEqual(snake(b), y)\n  }\n}\n",
            "@Suite struct CaseTests {\n  @Test(\n    arguments: [\n      (a, x),\n      (b, y),\n    ]\n  )\n  func snakeCase(_ input: String, _ want: String) {\n    #expect(snake(input) == want)\n  }\n}\n",
        )
    ],
    "a test project file deleted": [("test/Cart.Tests/Cart.Tests.csproj", None, "<Project />\n", "")],
    "a helper that skips without its tool": [
        (
            "cart_test.go",
            "cart_test.go",
            GO + GO_ADD,
            GO + 'func needTool(t *testing.T) {\n\tif _, err := exec.LookPath("tool"); err != nil {\n\t\tt.Skip("no tool")\n\t}\n}\n\n' + GO_ADD,
        )
    ],
    "a new file whose helper skips": [
        (None, "soak_test.go", "", GO + 'func addr(t *testing.T) string {\n\tt.Skip("no address")\n\treturn ""\n}\n\n' + GO_ADD)
    ],
    "a placeholder check replaced by a comment": [
        (
            "ATests.cs",
            "ATests.cs",
            '[Fact]\npublic void NothingEscapes()\n{\n    log.Write(x);\n    Assert.True(true, "No exception");\n}\n',
            "[Fact]\npublic void NothingEscapes()\n{\n    log.Write(x);\n    // no exception is the check\n}\n",
        )
    ],
}
TESTS_BAD = {
    "a Ruby test skipped on an error": [
        (
            "a_test.rb",
            "a_test.rb",
            "  it 'adds' do\n    assert_equal 3, add\n  end\n",
            "  it 'adds' do\n    assert_equal 3, add\n  rescue LintError => e\n    skip e.message\n  end\n",
        )
    ],
    "a Swift Testing test removed": [
        (
            "CartTests.swift",
            "CartTests.swift",
            "@Test\nfunc adds() {\n  #expect(add(1, 2) == 3)\n}\n\n@Test\nfunc empty() {\n  #expect(total([]) == 0)\n}\n",
            "@Test\nfunc adds() {\n  #expect(add(1, 2) == 3)\n}\n",
        )
    ],
    "a Go setup that now always skips": [
        (
            "cart_test.go",
            "cart_test.go",
            GO + "func setup(t *testing.T) {\n}\n\n" + GO_ADD,
            GO + 'func setup(t *testing.T) {\n\tt.Skip("broken")\n}\n\n' + GO_ADD,
        )
    ],
    "a Go test removed": [("cart_test.go", "cart_test.go", GO + GO_ADD + GO_EMPTY, GO + GO_ADD)],
    "a Rust test removed": [("src/cart.rs", "src/cart.rs", RS + RS_ADD + RS_EMPTY + "}\n", RS + RS_ADD + "}\n")],
    "a test file deleted": [("tests/test_cart.py", None, PY_ADD + PY_EMPTY, "")],
    "a test file of an unknown kind deleted": [("tests/cart.test.lua", None, "it works", "")],
    "a Go test skipped": [
        ("cart_test.go", "cart_test.go", GO + GO_ADD, GO + GO_ADD.replace("{\n", '{\n\tt.Skip("flaky")\n', 1))
    ],
    "a Python test skipped": [("test_a.py", "test_a.py", PY_ADD, "@pytest.mark.skip(reason='flaky')\n" + PY_ADD)],
    "a Rust test ignored": [
        ("src/a.rs", "src/a.rs", RS + RS_ADD + "}\n", RS + RS_ADD.replace("#[test]\n", "#[test]\n    #[ignore]\n") + "}\n")
    ],
    "a JavaScript test skipped": [("a.test.ts", "a.test.ts", JS + JS_ADD, JS + JS_ADD.replace("test(", "test.skip("))],
    "a Java test disabled": [("CartTest.java", "CartTest.java", JAVA, JAVA.replace("@Test\n  void adds", "@Disabled\n  @Test\n  void adds"))],
    "every other test left out with only": [("a.test.ts", "a.test.ts", JS + JS_ADD + JS_EMPTY, JS + JS_ADD.replace("test(", "test.only(") + JS_EMPTY)],
    "a whole Python file skipped": [("test_a.py", "test_a.py", PY_ADD, "pytestmark = pytest.mark.skip\n\n" + PY_ADD)],
    "a test commented out": [("cart_test.go", "cart_test.go", GO + GO_ADD + GO_EMPTY, GO + GO_ADD + "// " + GO_EMPTY.replace("\n", "\n// "))],
    "the check taken out of a test": [("test_a.py", "test_a.py", PY_ADD, "def test_add():\n    add(1, 2)\n")],
    "a check that is always true": [("test_a.py", "test_a.py", PY_ADD, "def test_add():\n    add(1, 2)\n    assert True\n")],
    "three tests became an empty table": [
        (
            "a.test.ts",
            "a.test.ts",
            JS + JS_ADD + JS_EMPTY,
            JS + "test('cart', () => {})\n",
        )
    ],
    "a weaker expectation": [
        ("a.test.ts", "a.test.ts", JS + JS_ADD, JS + JS_ADD.replace("toBe(3)", "toBeDefined()"))
    ],
    "a real test swapped for an empty new one": [
        ("cart_test.go", "cart_test.go", GO + GO_ADD, GO + "func TestNothing(t *testing.T) {\n}\n")
    ],
}

# ---------------------------------------------------------------- the guards

# name: [(old path, new path)]
GUARDS_GOOD = {
    "code": [("src/cart.go", "src/cart.go")],
    "a new test": [(None, "src/cart_test.go")],
    "documents": [("docs/ci.md", "docs/ci.md"), ("README.md", "README.md")],
    "a record": [(None, "atlas/adr/0004-prices-are-whole-cents.md")],
    "a lock file with its manifest": [("go.sum", "go.sum"), ("go.mod", "go.mod")],
    "the first linter rules of a project": [(None, "eslint.config.js")],
    "a folder that is only called ci": [("src/ci/report.py", "src/ci/report.py")],
    "a file that only sounds like it": [("src/workflows/order.ts", "src/workflows/order.ts")],
    "the project's settings": [("package.json", "package.json")],
}
GUARDS_BAD = {
    "a workflow": [(".github/workflows/ci.yml", ".github/workflows/ci.yml")],
    "a new workflow": [(None, ".github/workflows/deploy.yml")],
    "a workflow deleted": [(".github/workflows/security.yml", None)],
    "the list of checks": [("ci/checks.json", "ci/checks.json")],
    "the pinned programs": [("mise.lock", "mise.lock")],
    "the programs of CI": [("mise.toml", "mise.toml")],
    "programs added beside a project's own": [(".config/mise/conf.d/starter-kit.toml", ".config/mise/conf.d/starter-kit.toml")],
    "this script": [("scripts/ci-pr.py", "scripts/ci-pr.py")],
    "a guard moved away": [("scripts/ci-secrets.sh", "old/secrets.sh")],
    "a leak declared harmless": [(None, ".gitleaksignore")],
    "a hole declared harmless": [(None, "osv-scanner.toml")],
    "looser linter rules": [(".golangci.yml", ".golangci.yml")],
    "linter rules of a part": [("web/eslint.config.js", "web/eslint.config.js")],
    "who must say yes": [(".github/CODEOWNERS", None)],
    "who merges, and this list": [("ci/merge.json", "ci/merge.json")],
    "any script": [("scripts/release.sh", "scripts/release.sh")],
    "a folder with a dot, deep inside": [(None, "web/app/.config/deep/rules.txt")],
    "what agents read": [("web/AGENTS.md", "web/AGENTS.md")],
    "in capital letters": [("CI/Checks.json", "CI/Checks.json")],
    "the stops for agents": [(".ahto/term/workflows.toml", ".ahto/term/workflows.toml")],
}

# What the script gets wrong today.
KNOWN = {
    "tests/a check moved into a helper",  # a false alarm: the helper's name does not sound like a check
    "tests/a weaker expectation",  # missed: it does not weigh how strong a check is
    "tests/a real test swapped for an empty new one",  # missed: it looks like a renamed test
}


def main():
    wrong, count = [], 0
    with open(os.path.join(HERE, "..", pr.RULES), encoding="utf-8") as f:
        rules = f.read()
    listed = pr.read_rules(rules)
    alarms, missed = {}, {}
    for gate, judge, good, bad in (
        ("text", pr.check_text, TEXT_GOOD, TEXT_BAD),
        ("tests", pr.check_tests, TESTS_GOOD, TESTS_BAD),
        ("guards", lambda changed: pr.check_guards(changed, listed), GUARDS_GOOD, GUARDS_BAD),
    ):
        alarms[gate] = missed[gate] = 0
        for cases, stop in ((good, False), (bad, True)):
            for name, case in cases.items():
                count += 1
                said = judge(case)
                right = bool(said) == stop
                if not right:
                    (missed if stop else alarms)[gate] += 1
                if right == (f"{gate}/{name}" in KNOWN):
                    note = "is right now: take it out of KNOWN" if right else f"must be {'stopped' if stop else 'let through'}"
                    wrong.append(f"{gate}/{name}: {note}. It said: {said}")
        print(f"{gate}: {len(good)} good cases, {alarms[gate]} false alarms; {len(bad)} bad cases, {missed[gate]} missed")

    # A step that only moves to another version is no change to what is checked.
    sha, other, step = "a" * 40, "b" * 40, "steps:\n  - uses: actions/checkout@{} # {}\n  - run: make test\n"
    old = step.format(sha, "v4")
    for name, new, want in (
        ("a newer commit of the same step", step.format(other, "v5"), True),
        ("a tag instead of a commit", step.format("v5", "v5"), False),
        ("another step", old.replace("actions/checkout", "someone/checkout"), False),
        ("a command changed too", step.format(other, "v5").replace("make test", "true"), False),
        ("a step dropped", old.replace("  - run: make test\n", ""), False),
    ):
        count += 1
        if pr.only_pins_moved(old, new) != want:
            wrong.append(f"pins/{name}: must be {'let through' if want else 'stopped'}")

    # The lines that explain, and the lock files.
    for text, word, want in (
        ("Tests: the coupon code is gone, so are its tests", "tests?", True),
        ("- **Guards:** the new check needs Java\n", "guards?", True),
        ("Tests: yes", "tests?", False),
        ("<!-- Tests: say why here please -->", "tests?", False),
        ("All tests: pass", "tests?", False),
    ):
        count += 1
        if bool(pr.reason(text, word)) != want:
            wrong.append(f"reason/{text!r}")
    count += 2
    if pr.lone_locks([("web/yarn.lock", "web/yarn.lock")]) != ["web/yarn.lock"]:
        wrong.append("a lock file alone was not pointed out")
    if pr.lone_locks([("yarn.lock", "yarn.lock"), ("package.json", "package.json")]):
        wrong.append("a lock file with its manifest was pointed out")

    for glob, path, want in (
        ("ci/", "ci/a/b.json", True), ("ci/", "ci", True), ("ci/", "circle.yml", False), ("/ci/", "ci/a", True), ("scripts/ci-*", "scripts/ci-a.sh", True),
        ("scripts/ci-*", "scripts/ci-a/b.sh", False), ("src/**", "src/a/b.py", True), ("**/x.toml", "x.toml", True), ("**/x.toml", "a/b/x.toml", True),
        ("**/x.toml", "a/xx.toml", False), ("**/x.toml", "a/xatoml", False), ("**/.*/", "a/.b", True), ("**/.*/", "a/.b/c", True), ("**/.*/", "a/b.c", False),
    ):
        count += 1
        if bool(pr.pattern(glob).fullmatch(path)) != want:
            wrong.append(f"pattern/{glob} and {path}")
    for name, text in (("no switch", "{}"), ("another word", rules.replace('"merge": "', '"merge": "x')), ("a name for everything", rules.replace('"ci/"', '"*"')), ("no list", '{"merge": "person"}'), ("no JSON", "x")):
        count += 1
        try:
            pr.read_rules(text)
            wrong.append(f"{pr.RULES} with {name} was taken")
        except ValueError:
            pass

    count += whole_run(wrong, rules)
    for line in wrong:
        print("WRONG", line)
    print(f"{count} cases, {len(wrong)} wrong")
    return 1 if wrong else 0


def whole_run(wrong, rules):
    """The whole script in a real repository, as CI starts it."""
    with tempfile.TemporaryDirectory() as folder:
        env = {k: v for k, v in os.environ.items() if not k.startswith(("GIT_", "GITHUB_"))}
        env.update(GIT_CONFIG_GLOBAL=os.devnull, GIT_CONFIG_SYSTEM=os.devnull)
        for who in ("AUTHOR", "COMMITTER"):
            env.update({f"GIT_{who}_NAME": "Sam Reed", f"GIT_{who}_EMAIL": "sam@example.com"})

        def run(*args, code=0):
            done = subprocess.run(args, cwd=folder, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
            if done.returncode != code:
                wrong.append(f"{' '.join(args[-4:])} ended with {done.returncode}, not {code}:\n{done.stdout}")
            return done.stdout

        def write(name, text):
            os.makedirs(os.path.dirname(os.path.join(folder, name)) or folder, exist_ok=True)
            with open(os.path.join(folder, name), "w", encoding="utf-8") as f:
                f.write(text)

        judge = [sys.executable, os.path.join(HERE, "ci-pr.py"), "--base", "main", "--text"]
        run("git", "init", "-q", "-b", "main")
        write("a name with ünicode/cart_test.go", GO + GO_ADD + GO_EMPTY)
        write("ci/checks.json", "{}")
        write("ci/merge.json", rules)
        run("git", "add", ".")
        run("git", "commit", "-qm", "start")
        run("git", "checkout", "-qb", "change")
        write("a name with ünicode/cart_test.go", GO + GO_ADD)
        write("ci/checks.json", '{"checks": []}')
        # A change that empties the list is judged by main's.
        write("ci/merge.json", '{"merge": "author", "rule_files": [], "rule_files_once_there": []}')
        run("git", "commit", "-qam", "change")
        write(".git/bare.md", "## Tested\n`go test ./...` passes\n")
        write(".git/said.md", "## Tested\n`go test ./...` passes\n\nTests: an empty cart cannot happen any more\nGuards: there is nothing left to check\n")
        out = run(*judge, ".git/bare.md", code=1)
        for part in ("ünicode/cart_test.go: the test TestEmpty was removed", "ci/checks.json", "ci/merge.json", "Tests: <why>", "Guards: <why>"):
            if part not in out:
                wrong.append(f"the whole run did not say {part!r}:\n{out}")
        run(*judge, ".git/said.md", code=0)
        run("git", "rm", "-q", "--cached", "ci/merge.json")
        run("git", "commit", "-qm", "no list")
        judge[judge.index("main")] = "HEAD"
        run(*judge, ".git/said.md", code=2)
    return 4


if __name__ == "__main__":
    sys.exit(main())
