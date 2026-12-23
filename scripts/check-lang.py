#!/usr/bin/env python3
"""Keeps the language files whole: every text the code gives to `tr` or `trf`
has its line in each of them, all of them have the same lines, each once, a
translation keeps each `{}` of its key once and, in the languages that are not
written in Latin letters, is not the English left as it was, and no line is for
a text the code does not have (it would only make the app bigger). A text the code keeps as data and hands
to `tr` later (the rows of the Settings window) is not seen here; the drawing
tests find those that have no line (`Tests/ConduKitTests/Languages.swift`)."""
import glob
import os
import re
import sys

os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))

LITERAL = r'"((?:[^"\\\n]|\\.)*)"'
problems = []
# In these a line that reads as the English was forgotten, unless it is a name or a unit.
OTHER_LETTERS = {"hi", "ja", "ko", "ru", "zh-CN"}
STAYS = {"AI", "Bluetooth", "CPU", "Caps Lock", "Condu", "Ghibli", "Night Shift", "RAM", "Spotify", "Wi-Fi", "°C", "°F"}


def plain(literal):
    """What a Swift literal stands for."""
    literal = re.sub(r"\\u\{([0-9A-Fa-f]+)\}", lambda m: chr(int(m.group(1), 16)), literal)
    return re.sub(r"\\(.)", lambda m: {"n": "\n", "t": "\t"}.get(m.group(1), m.group(1)), literal)


def texts():
    """Every literal in the code, and those of them given to `tr` and `trf` (both of `a ? "…" : "…"` too)."""
    every, asked = set(), set()
    for path in glob.glob("Sources/**/*.swift", recursive=True):
        code = re.sub(r"^\s*//.*", "", open(path, encoding="utf-8").read(), flags=re.M)
        every.update(plain(t) for t in re.findall(LITERAL, code))
        # (What is asked before the "?" may itself hold a text or a call: n == "a", list.contains(x).)
        asking = r'(?:[^"(),?]|%s|\([^()]*\))*' % LITERAL.replace("(", "(?:", 1)
        for m in re.finditer(r"\btrf?\(\s*(?:%s\?\s*%s\s*:\s*)?%s" % (asking, LITERAL, LITERAL), code):
            asked.update(plain(t) for t in m.groups() if t is not None)
    # The one text put together at run time: a theme is shown by its name in config.toml, with a capital.
    themes = re.findall(r'^\s*\("(\w+)", ', open("Sources/ConduCore/Theme.swift", encoding="utf-8").read(), flags=re.M)
    return every.union(t.capitalize() for t in themes), asked


def places(text):
    """Which values go into a text, as `I18n.fill` counts them: a bare `{}` is the next one."""
    bare = iter(range(len(text)))
    return sorted(int(n) if n else next(bare) for n in re.findall(r"\{(\d*)\}", text))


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
            problems.append("%s:%d: not each {} of \"%s\" once" % (path, n, key))
        elif words == key and key not in STAYS and os.path.basename(path)[:-4] in OTHER_LETTERS:
            problems.append("%s:%d: \"%s\" is still in English" % (path, n, key))
        lines[key] = words

every, asked = texts()
wanted = asked.union(*files.values()) & every
for path, lines in files.items():
    problems += ["%s: no line for \"%s\"" % (path, key) for key in sorted(wanted - set(lines))]
    problems += ["%s: \"%s\" is nowhere in the code" % (path, key) for key in sorted(set(lines) - every)]

if problems:
    print("FAIL: the language files", file=sys.stderr)
    print("\n".join(problems), file=sys.stderr)
    sys.exit(1)
print("languages: %d files, %d lines each" % (len(files), len(wanted)))
