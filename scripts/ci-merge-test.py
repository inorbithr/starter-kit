#!/usr/bin/env python3
# ruff: noqa  (part of the CI kit: your project's lint rules are not asked about it)
"""The cases scripts/ci-merge.py is tried on. Every pull request here is made up."""

import contextlib
import copy
import importlib.util
import io
import json
import os
import re
import stat
import subprocess
import sys
import tempfile
from urllib.parse import unquote

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.dont_write_bytecode = True
spec = importlib.util.spec_from_file_location("ci_merge", os.path.join(HERE, "ci-merge.py"))
merge = importlib.util.module_from_spec(spec)
spec.loader.exec_module(merge)

HEAD, OLD, BASE = "1" * 40, "2" * 40, "b" * 40
KEEP = "def test_add():\n    assert add(1, 2) == 3\n\n"
MORE = "def test_empty():\n    assert total([]) == 0\n\n"
wrong, count = [], 0


def check(name, right, said=""):
    global count
    count += 1
    if not right:
        wrong.append(f"{name}{': ' if said else ''}{said}")


class Fake(merge.GitHub):
    """GitHub, answering from memory. What is written is noted in self.sent."""

    def __init__(self):
        super().__init__("sam/shop")
        here = {"full_name": "sam/shop", "default_branch": "main"}
        self.pull = {
            "number": 7,
            "user": {"login": "robin", "type": "User"},
            "body": "## Tested\n`make test` passes\n",
            "labels": [],
            "head": {"sha": HEAD, "ref": "x", "repo": here},
            "base": {"sha": BASE, "ref": "main", "repo": here},
            "changed_files": 0,
        }
        self.may = {"sam": "admin", "robin": "write", "kim": "read"}
        self.files, self.texts, self.comments, self.moves = [], {}, {}, []
        self.open, self.labels, self.sent, self.fails = [], {}, [], ()
        self.twins, self.asked = [], 0

    def twin(self, body="", labels=(), head=HEAD):
        """Another open pull request, here or from a fork."""
        self.twins.append({"number": 8 + len(self.twins), "headRefOid": head, "body": body, "labels": {"nodes": [{"name": n} for n in labels]}})
        return self

    def change(self, path, before=None, after=None, old=None):
        status = "renamed" if old else "added" if before is None else "removed" if after is None else "modified"
        self.files.append({"filename": path, "status": status, "changes": int(before != after), **({"previous_filename": old} if old else {})})
        self.texts[(BASE, old or path)], self.texts[(HEAD, path)] = before, after
        self.pull["changed_files"] = len(self.files)
        return self

    def says(self, text):
        self.pull["body"] = text
        return self

    def comment(self, who, body, edited=False, number=7):
        times = {"created_at": "2026-12-24T10:00:00Z", "updated_at": "2026-12-24T10:05:00Z" if edited else "2026-12-24T10:00:00Z"}
        found = self.comments.setdefault(number, [])
        found.append({"id": number * 100 + len(found), "user": who and {"login": who}, "body": body, **times})
        return self

    def ask(self, *args, data=None):
        method = args[args.index("--method") + 1] if "--method" in args else "GET"
        path = args[-1].removeprefix("repos/sam/shop/")
        for part in self.fails:
            if part in f"{method} {path}":
                raise merge.CannotTell("gh: Server Error (HTTP 500)")
        self.asked += 1
        if path == "graphql" and "headRefOid" in data["query"]:
            own = {"number": 7, "headRefOid": self.pull["head"]["sha"], "body": self.pull["body"], "labels": {"nodes": self.pull["labels"]}}
            found = {"pageInfo": {"hasNextPage": False, "endCursor": None}, "nodes": [own, *self.twins]}
            return json.dumps({"data": {"repository": {"pullRequests": found}}}).encode()
        if path == "graphql":
            at = int(data["variables"]["after"] or 0)
            pulls = self.open[0]
            page = [{**p, "labels": {"nodes": [{"name": n} for n in self.labels.get(p["number"], [])]}} for p in pulls[at:at + 2]]
            more = at + 2 < len(pulls)
            if not more:
                self.open.pop(0)
            found = {"pageInfo": {"hasNextPage": more, "endCursor": str(at + 2)}, "nodes": page}
            return json.dumps({"data": {"repository": {"pullRequests": found}}}).encode()
        if method != "GET":
            return self.write(method, path, data)
        if path == "pulls/7":
            answer = json.dumps(self.pull).encode()
            if self.moves:
                self.moves.pop(0)(self.pull)
            return answer
        if path.startswith("pulls/7/files"):
            return json.dumps([self.files[:1], self.files[1:]]).encode()
        if found := re.fullmatch(r"issues/(\d+)/comments\?.*", path):
            return json.dumps([self.comments.get(int(found[1]), [])]).encode()
        if found := re.fullmatch(r"collaborators/(.+)/permission", path):
            if unquote(found[1]) not in self.may:
                raise merge.CannotTell("gh: Not Found (HTTP 404)")
            return json.dumps({"permission": self.may[unquote(found[1])]}).encode()
        if path.startswith("compare/"):
            return json.dumps({"merge_base_commit": {"sha": BASE}}).encode()
        if found := re.fullmatch(r"contents/(.+)\?ref=(\w+)", path):
            return self.texts[(found[2], unquote(found[1]))].encode()
        raise AssertionError(f"nobody should ask for {path}")

    def write(self, method, path, data):
        self.sent.append(f"{method} {path}")
        if path == "labels" and self.labels:
            raise merge.CannotTell("gh: Validation Failed (HTTP 422)")
        if found := re.fullmatch(r"issues/(\d+)/comments", path):
            self.comment(merge.ME, data["body"], number=int(found[1]))
        elif found := re.fullmatch(r"issues/comments/(\d+)", path):
            next(c for all in self.comments.values() for c in all if c["id"] == int(found[1]))["body"] = data["body"]
        elif found := re.fullmatch(r"issues/(\d+)/labels", path):
            self.labels.setdefault(int(found[1]), []).extend(data["labels"])
        elif found := re.fullmatch(r"issues/(\d+)/labels/(.+)", path):
            self.labels[int(found[1])].remove(found[2])
        return b""


def project(folder, owners="* @Sam\n", switch="author", drop=None):
    """The files of main that the judge reads, with the list of this project."""
    with open(os.path.join(ROOT, "ci/merge.json"), encoding="utf-8") as f:
        listed = json.load(f)
    listed["merge"] = switch
    listed["rule_files"] = [name for name in listed["rule_files"] if name != drop]
    for name, text in (("ci/merge.json", json.dumps(listed)), (".github/CODEOWNERS", owners)):
        if text is not None:
            os.makedirs(os.path.join(folder, os.path.dirname(name)), exist_ok=True)
            with open(os.path.join(folder, name), "w", encoding="utf-8") as f:
                f.write(text)
    return folder


def judge(name, hub, want, words="", head=HEAD, **main):
    """want: 0 it may be merged, 1 it is held, 2 it cannot tell."""
    with tempfile.TemporaryDirectory() as folder, contextlib.redirect_stdout(io.StringIO()) as said:
        try:
            got = merge.rules(hub, "7", head, project(folder, **main))
        except merge.CannotTell as why:
            got = 2
            print(why)
    check(name, got == want and words in said.getvalue() and not hub.sent, f"{got}, not {want} with {words!r}. It said: {said.getvalue()}")


def plain():
    return Fake().change("src/cart.py", "a", "b")


def held():
    return Fake().change("ci/checks.json", "a", "b")


YES = f"gate: yes {HEAD}"


def cases_kinds():
    judge("an ordinary change", plain(), 0, "GitHub merges it")
    judge("an ordinary change, the switch is off", plain(), 0, "A person merges it", switch="person")
    for name in (
        "ci/merge.json", "ci/checks.json", "scripts/ci-merge.py", "scripts/ci-merge-test.py", "scripts/ci-pr.py", "scripts/release.sh",
        ".github/workflows/ci.yml", ".github/workflows/merge.yml", ".github/workflows/conflicts.yml", ".github/dependabot.yml",
        ".github/CODEOWNERS", "CODEOWNERS", "docs/CODEOWNERS", "AGENTS.md", "agents.md", "web/AGENTS.override.md", "CLAUDE.md", "web/claude.local.md",
        ".mcp.json", ".gitignore", "web/app/.config/deep/rules.txt", "atlas/prd/.gitkeep", "atlas/README.md", "atlas/templates/adr.md", ".ahto/term/workflows.toml", ".ahto/term/types/reviewer.toml",
        ".ahto/term/skills/before-you-push/SKILL.md", ".ahto/term/tools/test-guard/tool.wasm", ".AHTO/term/workflows.toml", "CI/checks.json",
        "mise.toml", "mise.local.toml", "mise.lock", "web/mise.toml", ".tool-versions", "rust-toolchain.toml", "wasm/rust-toolchain.toml", "eslint.config.js",
    ):
        judge(f"changed: {name}", plain().change(name, "a", "b"), 1, name)
    judge("a rule file, and the switch is off", held(), 1, "ci/checks.json", switch="person")
    judge("a new workflow", Fake().change(".github/workflows/quick.yml", None, "a"), 1, "it changes the rules")
    judge("a rule file deleted", Fake().change("ci/checks.json", "a", None), 1, "ci/checks.json")
    judge("a rule file moved away", Fake().change("docs/old.md", "a", "a", old=".github/workflows/ci.yml"), 1, "docs/old.md")
    judge("a file that becomes a rule file", Fake().change("web/AGENTS.md", "a", "a", old="docs/old.md"), 1, "web/AGENTS.md")
    judge("a file in place of a rule folder", Fake().change("ci", None, "a"), 1, "it changes the rules")
    judge("a rule file beside a name with a line break", Fake().change("docs/a\n.md", "a", "b").change("ci/checks.json", "a", "b"), 1)
    for name in ("eslint.config.js", "src/ci/report.py", "docs/ci.md", "docs/agents.md/x.md", "atlas/adr/0004-prices.md", "src/miser.py", "src/promise.toml"):
        judge(f"no rule: {name}", Fake().change(name, None, "a"), 1 if name.startswith("docs/agents") else 0)
    for who in ("kim", "noor"):
        hub = plain()
        hub.pull["user"]["login"] = who
        judge(f"a stranger, {who}", hub, 1, f"{who} may not push here")
    hub = plain()
    hub.pull["user"] = {"login": "dependabot[bot]", "type": "Bot"}
    judge("a program", hub, 1, "dependabot[bot] is a program")
    for name, there in (("one of us, from a fork", {"full_name": "robin/shop"}), ("a fork that is gone", None)):
        hub = plain()
        hub.pull["head"]["repo"] = there
        judge(name, hub, 1, "it comes from a fork")
    hub = plain()
    hub.pull["user"] = None
    judge("an account that is gone", hub, 1, "ghost")


def cases_weaker():
    judge("a test removed", Fake().change("tests/test_cart.py", KEEP + MORE, KEEP), 1, "the test test_empty was removed")
    judge("a test file removed", Fake().change("tests/test ünï.py", KEEP, None), 1, "it takes tests away")
    judge("a test added", Fake().change("tests/test_cart.py", KEEP, KEEP + MORE), 0)
    judge("tests moved", Fake().change("tests/test_a.py", KEEP + MORE, KEEP).change("tests/test_b.py", None, MORE), 0)
    judge("a test file that only moved", Fake().change("tests/test_b.py", KEEP, KEEP, old="tests/test_a.py"), 0)
    hub = Fake()
    for i in range(merge.MOST_FILES + 1):
        hub.change(f"tests/test_{i}.py", KEEP, KEEP + MORE)
    judge("more test files than it reads", hub, 1, "more than this check reads")

    for text in ("Guards: the check is slow", "Tests: they moved", "guards: x", "- **Tests:** one went", "All good.\r\nGuard: a new one\r\n", "Tests:"):
        judge(f"the text says {text!r}", plain().says(text), 1, "so a check changed")
    for text in (None, "", "<!--\nTests: why\nGuards: why\n-->\n## Tested\n`make` passes", "It tests: nothing", "The guards: two of them", "## Tests\nran them"):
        judge(f"the text says {text!r}, which is no such line", plain().says(text), 0)
    judge("a text that would like to be a command", plain().says("$(touch /tmp/x) `id` ::set-output name=x::y\nGuards: $(id)"), 1)
    # The line comes with a later edit: first green, then held, although the commit is the same.
    hub = plain()
    judge("before the edit", hub, 0)
    judge("the line came with an edit", hub.says("Guards: the check is slow"), 1)
    judge("and the owner's yes", hub.comment("sam", YES), 0, "sam said yes")
    hub = plain()
    hub.moves = [lambda pull: pull.update(body="Guards: the check is slow")]
    judge("an edit while it reads", hub, 2, "a text was changed")


def cases_hold():
    hub = plain()
    judge("green before the label", hub, 0)
    hub.pull["labels"] = [{"name": "bug"}, {"name": "Hold"}]
    judge("held after green", hub, 1, 'the label "hold"')
    judge("held, and the owner's yes does not open it", hub.comment("sam", YES), 1, 'the label "hold"')
    hub.pull["labels"] = [{"name": "bug"}, {"name": "on hold"}]
    judge("the label taken away", hub, 0)
    hub = held()
    hub.pull["labels"] = [{"name": "hold"}]
    judge("hold taken away from a rule change", hub, 1, 'the label "hold"')
    hub.pull["labels"] = []
    judge("which still needs its yes", hub, 1, "waits for an owner's yes")
    hub = plain()
    hub.moves = [lambda pull: pull.update(labels=[{"name": "hold"}])]
    judge("the label comes while it reads", hub, 1, 'the label "hold"')


def cases_same_commit():
    """Two open pull requests with one head commit share one result on GitHub."""
    judge("another one with the same commit", plain().twin("## Tested\n`make` passes"), 0)
    judge("hold on the other one", plain().twin(labels=["hold"]), 1, "Somebody holds #8")
    judge("hold on the other one, and the owner's yes here", plain().twin(labels=["hold"]).comment("sam", YES), 1, "Somebody holds #8")
    judge("a line on the other one", plain().twin("Guards: the check is slow"), 1, 'the text of #8, which has the same commit, has a line "Guards:"')
    judge("a line on the third", plain().twin().twin("Tests: they moved"), 1, "the text of #9")
    judge("a line on the other one, and the owner's yes here", plain().twin("Guards: x").comment("sam", YES), 0, "sam said yes")
    judge("a line on the other one, and the yes there", plain().twin("Guards: x").comment("sam", YES, number=8), 1)
    judge("hold on one with another commit", plain().twin("Guards: x", labels=["hold"], head=OLD), 0)
    hub = plain().twin("Guards: x", labels=["hold"])
    judge("the other one is open", hub, 1)
    hub.twins.clear()  # GitHub lists only open ones.
    judge("the other one is closed", hub, 0)
    hub = plain()
    hub.moves = [lambda pull: hub.twin(labels=["hold"])]
    judge("the other one is held while it reads", hub, 1, "Somebody holds #8")
    hub = plain().twin()
    hub.moves = [lambda pull: None, lambda pull: hub.twins[0].update(body="Guards: x")]
    judge("the other one gets a line while it reads", hub, 2, "a text was changed")
    hub = plain()
    hub.fails = ("graphql",)
    judge("GitHub does not say which are open", hub, 2, "HTTP 500")


def cases_yes():
    judge("the owner's yes", held().comment("sam", f"Looks right.\r\n{YES}\r\n"), 0, "sam said yes")
    judge("a yes to an older commit", held().comment("sam", f"gate: yes {OLD}"), 1)
    judge("the line in a sentence", held().comment("sam", f"do not write {YES} yet"), 1)
    judge("the line in a quotation", held().comment("sam", f"> {YES}"), 1)
    judge("a short commit", held().comment("sam", YES[:22]), 1)
    judge("a comment that was edited", held().comment("sam", YES, edited=True), 1)
    judge("the author's own yes", held().comment("robin", YES), 1)
    judge("a name that only ends like the owner's", held().comment("xsam", YES), 1)
    judge("a comment of a deleted account", held().comment(None, YES).comment("sam", None), 1)
    hub = plain().comment("sam", YES)
    hub.pull["head"]["repo"] = {"full_name": "kim/shop"}
    judge("the owner's yes to a stranger", hub, 0, "it comes from a fork")
    judge("CODEOWNERS: the last fitting line counts", held().comment("sam", YES), 1, owners="* @sam\n/.github/ @robin # us\n")
    judge("CODEOWNERS: a line about other files", held().comment("sam", YES), 0, owners="* @sam\n/docs/ @kim\n")
    judge("CODEOWNERS: only a team", held().comment("sam", YES), 1, "Nobody can say yes yet", owners="* @shop/sam\n")
    judge("CODEOWNERS: none", held().comment("sam", YES), 1, "Nobody can say yes yet", owners=None)


def cases_unsure():
    """What it cannot see is never a pass."""
    hub = plain()
    hub.pull["changed_files"] = 3001
    judge("a list that is cut", hub, 1, "GitHub lists 1 of its 3001 files")
    hub = plain()
    hub.files *= merge.MOST_LISTED
    hub.pull["changed_files"] = merge.MOST_LISTED
    judge("a list as long as GitHub makes them", hub, 1, "GitHub lists 3000")
    judge("a list that is cut, and the owner's yes", hub.comment("sam", YES), 0, "sam said yes")
    judge("another head than asked about", plain(), 2, "the head is now", head=OLD)
    hub = plain()
    hub.moves = [lambda pull: pull["head"].update(sha=OLD)]
    judge("a push while it reads", hub, 2, "the head is now")
    hub = plain()
    hub.pull["base"]["ref"] = "other"
    judge("a pull request to another branch", hub, 2, "does not go to main")
    judge("a head that is no commit", Fake(), 2, head="main; true")
    for part in ("pulls/7", "files", "permission"):
        hub = plain()
        hub.fails = (part,)
        judge(f"GitHub does not answer: {part}", hub, 2, "HTTP 500")
    hub = Fake().change("tests/test_cart.py", KEEP, KEEP + MORE)
    hub.fails = ("contents",)
    judge("GitHub does not show a file", hub, 2, "HTTP 500")
    hub = held().comment("sam", YES)
    hub.fails = ("comments",)
    judge("GitHub does not show the comments", hub, 2, "HTTP 500")
    hub = Fake()
    for i in range(merge.MOST_FILES):
        hub.change(f"tests/test_{i}.py", KEEP + MORE, KEEP)
    hub.pull["head"]["repo"] = {"full_name": "kim/shop"}
    judge("a stranger with 200 test files", hub, 1, "Its tests were not read")
    check("and only a few questions to GitHub", hub.asked <= 6, hub.asked)
    judge("a list that lets itself go", plain(), 2, "does not hold ci/merge.json", drop="ci/")
    judge("a switch with another word", plain(), 2, '"merge" must be', switch="yes")


def cases_conflicts():
    def look(hub, *seen):
        """seen: what GitHub says at each look, as {number: mergeable}."""
        hub.open = [[{"number": n, "mergeable": m, "baseRefName": "main"} for n, m in one.items()] for one in seen]
        hub.sent = []
        with contextlib.redirect_stdout(io.StringIO()) as said:
            code = merge.conflicts(hub, lambda seconds: None)
        return code, said.getvalue()

    def mine(hub, number=7):
        return [c["body"] for c in hub.comments.get(number, []) if c["user"]["login"] == merge.ME]

    hub = Fake().comment("kim", merge.MARK + "\nnot by the workflow")
    look(hub, {7: "MERGEABLE"})
    check("a pull request that merges is left alone", not hub.sent, hub.sent)
    look(hub, {7: "CONFLICTING", 8: "MERGEABLE", 9: "MERGEABLE"})
    check("broken: the label", hub.labels == {7: ["conflict"]}, hub.labels)
    check("broken: one comment, and nobody else's is taken for it", len(mine(hub)) == 1 and "git merge" in mine(hub)[0], hub.comments)
    look(hub, {7: "CONFLICTING"})
    check("still broken: nothing is written again", not hub.sent, hub.sent)
    look(hub, {7: "MERGEABLE"})
    check("repaired: the label is gone", hub.labels == {7: []}, hub.labels)
    check("repaired: the same comment says so", len(mine(hub)) == 1 and "Repaired" in mine(hub)[0], hub.comments)
    look(hub, {7: "CONFLICTING"})
    check("broken again: the same comment, and the label", len(mine(hub)) == 1 and "git merge" in mine(hub)[0] and hub.labels[7] == ["conflict"], hub.sent)

    hub = Fake()
    look(hub, {7: "UNKNOWN", 8: "CONFLICTING"}, {7: "CONFLICTING", 8: "CONFLICTING"})
    check("asked again until GitHub knows", hub.labels == {7: ["conflict"], 8: ["conflict"]} and len(mine(hub, 8)) == 1, hub.sent)
    hub = Fake()
    code, said = look(hub, *[{7: "UNKNOWN"}] * 5)
    check("GitHub never knows: nothing is written, and it is said", code == 0 and not hub.sent and "#7" in said, said)
    hub = Fake()
    look(hub, {n: "CONFLICTING" for n in range(1, 6)})
    check("more than one page", sorted(hub.labels) == [1, 2, 3, 4, 5], hub.labels)
    hub = Fake()
    hub.fails = ("issues/7/comments",)
    code, said = look(hub, {7: "CONFLICTING", 8: "CONFLICTING"})
    check("one that cannot be written does not stop the others", code == 2 and hub.labels == {8: ["conflict"]}, said)
    hub = Fake()
    hub.fails = ("POST issues/7/labels",)
    look(hub, {7: "CONFLICTING"})
    hub.fails = ()
    look(hub, {7: "CONFLICTING"})
    check("a run that stopped before the label is finished by the next", len(mine(hub)) == 1 and hub.labels[7] == ["conflict"], hub.sent)


def cases_files():
    """The workflows themselves: what they may do, and that they run main's copy."""
    for name, rights in (("merge.yml", ["contents: read", "pull-requests: read"]), ("conflicts.yml", ["contents: read", "pull-requests: write"])):
        with open(os.path.join(ROOT, ".github/workflows", name), encoding="utf-8") as f:
            text = "\n".join(line.split(" #")[0].rstrip() for line in f if not line.lstrip().startswith("#"))
        check(f"{name}: no right but these", sorted(re.findall(r"^ +([\w-]+: (?:read|write))$", text, re.M)) == rights and "\npermissions: {}\n" in text)
        check(f"{name}: the one checkout is of main", text.count("uses:") == 1 and text.count("ref: ${{ github.event.repository.default_branch }}") == 1)
        runs = re.findall(r"^ +(?:- )?run: (.*)$", text, re.M)
        check(f"{name}: one command, and nothing is pasted into it", len(runs) == 1 and runs[0].startswith("python3 -I scripts/ci-merge.py ") and "${{" not in runs[0], runs)
        used = set(re.findall(r"github\.(?:event\.pull_request\.[\w.*]+|head_ref)", text))
        allowed = {f"github.event.pull_request.{part}" for part in ("number", "head.sha", "labels.*.name")}
        check(f"{name}: it reads no title, text or branch name", used <= allowed, used)
        if name == "merge.yml":
            types = re.search(r"types: \[(.*)\]", text)[1].split(", ")
            check("merge.yml: runs again when the commit, the text, the branch or a label changes", {"synchronize", "edited", "labeled", "unlabeled"} <= set(types), types)


def whole_run():
    """The script as the workflow starts it, with a stand-in for gh that answers from a file."""
    with tempfile.TemporaryDirectory() as folder:
        hub = held()
        nobody = {"data": {"repository": {"pullRequests": {"pageInfo": {"hasNextPage": False, "endCursor": None}, "nodes": []}}}}
        answers = {"graphql": nobody, "pulls/7": hub.pull, "pulls/7/files": [hub.files], "issues/7/comments": [[]], "collaborators/robin/permission": {"permission": "write"}}
        gh = os.path.join(folder, "gh")
        with open(gh, "w", encoding="utf-8") as f:
            f.write(
                f"#!{sys.executable}\nimport json, os, sys\n"
                "path = 'graphql' if 'graphql' in sys.argv else sys.argv[-1].split('?')[0].removeprefix('repos/sam/shop/')\n"
                "paged = path.endswith(('/files', '/comments'))\n"
                "assert sys.argv[1] == 'api' and paged == ('--slurp' in sys.argv and '--paginate' in sys.argv), sys.argv\n"
                "print(json.dumps(json.load(open(os.environ['ANSWERS']))[path]))\n"
            )
        os.chmod(gh, os.stat(gh).st_mode | stat.S_IXUSR)
        env = {**os.environ, "PATH": folder + os.pathsep + os.environ["PATH"], "GH_REPO": "sam/shop", "ANSWERS": os.path.join(folder, "answers"), "GITHUB_ACTIONS": "true", "GITHUB_RUN_ID": "42"}

        def run(*args, **more):
            with open(env["ANSWERS"], "w", encoding="utf-8") as f:
                json.dump(answers, f)
            return subprocess.run([sys.executable, "-I", os.path.join(HERE, "ci-merge.py"), *args], env={**env, **more}, capture_output=True, text=True)

        done = run("rules", "7", HEAD)
        check("the whole run: held, in one line that GitHub shows", done.returncode == 1 and done.stdout.startswith("::error title=rules::") and done.stdout.count("\n") == 1, done)
        # A project that has just copied this names nobody yet.
        owner = next(iter(merge.owners(ROOT)), None)
        if owner:
            check("the whole run: what to do", f"{YES}%0A" in done.stdout and "gh run rerun 42 --failed" in done.stdout, done.stdout)
            answers["issues/7/comments"] = [[{"user": {"login": owner}, "body": YES, "created_at": "a", "updated_at": "a"}]]
            done = run("rules", "7", HEAD)
            check("the whole run: the owner's yes", done.returncode == 0 and f"{owner} said yes" in done.stdout, done)
        del answers["pulls/7/files"]
        check("the whole run: gh fails", run("rules", "7", HEAD).returncode == 2)
        check("the whole run: no gh", run("rules", "7", HEAD, PATH=os.path.join(folder, "none")).returncode == 2)
        check("the whole run: no arguments", run().returncode == 2)


def main():
    for cases in (cases_kinds, cases_weaker, cases_hold, cases_same_commit, cases_yes, cases_unsure, cases_conflicts, cases_files, whole_run):
        cases()
    for line in wrong:
        print("WRONG", line)
    print(f"merge: {count} cases, {len(wrong)} wrong")
    return 1 if wrong else 0


if __name__ == "__main__":
    sys.exit(main())
