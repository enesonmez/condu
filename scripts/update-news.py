#!/usr/bin/env python3
"""Prints what this version brings, for the updates' feed: the first lines of
`News.rows` (Sources/ConduCore/News.swift) in every language, each as
"<language>\t<title>\t<detail>". Those who have an older Condu read them before
they install this one. Used by scripts/package.sh; `UpdateFeed.brings` reads it.

Nothing is printed when News is about another version: one that only mends
things has nothing to tell.

  python3 scripts/update-news.py <version>
"""
import pathlib
import re
import sys

REPO = pathlib.Path(__file__).resolve().parent.parent
MOST = 3  # UpdateFeed.mostBrought

source = (REPO / "Sources/ConduCore/News.swift").read_text(encoding="utf-8")
about = re.search(r'static let version = "([^"]+)"', source)
rows = re.findall(r'^\s*\("\w+", "([^"\\]+)", "([^"\\]+)"\),$', source, re.M)[:MOST]
if not about or not rows:
    sys.exit("update-news: News.swift isn't written as this script reads it")
if about[1] == sys.argv[1]:
    languages = {"en": {}}
    for file in sorted((REPO / "Resources/lang").glob("*.txt")):
        lines = file.read_text(encoding="utf-8").splitlines()
        languages[file.stem] = dict(line.split("\t", 1) for line in lines if "\t" in line and not line.startswith("#"))
    for language, words in languages.items():
        for row in rows:
            print(language, *(words.get(text, text) for text in row), sep="\t")
