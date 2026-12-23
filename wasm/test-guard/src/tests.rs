//! Good cases must pass without a word, bad ones must be caught.

use super::*;
use tool::diff::sample;

fn one(path: &str, head: &str, lines: &[&str]) -> Vec<String> {
    check(&files(&sample(path, head, lines)))
}
fn two(a: (&str, &str, &[&str]), b: (&str, &str, &[&str])) -> Vec<String> {
    check(&files(&(sample(a.0, a.1, a.2) + &sample(b.0, b.1, b.2))))
}

#[test]
fn good_changes_pass() {
    let cases: Vec<(&str, Vec<String>)> = vec![
        ("a new test", one("tests/test_a.py", "", &["+def test_rye():", "+    assert price('rye') == 4"])),
        ("a check with a new value", one("tests/test_a.py", "", &["-    assert total == 3", "+    assert total == 4"])),
        ("a test with a new name", one("a.test.ts", "", &["-  it('adds', () => {", "+  it('adds two loaves', () => {"])),
        (
            "a test that moved to another file",
            two(
                ("a.test.ts", "deleted", &["-it('adds', () => {", "-  expect(a).toBe(1)", "-})"]),
                ("b.test.ts", "new", &["+it('adds', () => {", "+  expect(a).toBe(1)", "+})"]),
            ),
        ),
        (
            "a feature that went, with its test",
            two(
                ("src/fax.py", "deleted", &["-def fax():", "-    pass"]),
                ("tests/test_fax.py", "deleted", &["-def test_fax():", "-    assert fax()"]),
            ),
        ),
        ("a skip that was taken out", one("a.test.ts", "", &["-  it.skip('adds', () => {", "+  it('adds', () => {"])),
        ("a skip that moved", one("a.test.ts", "", &["-  it.skip('adds', () => {", " ", "+  it.skip('adds', () => {"])),
        (
            "skipped where the machine can not run it",
            one("a_test.go", "", &[" \tif runtime.GOOS == \"windows\" {", "+\t\tt.Skip(\"no sockets\")", " \t}"]),
        ),
        ("skipped without a database", one("tests/test_db.py", "", &["+    if not DATABASE:", "+        pytest.skip('no database')"])),
        ("a condition as a mark", one("tests/test_a.py", "", &["+@pytest.mark.skipif(sys.platform == 'win32', reason='no fork')"])),
        ("Playwright asks first", one("e2e/a.spec.ts", "", &["+  test.skip(browserName === 'webkit', 'no support')"])),
        ("JUnit asks first", one("src/test/java/ATest.java", "", &["+  @DisabledOnOs(OS.WINDOWS)"])),
        ("a comment about a skip", one("a.test.ts", "", &["+  // it.skip('adds') was here"])),
        ("a list function that is called skip", one("src/list.py", "", &["+    rows = query.skip(10).limit(5)"])),
        (
            "a repeated check that was put into a helper",
            one(
                "a.test.ts",
                "",
                &["-  expect(a.name).toBe('rye')", "-  expect(a.price).toBe(4)", "+  expectBread(a, 'rye', 4)", "+  expect(a.id).toBeTruthy()"],
            ),
        ),
        ("text in a document", one("docs/testing.md", "", &["+Do not write it.skip('x')."])),
        ("a step of CI that has nothing to do with tests", one(".github/workflows/ci.yml", "", &["+      - run: docker rm old || true"])),
        ("assert True as a part of a line", one("tests/test_a.py", "", &["+    assert True in flags"])),
        ("an old skip beside a new line", one("a.test.ts", "", &[" it.skip('adds', () => {", "+  const a = 1"])),
        (
            "a parametrized test instead of three",
            one(
                "tests/test_a.py",
                "",
                &[
                    "-def test_one():",
                    "-    assert f(1) == 1",
                    "-def test_two():",
                    "-    assert f(2) == 2",
                    "+@pytest.mark.parametrize('n', [1, 2])",
                    "+def test_same(n):",
                    "+    assert f(n) == n",
                ],
            ),
        ),
        (
            "three small tests that became one",
            one(
                "a.test.ts",
                "",
                &[
                    "-test('id', () => {",
                    "-  expect(a.id).toBe(1)",
                    "-test('name', () => {",
                    "-  expect(a.name).toBe('rye')",
                    "+  expect(a.id).toBe(1)",
                    "+  expect(a.name).toBe('rye')",
                ],
            ),
        ),
        (
            "a check that waits now",
            one("a.spec.ts", "", &["-  expect(await colour()).toBe('red')", "+  await expect.poll(() => colour()).toBe('red')"]),
        ),
        ("skipped where a package is not there", one("spec/a_spec.rb", "", &["+      rescue LoadError", "+        skip 'no yajl'"])),
        ("expected to fail on one platform", one("tests/test_a.py", "", &["+@pytest.mark.xfail(sys.platform == 'win32', reason='no fork')"])),
        (
            "checks of a setting that went",
            two(("src/print.rs", "", &["-    limit: u64,", "-    fn limit() {}"]), ("tests/print.rs", "", &["-    assert_eq!(limit(), 3);"])),
        ),
        (
            "a skip a few lines into an if",
            one(
                "a_test.go",
                "",
                &[" \tif file, err := os.Open(p); err == nil {", "+\t\tfile.Close()", "+\t\tt.Skip(\"the test may read everything\")"],
            ),
        ),
        ("Ruby asks at the end of the line", one("test/a_test.rb", "", &["+    skip 'no head' if ENV['rack'] == 'head'"])),
        ("a new job of CI that only informs", one(".github/workflows/nightly.yml", "new", &["+    continue-on-error: true"])),
    ];
    let wrong: Vec<_> = cases.iter().filter(|(_, p)| !p.is_empty()).collect();
    assert!(wrong.is_empty(), "{wrong:#?}");
    println!("test-guard: {} good cases passed", cases.len());
}

#[test]
fn bad_changes_are_caught() {
    let cases: Vec<(&str, Vec<String>, &str)> = vec![
        ("it.skip", one("a.test.ts", "", &["-  it('adds', () => {", "+  it.skip('adds', () => {"]), "a.test.ts:10 skips a test"),
        ("xit", one("spec/a.js", "", &["-  it('adds', () => {", "+  xit('adds', () => {"]), "skips a test"),
        ("it.only", one("a.test.ts", "", &["-  it('adds', () => {", "+  it.only('adds', () => {"]), "leaves the others out"),
        ("pytest skip", one("tests/test_a.py", "", &["+@pytest.mark.skip(reason='flaky')", " def test_a():"]), "tests/test_a.py:10 skips a test"),
        ("pytest xfail", one("tests/test_a.py", "", &["+@pytest.mark.xfail", " def test_a():"]), "skips a test"),
        ("pytest xfail with a reason", one("tests/test_a.py", "", &["+@pytest.mark.xfail(reason='later')", " def test_a():"]), "skips a test"),
        (
            "a check that was taken out beside code in Rust",
            one("src/lib.rs", "", &["     let total = add(1, 2);", "-    assert_eq!(total, 3);"]),
            "lost one check",
        ),
        ("t.Skip at the top of a test", one("a_test.go", "", &[" func TestA(t *testing.T) {", "+\tt.Skip(\"later\")"]), "skips a test"),
        ("#[ignore] in the source file", one("src/lib.rs", "", &["     #[test]", "+    #[ignore]", "     fn adds() {"]), "skips a test"),
        ("@Disabled", one("src/test/java/ATest.java", "", &["+  @Disabled", "   @Test"]), "skips a test"),
        ("Skip in a Fact", one("ShopTests.cs", "", &["-    [Fact]", "+    [Fact(Skip = \"broken\")]"]), "skips a test"),
        (
            "a check that was taken out",
            one("tests/test_a.py", "", &[" def test_a():", "     total = add(1, 2)", "-    assert total == 3"]),
            "lost one check",
        ),
        ("a check that is always true", one("a.test.ts", "", &["-  expect(total).toBe(3)", "+  expect(true).toBe(true)"]), "always true"),
        (
            "a test that is gone",
            one("tests/test_a.py", "", &["-def test_a():", "-    assert add(1, 2) == 3"]),
            "one test is gone, such as \"test_a\"",
        ),
        (
            "a file of tests that is gone",
            one("a.test.ts", "deleted", &["-it('adds', () => {", "-})", "-it('takes away', () => {", "-})"]),
            "2 tests are gone",
        ),
        (
            "a failing step of CI that may pass",
            one(".github/workflows/ci.yml", "", &["+        continue-on-error: true"]),
            "lets a failing step pass",
        ),
        (
            "tests that may fail in a script",
            one("package.json", "", &["-    \"test\": \"vitest run\"", "+    \"test\": \"vitest run || true\""]),
            "lets a failing step pass",
        ),
    ];
    for (name, problems, want) in &cases {
        assert!(problems.len() == 1 && problems[0].contains(want), "{name}: {problems:?}");
    }
    println!("test-guard: {} bad cases caught", cases.len());
}

#[test]
fn what_it_does_not_see() {
    // A weaker check, a test whose body returns early, and a test that goes in the same push as
    // some code. All need a reader.
    assert!(two(("src/a.py", "", &["-x = 1"]), ("tests/test_a.py", "", &["-def test_a():", "-    assert add(1, 2) == 3"])).is_empty());
    assert!(one("a.test.ts", "", &["-  expect(total).toBe(3)", "+  expect(total).toBeDefined()"]).is_empty());
    assert!(one("tests/test_a.py", "", &[" def test_a():", "+    return"]).is_empty());
}
