#!/usr/bin/env python3
"""Does a recorded hunt look like a Fire Wall mage at work? usage: audit.py FILE.json ...
Counts what a watching player would call nonsense."""
import json, sys

NEVER = 9999999


def audit(path):
    f = json.load(open(path))
    fr = [q for q in f["frames"] if isinstance(q, list)]
    mobs = lambda q: [dict(zip(("id", "x", "y", "due", "step", "hp", "max", "awake"), q[10][i:i + 8])) for i in range(0, len(q[10]) - 1, 9)]
    walls, blind, cast = {}, 0, NEVER
    for q in fr:
        if q[6] < NEVER and cast == NEVER and not any(m["awake"] and m["hp"] for m in mobs(q)):
            blind += 1  # a cast begun with nobody after the mage
        cast = q[6]
        for i in range(0, len(q[9]) - 1, 3):
            c, n, until = q[9][i:i + 3]
            walls.setdefault(until, {})[c] = n
    hits = [sum(12 - n for n in w.values()) for w in walls.values()]
    last, turns, way = fr[-1], 0, None
    for a, b in zip(fr, fr[1:]):
        d = (b[1] - a[1], b[2] - a[2])
        if d != (0, 0):
            turns += way is not None and d == (-way[0], -way[1])  # walked back on its own steps
            way = d
    ms = mobs(last)
    steps = sum((a[1], a[2]) != (b[1], b[2]) for a, b in zip(fr, fr[1:]))
    began = [b[0] for a, b in zip(fr, fr[1:]) if a[6] == NEVER and b[6] < NEVER]
    vain = sum(q[5] < NEVER and not any(abs(b - q[5]) < 400 for b in began) for q in f["shots"] if isinstance(q, list))
    wall = sum(q[k] < NEVER and f["rows"][q[k + 1] >> 5] >> (q[k + 1] & 31) & 1 for q in f["shots"] if isinstance(q, list) for k in (3, 5, 7))
    return dict(kills=sum(m["hp"] == 0 for m in ms), mobs=len(ms), health=last[8], fw=len(walls), idle_fw=sum(h == 0 for h in hits),
                hits_per_fw=round(sum(hits) / max(1, len(hits)), 1), casts_at_nobody=blind, back_steps=turns, steps=steps, wall_clicks=wall, vain_casts=vain)


if __name__ == "__main__":
    rows = [(p.rsplit("/", 1)[-1].split(".")[0], audit(p)) for p in sys.argv[1:]]
    keys = list(rows[0][1])
    print("scene " + " ".join(f"{k[:9]:>9}" for k in keys))
    for n, r in rows:
        print(f"{n:5} " + " ".join(f"{r[k]:9}" for k in keys))
    print("total " + " ".join(f"{sum(r[k] for _, r in rows):9.0f}" for k in keys), "deaths", sum(r["health"] == 0 for _, r in rows))
