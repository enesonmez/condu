#!/usr/bin/env python3
"""Rewrites `#expect(x.mutatingCall(...) ...)` in a test file so the call is
made on its own line first: Swift Testing can't call a mutating method inside
#expect. Usage: hoist-mutating.py FILE receiver method [method...]"""
import re, sys
path, recv, methods = sys.argv[1], sys.argv[2], sys.argv[3:]
out, n = [], 0
for line in open(path).read().split("\n"):
    m = re.search(r"#expect\(", line)
    c = re.search(r"\b%s\.(%s)\(" % (re.escape(recv), "|".join(methods)), line)
    if not (m and c and c.start() > m.start()):
        out.append(line)
        continue
    i, depth = c.end(), 1
    while depth:
        depth += {"(": 1, ")": -1}.get(line[i], 0)
        i += 1
    n += 1
    name = f"got{n}"
    indent = line[: len(line) - len(line.lstrip())]
    call = line[c.start():i]
    rest = line[: c.start()] + name + line[i:]
    brace = re.match(r"^(\s*for .*\{) (#expect.*) \}$", rest)
    if brace:
        out += [brace.group(1), f"{indent}    let {name} = {call}", f"{indent}    {brace.group(2)}", indent + "}"]
    else:
        out += [f"{indent}let {name} = {call}", rest]
open(path, "w").write("\n".join(out))
print(f"{path}: {n} calls moved out of #expect")
