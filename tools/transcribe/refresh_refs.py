#!/usr/bin/env python3
"""Refresh bible line refs (Lnnn) in data/**/*.csv `source` columns after the bible moves.
Values are never touched: only the numbers in `source`. Each old line's exact text is
looked up in the new bible; a ref is rewritten only when the text is found exactly once
(nearest match to the old position if repeated). Anything else is reported, not guessed.
Usage: refresh_refs.py OLD_BIBLE NEW_BIBLE [--write]
"""
import csv, glob, io, re, sys

old = open(sys.argv[1], encoding="utf-8").read().split("\n")
new = open(sys.argv[2], encoding="utf-8").read().split("\n")
write = "--write" in sys.argv
index = {}
for i, t in enumerate(new, 1):
    index.setdefault(t, []).append(i)

def remap(n):
    if n < 1 or n > len(old):
        return None          # ref beyond the old bible (written against a newer one): reported
    t = old[n - 1]
    if not t.strip():
        return None
    hits = index.get(t, [])
    if not hits:
        return None
    return min(hits, key=lambda h: abs(h - n))

problems, changed = [], 0
for f in sorted(glob.glob("data/**/*.csv", recursive=True)):
    rows = list(csv.reader(open(f, encoding="utf-8")))
    if not rows or "source" not in rows[0]:
        continue
    si, sti = rows[0].index("source"), rows[0].index("status")
    for r in rows[1:]:
        if len(r) <= si or r[sti] != "BIBLE":
            continue
        def sub(m):
            global changed
            a = int(m.group(1)); b = m.group(2)
            na = remap(a)
            if na is None:
                problems.append("%s %s: L%d text not found in new bible" % (f, r[0], a)); return m.group(0)
            out = "L%d" % na
            if b:
                nb = remap(int(b))
                if nb is None:
                    problems.append("%s %s: L%s text not found" % (f, r[0], b)); return m.group(0)
                out += "-%d" % nb
            if out != m.group(0):
                changed += 1
            return out
        r[si] = re.sub(r"L(\d+)(?:-(\d+))?", sub, r[si])
    if write:
        buf = io.StringIO(); csv.writer(buf, lineterminator="\n").writerows(rows)
        open(f, "w", encoding="utf-8").write(buf.getvalue())
print("refs changed=%d problems=%d" % (changed, len(problems)))
for p in problems:
    print("  " + p)
sys.exit(1 if problems else 0)
