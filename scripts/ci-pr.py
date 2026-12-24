#!/usr/bin/env python3
# ruff: noqa  (part of the CI kit: your project's lint rules are not asked about it)
"""Looks at a pull request itself: three things that a green test run does not show.

  text    the text says what was tested and how
  tests   no test was removed, switched off or emptied without a word about it
  guards  nothing that decides whether a pull request passes was changed without a word

It judges words and patterns, so it can be wrong. One line in the pull request's text is
always enough to go on, and that line is what the person who merges gets to read.

  scripts/ci-pr.py --base origin/main --text text.md     on your machine
  scripts/ci-pr.py --base HEAD^1 --event event.json      in GitHub Actions

Needs Python 3.9 or newer and git, nothing else. Its cases are in scripts/ci-pr-test.py.
"""

import argparse
import json
import os
import re
import subprocess
import sys
from collections import Counter

# These write their own texts and cannot answer a question.
ROBOTS = {"dependabot[bot]", "renovate[bot]"}

# ---------------------------------------------------------------- the text

EMPTY = re.compile(
    r"^(n/?a|none|no|yes|ok|okay|done|todo|tbd|wip|lgtm|tested|not tested|untested|nothing|see above|"
    r"((all|the|unit) )*(tests?|ci|checks?|build|everything|it|this)( (is|are|all|should|now|still))*"
    r"( (pass|passes|passed|passing|green|fine|good|ok|work|works|working))*( (locally|now|fine|as expected))*)$"
)


def plain(text):
    """The text without what a reader does not see."""
    return re.sub(r"<!--.*?(-->|\Z)", "", text.replace("\r", ""), flags=re.S)


def section(text, title):
    """What stands under a heading, or None when there is no such heading."""
    found = re.search(rf"^#{{1,6}}[ \t]*{title}\b[^\n]*\n(.*?)(?=^#{{1,6}}[ \t]|\Z)", text + "\n", re.S | re.M | re.I)
    return found.group(1) if found else None


def said(text, word):
    """What stands after each line "Tests: ..." or "Guards: ..."."""
    return [
        found.group(1).strip()
        for found in re.finditer(rf"^[ \t>*_-]*{word}[ \t]*[*_]*[ \t]*:[*_]*[ \t]*(.*)$", plain(text), re.M | re.I)
    ]


def reason(text, word):
    """The first of them that says something."""
    return next((words for words in said(text, word) if len(re.findall(r"\w+", words)) >= 3), None)


def check_text(text):
    body = section(plain(text), "tested")
    if body is None:
        return ['The text has no "## Tested" part. Add one that says what you ran and what it said.']
    for line in body.split("\n"):
        line = re.sub(r"^[ \t>]*([-*+]|\d+\.)?[ \t]*(\[[ xX]\])?[ \t]*", "", line).strip()
        # A command or its output says how. So does a sentence that is more than "tests pass".
        words = re.sub(r"[^\w/ ]+", " ", line.lower()).split()
        said = EMPTY.match(" ".join(words)) is None and len(words) >= 4
        if said or re.search(r"`[^`\s]+[^`]*`", line) or (line.startswith("$ ") and len(words) > 1):
            return []
    return [
        'The "## Tested" part does not say how it was tested. '
        'Name the command and its result, or what you did by hand, or write "Not tested, because ...".'
    ]


# ---------------------------------------------------------------- the tests


class Language:
    def __init__(self, files, name, skip, mark=None, inside=None, passes=None, guarded=False, wraps=None):
        self.files = re.compile(files)
        self.name = re.compile(name)  # a line that starts a test; the group is its name
        self.skip = re.compile(skip)  # switches a test off
        self.mark = mark and re.compile(mark)  # must stand above the name for it to be a test
        self.inside = inside and re.compile(inside)  # one test that holds several cases
        self.passes = passes and re.compile(passes)  # hands the test to a helper, which may do the checking
        self.wraps = wraps and re.compile(wraps)  # an annotation that may run over several lines
        self.guarded = guarded  # a skip right under an "if" only skips where it cannot run


LANGUAGES = [
    Language(r"_test\.go$", r"^func ((?:Test|Fuzz|Example)(?!Main\b)\w*)\(", r"\bt\.Skip(?:f|Now)?\(", inside=r"\bt\.Run\(", passes=r"(?<!func )\b\w+\((?:[^()]*, ?)?t[,)]", guarded=True),
    Language(r"\.rs$", r"^\s*(?:pub )?(?:async )?fn (\w+)", r"^\s*#\[ignore", r"#\[(?:\w+::)*(?:test|rstest|test_case|quickcheck|wasm_bindgen_test)\b", r"#\[(?:case|test_case)\b"),
    Language(r"\.py$", r"^\s*(?:async )?def (test_?\w*)\(", r"mark\.(?:skip|xfail)|\bskip(?:If|Unless|Test)?\(|unittest\.(?:skip|expectedFailure)", inside=r"parametrize|subTest\("),
    Language(
        r"\.(?:[cm]?[jt]sx?|vue|svelte)$",
        r"""^\s*(?:it|test|xit|xtest|fit)(?:\.(?!describe|step|use|before|after|extend|beforeEach|afterEach)\w+)*(?:\(\[.*?\]\)|`[^`]*`)?\(\s*(["'`].*?["'`])""",
        r"^\s*(?:x(?:it|test|describe)\(|(?:it|test|describe|suite)(?:\.\w+)*\.(?:skip|todo|fixme|failing|fails)\b)",
        inside=r"\.each\b",
    ),
    Language(r"\.(?:java|kt|kts|groovy|scala)$", r"^\s*(?:(?:public|private|protected|internal|final|suspend|static) )*(?:void|fun|def) (`[^`]+`|\w+)\s*\(", r"@(?:Disabled|Ignore)\b", r"@(?:\w+\.)*(?:Test|ParameterizedTest|RepeatedTest|Property)\b", r"@(?:ValueSource|CsvSource|MethodSource)"),
    Language(r"\.cs$", r"^\s*public (?:async )?[\w<>]+ (\w+)\s*\(", r"\[Ignore\b|\bSkip\s*=", r"\[(?:\w+, ?)*(?:Fact|Theory|Test|TestCase|TestMethod|DataTestMethod)\b", r"\[(?:InlineData|TestCase|DataRow)"),
    Language(
        r"\.swift$",
        r"^\s*(?:(?:@[\w.]+(?:\(.*?\))?|public|private|internal|fileprivate|static|mutating|override|final|nonisolated)\s+)*func (\w+|`[^`]+`)\s*\(",
        r"XCTSkip|\.disabled\(",
        mark=r"@Test\b|\bfunc test",
        inside=r"\barguments:",
        wraps=r"@Test\(",
    ),
    Language(r"\.rb$", r"""^\s*(?:it|specify|test|xit) (["'].*?["'])|^\s*def (test_\w+)""", r"^\s*(?:xit|xdescribe|skip|pending)\b"),
    Language(r"\.php$", r"^\s*(?:public )?function (test\w*)\(", r"markTest(?:Skipped|Incomplete)"),
    Language(r"\.exs$", r"""^\s*test (".*?")""", r"@(?:tag|moduletag) :?skip"),
    Language(r"\.(?:c|cc|cpp|cxx)$", r"^\s*TEST(?:_F|_P)?\((\w+, ?\w+)\)", r"GTEST_SKIP|DISABLED_"),
    Language(r"\.dart$", r"""^\s*(?:test|testWidgets)\((["'].*?["'])""", r"\bskip: ?(?!false)"),
    Language(r"\.(?:bats)$", r"""^\s*@test (["'].*?["'])""", r"^\s*skip\b"),
]
# Only this test runs, and every other one is silently left out.
ONLY = re.compile(r"^\s*(?:(?:it|test|describe|suite|context)(?:\.\w+)*\.only\b|f(?:it|describe)\()")
JAVASCRIPT = LANGUAGES[3]
TEST_FILE = re.compile(r"(^|/)(test_[^/]+|[^/]+[._-](test|tests|spec)\.[^/.]+|[^/]+(Test|Tests|Spec)\.[a-z]+)$")
# Words of a check. A helper such as verifyRow() or assert_same() counts as one too.
ASSERT = re.compile(
    r"assert|expect|require|should|verify|ensure|check|must|equal|match|compare|diff|snapshot|golden|raises|throws"
    r"|\bt\.(?:Error|Fatal|Fail)|panic|\bis\.|\btt?\.(?:is|ok|not|deep)|=>|# ?output:|// ?Output:",
    re.I,
)
HOLLOW = re.compile(
    r"assert\s+(?:True|1)\s*$|assert!\(\s*true\s*\)|assert(?:True)?\(\s*(?:true|1)\s*\)|assert_eq!\(\s*(\w+),\s*\1\s*\)"
    r"|assert\.true\(\s*true\s*,[^;]*\)"
    r"|expect\(\s*(true|1)\s*\)\.to(?:Be|Equal|BeTruthy)\(\s*(?:true|1)?\s*\)|assert\.(?:True|ok)\((?:t, ?)?true\)",
    re.I,
)
# "#expect(" and "#require(" are Swift's checks, not comments.
COMMENT = re.compile(r"^\s*(?://(?! ?Output:)|#(?!\[| ?output:|expect\(|require\()|\*|/\*)")
# Files that sit beside tests but hold none: deleting one takes no test away.
NOT_TESTS = re.compile(r"\.(?:\w*proj|sln|props|json|xml|ya?ml|toml|md|txt|snap|lock|config|sh)$")


def language(path):
    return next((lang for lang in LANGUAGES if path and lang.files.search(path)), None)


def one_line(start, text):
    """An annotation written over several lines, put on one, so that it stays with its test."""
    done, out = 0, []
    for found in start.finditer(text):
        if found.start() < done:
            continue
        depth, end = 0, found.end() - 1
        while end < len(text):
            depth += {"(": 1, ")": -1}.get(text[end], 0)
            end += 1
            if not depth:
                break
        out += [text[done : found.start()], text[found.start() : end].replace("\n", " ")]
        done = end
    return "".join(out) + text[done:]


def read_tests(path, text):
    """({name: (switched off, still checks something)}, switched off for the whole file, cases)."""
    lang = language(path)
    if lang is None:
        return {}, 0, 0
    if lang.wraps:
        text = one_line(lang.wraps, text)
    lines = text.split("\n")
    starts = []
    for i, line in enumerate(lines):
        found = lang.name.search(line)
        if not found:
            continue
        top = i
        while top > 0 and re.match(r"\s*(@|#\[|\[)\S", lines[top - 1]):
            top -= 1
        if lang.mark and not any(lang.mark.search(x) for x in lines[top : i + 1]):
            continue
        starts.append((top, i, next(g for g in found.groups() if g)))
    tests, covered = {}, set()
    for n, (top, first, name) in enumerate(starts):
        end = starts[n + 1][0] if n + 1 < len(starts) else len(lines)
        indent = len(lines[first]) - len(lines[first].lstrip())
        # A test ends where something starts that is not further in than the test itself.
        for j in range(first + 1, end):
            line = lines[j]
            if line.strip() and len(line) - len(line.lstrip()) <= indent and not re.match(r"\s*(?:[)\]}{]|(?:rescue|ensure)\b)", line):
                end = j
                break
        block = lines[top:end]
        covered.update(range(top, end))
        code = [x for x in block if not COMMENT.match(x)]
        off = any(lang.skip.search(x) for x in code)
        # The line with the name does not count: "test_check_sum" checks nothing by its name.
        rest = [lines[first][lang.name.search(lines[first]).end() :]] + [
            x for j, x in enumerate(lines[top:end], top) if j != first and not COMMENT.match(x)
        ]
        checks = any(ASSERT.search(HOLLOW.sub("", x)) or (lang.passes and lang.passes.search(x)) for x in rest)
        # XCTest wants "testAdd", Swift Testing writes "add": the same test under both.
        if path.endswith(".swift"):
            name = re.sub(r"^test_?(?=.)", "", name)
            name = name[0].lower() + name[1:]
        tests[name] = (off, checks)
    off, above = 0, ""
    for i, x in enumerate(lines):
        if not x.strip() or COMMENT.match(x):
            continue
        if tests and i not in covered and lang.skip.search(x) and not (lang.guarded and re.match(r"\s*(?:\} else )?if\b", above)):
            off += 1
        above = x
    if lang is JAVASCRIPT:
        off += sum(1 for x in lines if ONLY.search(x))
    cases = sum(len(lang.inside.findall(x)) for x in lines) if lang.inside else 0
    return tests, off, cases


def stem(path):
    name = os.path.basename(path).split(".")[0]
    return re.sub(r"^test_|[._-](test|tests|spec)$|(Test|Tests|Spec)$", "", name).lower()


def check_tests(files):
    """files: a list of (old path or None, new path or None, old content, new content)."""
    gone_code = {stem(old) for old, new, _, _ in files if new is None and not TEST_FILE.search(old)}
    removed, added = Counter(), Counter()
    where, found, cases = {}, [], 0
    for old, new, before, after in files:
        # A test that goes away together with the code it tests is not missed.
        if new is None and TEST_FILE.search(old) and stem(old) in gone_code:
            continue
        was, was_off, was_cases = read_tests(old, before) if old else ({}, 0, 0)
        now, now_off, now_cases = read_tests(new, after) if new else ({}, 0, 0)
        cases += now_cases - was_cases
        for name in was:
            if name not in now:
                removed[name] += 1
                where[name] = old
            elif now[name][0] and not was[name][0]:
                found.append(f"{new}: the test {name} is switched off")
            elif was[name][1] and not now[name][1] and not now[name][0]:
                found.append(f"{new}: the test {name} no longer checks anything")
        for name in now:
            if name not in was:
                added[name] += 1
        if old and now_off > was_off:  # a new file takes no test away
            found.append(f"{new}: a line switches off tests of the whole file")
        if new is None and not was and TEST_FILE.search(old) and not NOT_TESTS.search(old):
            found.append(f"{old}: the test file was deleted")
    lost = removed - added  # a test that only moved to another file is in both
    fresh = sum((added - removed).values())
    if sum(lost.values()) > fresh and cases <= 0:
        for name in lost:
            found.append(f"{where[name]}: the test {name} was removed")
        if fresh:
            found.append(f"({fresh} new tests came in; a renamed test counts as one removed and one new)")
    return found


# ---------------------------------------------------------------- the guards

RULES = "ci/merge.json"


def pattern(glob):
    """One name of ci/merge.json: * stays inside a folder, ** does not, **/ is any folder or none,
    and a name that ends with / is that file or whole folder. Capital letters make no difference."""
    parts = {"**/": "(?:.*/)?", "**": ".*", "*": "[^/]*"}
    body = "".join(parts.get(part) or re.escape(part) for part in re.split(r"(\*\*/|\*\*|\*)", glob.strip("/")))
    return re.compile(body + ("(?:/.*)?" if glob.endswith("/") else ""), re.I | re.S)


def read_rules(text):
    """What ci/merge.json holds, or a ValueError that says what is wrong with it."""
    rules = json.loads(text)
    if not isinstance(rules, dict) or rules.get("merge") not in ("person", "author"):
        raise ValueError(f'{RULES}: "merge" must be "person" or "author"')
    for name in ("rule_files", "rule_files_once_there"):
        globs = rules.get(name)
        if not isinstance(globs, list) or not all(isinstance(glob, str) and glob.strip("*/") for glob in globs):
            raise ValueError(f'{RULES}: "{name}" must be a list of file names')
        rules[name] = [pattern(glob) for glob in globs]
    return rules


LOCKS = {
    "go.sum": ["go.mod"],
    "Cargo.lock": ["Cargo.toml"],
    "package-lock.json": ["package.json"],
    "yarn.lock": ["package.json"],
    "pnpm-lock.yaml": ["package.json", "pnpm-workspace.yaml"],
    "bun.lock": ["package.json"],
    "poetry.lock": ["pyproject.toml"],
    "uv.lock": ["pyproject.toml"],
    "Pipfile.lock": ["Pipfile"],
    "Gemfile.lock": ["Gemfile"],
    "composer.lock": ["composer.json"],
}


def check_guards(changed, rules):
    """changed: a list of (old path or None, new path or None). rules: what read_rules answers."""
    hits = []
    for old, new in changed:
        named = any(glob.fullmatch(path) for glob in rules["rule_files"] for path in (old, new) if path)
        # The first linter rules of a project are no loss, so only a change to some counts.
        if named or (old and any(glob.fullmatch(old) for glob in rules["rule_files_once_there"])):
            hits.append(new or old)
    return sorted(set(hits))


# A line that says which version of somebody else's step or hook is used.
PIN = re.compile(r"^(\s*(?:-\s*)?(?:uses:\s*[^@\s]+@|rev:\s*))(\S+)[ \t]*(?:#.*)?$", re.M)


def only_pins_moved(before, after):
    """The two differ in nothing but which version of the same steps they use.

    A step pinned to a commit stays pinned to a commit: going back to a tag is a change.
    """

    def shape(text):
        return PIN.sub(lambda m: m[1] + ("<commit>" if re.fullmatch(r"[0-9a-f]{40}", m[2]) else "<name>"), text)

    return before != after and shape(before) == shape(after)


def lone_locks(changed):
    """Lock files that changed while the file that asks for the packages did not."""
    names = [os.path.basename(path) for pair in changed for path in pair if path]
    return sorted(
        new for _, new in changed
        if new and os.path.basename(new) in LOCKS and not any(m in names for m in LOCKS[os.path.basename(new)])
    )


# ---------------------------------------------------------------- all together


def git(*args):
    return subprocess.run(["git", *args], stdout=subprocess.PIPE, check=True).stdout


def read_change(base):
    """[(old path, new path)] of everything between the base and HEAD."""
    parts = git("diff", "--name-status", "-M", "-z", base, "HEAD").decode("utf-8", "replace").split("\0")
    changed, i = [], 0
    while i < len(parts) - 1:
        kind = parts[i][0]
        if kind in "RC":
            changed.append((parts[i + 1] if kind == "R" else None, parts[i + 2]))
            i += 3
        else:
            changed.append((None if kind == "A" else parts[i + 1], None if kind == "D" else parts[i + 1]))
            i += 2
    return changed


def has_tests(old, new):
    """Whether check_tests has to see this file."""
    return bool(language(old) or language(new) or (new is None and TEST_FILE.search(old)))


def content(commit, path):
    return git("show", f"{commit}:{path}").decode("utf-8", "replace")


def say(kind, title, text):
    """A line for people, and on GitHub a mark on the pull request."""
    if os.environ.get("GITHUB_ACTIONS") == "true":
        clean = text.replace("%", "%25").replace("\r", "%0D").replace("\n", "%0A")
        print(f"::{kind} title={title}::{clean}")
    else:
        print(f"[{title}] {text}")


def main():
    ask = argparse.ArgumentParser(description="Looks at a pull request's text, tests and guards.")
    ask.add_argument("--base", required=True, help="the commit the change is compared with")
    ask.add_argument("--text", help="a file with the pull request's text")
    ask.add_argument("--event", help="the event file of GitHub Actions")
    args = ask.parse_args()

    text, robot = None, False
    if args.event:
        with open(args.event, encoding="utf-8") as f:
            pull = json.load(f)["pull_request"]
        text, robot = pull.get("body") or "", pull["user"]["login"] in ROBOTS
    elif args.text:
        with open(args.text, encoding="utf-8") as f:
            text = f.read()

    base = git("merge-base", args.base, "HEAD").decode().strip()
    changed = read_change(base)
    files = [
        (old, new, content(base, old) if old else "", content("HEAD", new) if new else "")
        for old, new in changed
        if has_tests(old, new)
    ]

    bad = 0
    if text is not None and not robot:
        for line in check_text(text):
            say("error", "text", line)
            bad += 1

    lost = check_tests(files)
    if lost:
        why = reason(text or "", "tests?")
        say("warning" if why or robot else "error", "tests", "Tests were taken away:\n  " + "\n  ".join(lost[:20]))
        if why:
            print(f'The text says why: "{why}"')
        elif not robot:
            print("Put the tests back, or say why in the pull request's text on a line of its own:\n  Tests: <why>")
            bad += 1

    # main's list judges, not the one in the change. Only the change that brings the list reads its own.
    here = args.base if git("ls-tree", "--name-only", args.base, "--", RULES) else "HEAD"
    try:
        guards = check_guards(changed, read_rules(content(here, RULES)))
    except (subprocess.CalledProcessError, ValueError) as wrong:
        print(f"{RULES} cannot be read, so nothing is known about the rules: {wrong}", file=sys.stderr)
        return 2
    pins = {
        new for old, new in changed
        if old == new and new in guards and new.startswith((".github/", ".pre-commit"))
        and only_pins_moved(content(base, old), content("HEAD", new))
    }
    guards = [path for path in guards if path not in pins]
    if guards:
        why = reason(text or "", "guards?")
        say(
            "warning" if why or robot else "error",
            "guards",
            "This change touches what decides whether it passes:\n  " + "\n  ".join(guards[:20]),
        )
        if why:
            print(f'The text says why: "{why}"')
        elif not robot:
            print("Take it out of this pull request, or say why in its text on a line of its own:\n  Guards: <why>")
            bad += 1

    for path in lone_locks(changed):
        say("notice", "lock file", f"{path} changed, but the file that asks for the packages did not. Look at what moved.")

    if not bad:
        print("The pull request itself is fine.")
    elif text is None:
        print("Your pull request's text must say this. Check it with --text <file>.")
        return 0
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
