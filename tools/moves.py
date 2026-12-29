#!/usr/bin/env python3
"""Print a recorded hunt move by move. usage: moves.py FILE.json [UNTIL_MS]"""
import json, sys

NEVER = 9999999
f = json.load(open(sys.argv[1]))
limit = int(sys.argv[2]) if len(sys.argv) > 2 else NEVER
fr = [q for q in f["frames"] if isinstance(q, list)]
cell = lambda c: f"{c & 31},{c >> 5}" + ("(wall)" if f["rows"][c >> 5] >> (c & 31) & 1 else "")
for q in f["shots"]:
    if not isinstance(q, list) or q[0] > limit:
        continue
    a = [x for x in fr if x[0] <= q[0]][-1]
    ms = " ".join(f"{a[10][i]}@{a[10][i+1]},{a[10][i+2]}:{a[10][i+5]}{'' if a[10][i+7] else 'z'}" for i in range(0, len(a[10]) - 1, 9) if a[10][i + 5])
    do = " ".join(n + " " + cell(q[k + 1]) for n, k in (("walk", 3), ("FW", 5), ("walk", 7)) if q[k] < NEVER)
    print(f"{q[0]:6} #{q[2]:<4} at {a[1]},{a[2]} hp {a[8]} | {ms} | {do or 'wait'}")
