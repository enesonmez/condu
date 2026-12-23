#!/usr/bin/env python3
"""Keeps the language files whole: every text the code gives to `tr` or `trf`
has its line in each of them, all of them have the same lines, each once, and a
translation keeps the `{}` of its key. A text the code keeps as data and hands
to `tr` later (the rows of the Settings window) is not seen here; the drawing
tests find those that have no line (`Tests/ConduKitTests/Languages.swift`)."""
import glob
import os
import re
import sys

os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))

LITERAL = r'"((?:[^"\\\n]|\\.)*)"'
problems = []


def plain(literal):
    """What a Swift literal stands for."""
    literal = re.sub(r"\\u\{([0-9A-Fa-f]+)\}", lambda m: chr(int(m.group(1), 16)), literal)
    return re.sub(r"\\(.)", lambda m: {"n": "\n", "t": "\t"}.get(m.group(1), m.group(1)), literal)


def asked():
    """The literals given to `tr` and `trf`, both of `a ? "…" : "…"` too."""
    keys = set()
    for path in glob.glob("Sources/**/*.swift", recursive=True):
        code = re.sub(r"^\s*//.*", "", open(path, encoding="utf-8").read(), flags=re.M)
        for m in re.finditer(r"\btrf?\(\s*(?:[^\"(),]*\?\s*%s\s*:\s*)?%s" % (LITERAL, LITERAL), code):
            keys.update(plain(k) for k in m.groups() if k is not None)
    return keys


def places(text):
    """How many values go into a text."""
    return len(re.findall(r"\{\d*\}", text))


files = {}
for path in sorted(glob.glob("Resources/lang/*.txt")):
    lines = files[path] = {}
    for n, line in enumerate(open(path, encoding="utf-8").read().split("\n"), 1):
        if not line or line.startswith("#"):
            continue
        key, _, words = line.partition("\t")
        if not words or "\t" in words:
            problems.append("%s:%d: not the English text, one tab and the translation" % (path, n))
        elif key in lines:
            problems.append("%s:%d: a second line for \"%s\"" % (path, n, key))
        elif places(key) != places(words):
            problems.append("%s:%d: not as many {} as in \"%s\"" % (path, n, key))
        lines[key] = words

wanted = asked().union(*files.values())
for path, lines in files.items():
    problems += ["%s: no line for \"%s\"" % (path, key) for key in sorted(wanted - set(lines))]

if problems:
    print("FAIL: the language files", file=sys.stderr)
    print("\n".join(problems), file=sys.stderr)
    sys.exit(1)
print("languages: %d files, %d lines each" % (len(files), len(wanted)))
