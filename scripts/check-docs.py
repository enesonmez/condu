#!/usr/bin/env python3
"""Keeps the documents to "every fact has one home" (CLAUDE.md), as far as a
script can: a link that leads nowhere, a number of tests or a size of the app
outside the documents that own it, a CLAUDE.md that has grown long again, and a
rule file that is never read because no file matches it. Whether two sentences
say the same thing it cannot tell; that stays with whoever writes them."""
import glob
import os
import re
import subprocess
import sys

os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))

# Every agent reads CLAUDE.md at the start of every session.
CLAUDE_LINES = 200
# Today's numbers are in docs/STATUS.md; the dated ones are history.
NUMBERS_HOME = ("docs/STATUS.md", "CHANGELOG.md", "docs/footprint.md", "docs/adr/")
NUMBERS = [
    (r"\b\d{3,}\s+(?:unit and drawing |drawing |unit )?tests?\b|\b\d+ tests in \d+ suites\b", "a number of tests"),
    (r"\b\d+ takımda \d+|\b\d{3,} test\b", "a number of tests"),
    (r"\b\d[ ,.]\d{3} KB\b", "a size of the app"),
]
LIMIT = re.compile(r"\b10[ ,.]?240 KB\b")  # the limit itself is a rule, not a measurement
NOT_OURS = [("docs/ANALIZ.md", "1095 test")]  # the source project's own

problems = []


def documents():
    """The Markdown files of the repository, new ones too."""
    out = subprocess.check_output(["git", "ls-files", "-co", "--exclude-standard", "*.md"], universal_newlines=True)
    return sorted(f for f in set(out.splitlines()) if os.path.exists(f))


def without_code(text):
    """The text with fenced code blanked out, line numbers kept."""
    return re.sub(r"^```.*?^```", lambda m: "\n" * m.group(0).count("\n"), text, flags=re.M | re.S)


def anchors(path):
    """The names GitHub gives the headings of a page."""
    seen, names = {}, set()
    for line in without_code(open(path, encoding="utf-8").read()).split("\n"):
        m = re.match(r"#{1,6}\s+(.*?)\s*#*$", line)
        if not m:
            continue
        title = re.sub(r"\[([^\]]*)\]\([^)]*\)", r"\1", m.group(1)).lower()
        name = re.sub(r"[^\w\- ]", "", title).replace(" ", "-")
        n = seen.get(name, 0)
        seen[name] = n + 1
        names.add(name if n == 0 else "%s-%d" % (name, n))
    return names


def check_links(path, text):
    for m in re.finditer(r"\]\(([^)\s]+)\)", text):
        target = m.group(1)
        if re.match(r"[a-z]+:", target):
            continue
        line = text.count("\n", 0, m.start()) + 1
        name, _, anchor = target.partition("#")
        place = os.path.normpath(os.path.join(os.path.dirname(path), name)) if name else path
        if not os.path.exists(place):
            problems.append("%s:%d: the link %s leads nowhere" % (path, line, target))
        elif anchor and place.endswith(".md") and anchor not in anchors(place):
            problems.append("%s:%d: %s has no heading #%s" % (path, line, place, anchor))


def check_numbers(path, text):
    if path.startswith(NUMBERS_HOME):
        return
    for pattern, what in NUMBERS:
        for m in re.finditer(pattern, text):
            if LIMIT.search(m.group(0)) or (path, m.group(0)) in NOT_OURS:
                continue
            line = text.count("\n", 0, m.start()) + 1
            problems.append("%s:%d: %s (\"%s\") belongs in docs/STATUS.md or, dated, in CHANGELOG.md or docs/footprint.md"
                            % (path, line, what, " ".join(m.group(0).split())))


def expand(pattern):
    """`{a,b}` written out, as the rules' patterns use it."""
    m = re.search(r"\{([^{}]*)\}", pattern)
    if not m:
        return [pattern]
    return [p for part in m.group(1).split(",") for p in expand(pattern[:m.start()] + part + pattern[m.end():])]


def check_rule(path):
    text = open(path, encoding="utf-8").read()
    m = re.match(r"---\n(.*?)\n---\n", text, flags=re.S)
    patterns = re.findall(r'^\s*-\s*"([^"]+)"', m.group(1), flags=re.M) if m else []
    if not patterns:
        problems.append("%s: no `paths`: it would be read in every session" % path)
    for pattern in (p for whole in patterns for p in expand(whole)):
        if not glob.glob(pattern, recursive=True):
            problems.append("%s: no file matches %s" % (path, pattern))


files = documents()
for f in files:
    body = without_code(open(f, encoding="utf-8").read())
    check_links(f, body)
    check_numbers(f, body)
    if f.startswith(".claude/rules/"):
        check_rule(f)

lines = open("CLAUDE.md", encoding="utf-8").read().count("\n")
if lines > CLAUDE_LINES:
    problems.append("CLAUDE.md: %d lines, at most %d: move what matters in one area only to .claude/rules/"
                    % (lines, CLAUDE_LINES))

if problems:
    print("FAIL: the documents", file=sys.stderr)
    print("\n".join(sorted(set(problems))), file=sys.stderr)
    sys.exit(1)
print("documents: %d files, links and numbers in their place, CLAUDE.md %d lines (limit %d)"
      % (len(files), lines, CLAUDE_LINES))
