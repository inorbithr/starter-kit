#!/usr/bin/env python3
# ruff: noqa  (part of the CI kit: your project's lint rules are not asked about it)
"""Who may let a pull request into main, and which ones main has broken.

  scripts/ci-merge.py rules <number> <head commit>    in .github/workflows/merge.yml
  scripts/ci-merge.py conflicts                       in .github/workflows/conflicts.yml

rules lets an ordinary change through. It holds these until an owner says yes to the exact commit:
one by somebody who may not push here, one that changes a file on the list of ci/merge.json, one
that takes tests away, and one whose text has a line "Tests:" or "Guards:", because such a line
says that a check changed. The yes is a comment on the pull request, never edited afterwards, by
somebody whom CODEOWNERS names for .github/, with this line:

  gate: yes <the full head commit>

The label "hold" stops any pull request, with a yes too, until somebody takes the label away.
Two open pull requests with the same head commit share one result on GitHub, so the label and the
lines of the other one count here too. An owner's yes counts only where it was written.

conflicts puts the label "conflict" and one comment on a pull request that no longer merges, and
takes the label away once it does.

Both run main's copy of this file. What they know of a pull request comes from GitHub's API as
text: nothing of it is checked out or run. After ahto's scripts/gate-files.sh (Apache 2.0).

Ends with 0 when all is well, 1 when a pull request is held, 2 when it cannot tell. Needs Python
3.9 or newer and gh with GH_TOKEN and GH_REPO. Its cases are in scripts/ci-merge-test.py.
"""

import importlib.util
import json
import os
import re
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor
from urllib.parse import quote

HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
spec = importlib.util.spec_from_file_location("ci_pr", os.path.join(HERE, "ci-pr.py"))
pr = importlib.util.module_from_spec(spec)
spec.loader.exec_module(pr)

# A list of rule files without one of these would protect nothing, so it is refused.
KEYSTONES = [pr.RULES, "ci/checks.json", "scripts/ci-merge.py", "scripts/ci-pr.py", ".github/workflows/any.yml", ".github/CODEOWNERS"]
HOLD = "hold"
# GitHub lists no more files than this, whatever the change holds.
MOST_LISTED = 3000
# Reading a file is a question to GitHub, and a job may ask 1000 in an hour.
MOST_FILES = 200


class CannotTell(Exception):
    pass


class GitHub:
    """The API of one repository, through gh."""

    def __init__(self, repo):
        self.repo = repo

    def ask(self, *args, data=None):
        more = [] if data is None else ["--input", "-"]
        done = subprocess.run(
            ["gh", "api", *args, *more], input=None if data is None else json.dumps(data).encode(), capture_output=True
        )
        if done.returncode:
            raise CannotTell(done.stderr.decode("utf-8", "replace").strip() or f"gh ended with {done.returncode}")
        return done.stdout

    def path(self, path):
        return f"repos/{self.repo}/{path}"

    def get(self, path):
        return json.loads(self.ask(self.path(path)))

    def pages(self, path):
        return [one for page in json.loads(self.ask("--paginate", "--slurp", self.path(path))) for one in page]

    def text(self, path):
        return self.ask("-H", "Accept: application/vnd.github.raw+json", self.path(path)).decode("utf-8", "replace")

    def send(self, method, path, data=None):
        self.ask("--method", method, self.path(path), data=data)

    def query(self, text, **values):
        return json.loads(self.ask("graphql", data={"query": text, "variables": values}))["data"]


# ---------------------------------------------------------------- who has to say yes


def owners(root):
    """Whom CODEOWNERS names for .github/. As on GitHub, the first such file and its last fitting line count."""
    for name in (".github/CODEOWNERS", "CODEOWNERS", "docs/CODEOWNERS"):
        if os.path.exists(os.path.join(root, name)):
            break
    else:
        return []
    people = []
    with open(os.path.join(root, name), encoding="utf-8") as f:
        for line in f:
            words = line.split("#")[0].split()
            if words and words[0] in ("*", "/.github/", ".github/", "/.github", ".github", "/.github/**", "/.github/*"):
                # A team or an address cannot be compared with who wrote a comment.
                people = [word[1:] for word in words[1:] if word.startswith("@") and "/" not in word]
    return people


def stranger(hub, pull):
    """Why this pull request is not by one of us, or None."""
    who = pull["user"] or {"login": "ghost", "type": "User"}
    if who["type"] != "User":
        return f"{who['login']} is a program"
    if (pull["head"]["repo"] or {}).get("full_name") != pull["base"]["repo"]["full_name"]:
        return "it comes from a fork"
    try:
        may = hub.get(f"collaborators/{quote(who['login'])}/permission")["permission"]
    except CannotTell as wrong:
        if "HTTP 404" not in str(wrong):
            raise
        may = "none"
    return None if may in ("admin", "write") else f"{who['login']} may not push here"


def changes(files):
    """GitHub's list of files as [(old path or None, new path or None)]."""
    return [
        (
            f.get("previous_filename") if f["status"] == "renamed" else None if f["status"] in ("added", "copied") else f["filename"],
            None if f["status"] == "removed" else f["filename"],
        )
        for f in files
    ]


def lost_tests(hub, pull, files):
    """The tests this change takes away, as scripts/ci-pr.py sees them."""
    # A file that only moved lost nothing.
    moved = [f["status"] == "renamed" and not f["changes"] for f in files]
    look = [pair for pair, same in zip(changes(files), moved) if not same and pr.has_tests(*pair)]
    if not look:
        return []
    if len(look) > MOST_FILES:
        return [f"{len(look)} files may hold tests, more than this check reads"]
    head = pull["head"]["sha"]
    base = hub.get(f"compare/{pull['base']['sha']}...{head}?per_page=1")["merge_base_commit"]["sha"]

    def read(at):
        commit, path = at
        return hub.text(f"contents/{quote(path)}?ref={commit}") if path else ""

    with ThreadPoolExecutor(8) as pool:
        before = pool.map(read, [(base, old) for old, _ in look])
        after = pool.map(read, [(head, new) for _, new in look])
        return pr.check_tests([(old, new, a, b) for (old, new), a, b in zip(look, before, after)])


def look(hub, number, head):
    """What can change while the commit stays: this pull request, and of every open one with the
    same head commit the "Tests:" and "Guards:" lines and the label. {number: ...}

    GitHub's list of a commit's pull requests leaves out those from forks, so all open ones are read.
    """
    pull = hub.get(f"pulls/{number}")
    same = {p["number"]: p for p in open_pulls(hub, "number headRefOid body") if p["headRefOid"] == head}
    same[int(number)] = {"body": pull["body"], "labels": {"nodes": pull["labels"]}}
    lines = {n: [word for word in ("Tests", "Guards") if pr.said(p["body"] or "", word.lower() + "?")] for n, p in same.items()}
    held = sorted(n for n, p in same.items() if HOLD in [label["name"].lower() for label in p["labels"]["nodes"]])
    return pull, {n: words[0] for n, words in sorted(lines.items()) if words}, held


def said_yes(hub, number, head, people):
    """The owner whose comment has the line for this commit, or None."""
    people = [name.lower() for name in people]
    for comment in hub.pages(f"issues/{number}/comments?per_page=100"):
        who = (comment["user"] or {}).get("login", "")
        lines = [line.strip() for line in (comment["body"] or "").splitlines()]
        if who.lower() in people and comment["created_at"] == comment["updated_at"] and f"gate: yes {head}" in lines:
            return who
    return None


def rules(hub, number, head, root):
    if not re.fullmatch(r"[0-9]+", number) or not re.fullmatch(r"[0-9a-f]{40}", head):
        raise CannotTell("this needs the number of a pull request and its full head commit")
    try:
        with open(os.path.join(root, pr.RULES), encoding="utf-8") as f:
            listed = pr.read_rules(f.read())
    except (OSError, ValueError) as wrong:
        raise CannotTell(f"main's list of rule files cannot be read: {wrong}")
    for name in KEYSTONES:
        if not pr.check_guards([(name, name)], {**listed, "rule_files_once_there": []}):
            raise CannotTell(f"{pr.RULES} on main does not hold {name}, so it protects nothing")

    pull, lines, held = look(hub, number, head)
    main = pull["base"]["repo"]["default_branch"]
    if pull["base"]["ref"] != main:
        raise CannotTell(f"this pull request does not go to {main}. The check runs again when that changes")
    files = hub.pages(f"pulls/{number}/files?per_page=100")

    why = []
    outside = stranger(hub, pull)
    if outside:
        why.append(f"it is not by somebody who may push here: {outside}. Its tests were not read")
    if len(files) != pull["changed_files"] or len(files) >= MOST_LISTED:
        why.append(f"GitHub lists {len(files)} of its {pull['changed_files']} files, so nobody looked at the others")
    touched = pr.check_guards(changes(files), listed)
    if touched:
        why.append("it changes the rules:\n    " + "\n    ".join(touched[:50]) + ("\n    and more" if touched[50:] else ""))
    # A stranger's is held anyway, and reading many files would use up the requests of everybody.
    lost = [] if outside else lost_tests(hub, pull, files)
    if lost:
        why.append("it takes tests away:\n    " + "\n    ".join(lost[:20]))
    for n, word in lines.items():
        whose = "its text" if n == int(number) else f"the text of #{n}, which has the same commit,"
        why.append(f'{whose} has a line "{word}:", so a check changed')
    # What was read above belongs to this commit and these texts only if they are still the same.
    now, lines_now, held = look(hub, number, head)
    if pull["head"]["sha"] != head or now["head"]["sha"] != head:
        raise CannotTell(f"the head is now {now['head']['sha']}, not {head}. The run for that commit decides")
    if lines_now != lines:
        raise CannotTell("a text was changed while this looked. The run for that edit decides")

    if held:
        after = "Without the label this looks again by itself."
        if held != [int(number)]:
            after = "These have the same commit and so the same result. Without the label, or once the other one is closed, run this job again."
        pr.say("error", "rules", f'Somebody holds {" and ".join(f"#{n}" for n in held)} with the label "{HOLD}". {after}')
        return 1
    if not why:
        last = "GitHub merges it when the author has asked for that and every required check is green"
        pr.say("notice", "rules", "An ordinary change. " + (last if listed["merge"] == "author" else "A person merges it") + ".")
        return 0
    reasons = "  " + "\n  ".join(why)
    people = owners(root)
    who = said_yes(hub, number, head, people)
    if who:
        pr.say("notice", "rules", f"{who} said yes to {head}, although:\n{reasons}")
        return 0
    ask = "Nobody can say yes yet: name a person for .github/ in .github/CODEOWNERS on main."
    if people:
        again = f"gh run rerun {os.environ.get('GITHUB_RUN_ID', '<this run>')} --failed"
        ask = f"{' or '.join(people)} writes this line into a comment there:\n  gate: yes {head}\nThen run this job again: {again}"
    pr.say("error", "rules", f"This waits for an owner's yes, because:\n{reasons}\n{ask}")
    return 1


# ---------------------------------------------------------------- what main has broken

LABEL = "conflict"
MARK = "<!-- starter-kit: conflict -->"
ME = "github-actions[bot]"
BROKEN = MARK + """
`{base}` has changed the same lines as this pull request, so GitHub cannot merge it. To repair it, on this branch:

```sh
git fetch origin && git merge "origin/{base}"
```

This comment and the label `conflict` follow by themselves."""
REPAIRED = MARK + "\nRepaired: this pull request can be merged into `{base}` again."

OPEN = """query($owner: String!, $name: String!, $after: String) {
  repository(owner: $owner, name: $name) {
    pullRequests(states: OPEN, first: 50, after: $after) {
      pageInfo { hasNextPage endCursor }
      nodes { FIELDS labels(first: 100) { nodes { name } } }
    }
  }
}"""


def open_pulls(hub, fields):
    """Every open pull request, those from forks too, with these fields and its labels."""
    owner, name = hub.repo.split("/")
    pulls, after = [], None
    while True:
        page = hub.query(OPEN.replace("FIELDS", fields), owner=owner, name=name, after=after)["repository"]["pullRequests"]
        pulls += page["nodes"]
        if not page["pageInfo"]["hasNextPage"]:
            return pulls
        after = page["pageInfo"]["endCursor"]


def tell(hub, pull, broken):
    """Writes the one comment, or changes it. Nobody else's comment is taken for it."""
    number, text = pull["number"], (BROKEN if broken else REPAIRED).format(base=pull["baseRefName"])
    for comment in hub.pages(f"issues/{number}/comments?per_page=100"):
        if (comment["user"] or {}).get("login") == ME and (comment["body"] or "").startswith(MARK):
            if comment["body"] != text:
                hub.send("PATCH", f"issues/comments/{comment['id']}", {"body": text})
            return
    if broken:
        hub.send("POST", f"issues/{number}/comments", {"body": text})


def mark(hub, pull):
    """Brings one pull request's label and comment to where they belong. The label comes last, so
    that a run which stopped in between is finished by the next one."""
    number, broken = pull["number"], pull["mergeable"] == "CONFLICTING"
    if broken == (LABEL in [label["name"] for label in pull["labels"]["nodes"]]):
        return
    tell(hub, pull, broken)
    if broken:
        try:
            hub.send("POST", "labels", {"name": LABEL, "color": "d93f0b", "description": "main has changed the same lines"})
        except CannotTell:
            pass  # It is there already. If not, the next line says so.
        hub.send("POST", f"issues/{number}/labels", {"labels": [LABEL]})
    else:
        hub.send("DELETE", f"issues/{number}/labels/{LABEL}")
    print(f"#{number}: {'main has broken it' if broken else 'repaired'}")


def conflicts(hub, wait=time.sleep):
    done, failed = set(), 0
    # GitHub works out what still merges only when asked, and says UNKNOWN until then.
    for pause in (0, 5, 10, 20, 40):
        wait(pause)
        unknown = []
        for pull in open_pulls(hub, "number mergeable baseRefName"):
            if pull["number"] in done:
                continue
            if pull["mergeable"] == "UNKNOWN":
                unknown.append(f"#{pull['number']}")
                continue
            done.add(pull["number"])
            try:
                mark(hub, pull)
            except CannotTell as wrong:
                pr.say("error", "conflicts", f"#{pull['number']}: {wrong}")
                failed = 2
        if not unknown:
            break
    else:
        pr.say("notice", "conflicts", f"GitHub does not know yet about {', '.join(unknown)}. The next run looks again.")
    print(f"Looked at {len(done)} open pull requests.")
    return failed


def main(args):
    try:
        if len(args) == 3 and args[0] == "rules":
            return rules(GitHub(os.environ["GH_REPO"]), args[1], args[2], os.path.dirname(HERE))
        if args == ["conflicts"]:
            return conflicts(GitHub(os.environ["GH_REPO"]))
        print(__doc__, file=sys.stderr)
    except KeyError as wrong:
        pr.say("error", "merge", f"This cannot tell: {wrong} is missing")
    except (CannotTell, OSError, ValueError) as wrong:
        pr.say("error", "merge", f"This cannot tell: {wrong}")
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
