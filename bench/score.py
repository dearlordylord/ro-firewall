#!/usr/bin/env python3
"""Compare variants over a batch of hunts. usage: score.py RES_DIR
Only scenes and seeds that every variant has finished are counted. The spread is a bootstrap over scenes."""
import random, re, sys
from collections import defaultdict
from pathlib import Path

runs = defaultdict(dict)
for f in Path(sys.argv[1]).glob("*.txt"):
    v, who, seed, scene = re.match(r"(\w+)\.w(\d)\.s(\d+)\.(\d+)\.txt", f.name).groups()
    m = re.search(r"health (\d+) gain (\d+) time (\d+)(.*) moves \d+(?: sp (\d+) last (\d+))?", f.read_text())
    if m:
        name = "rule" if who == "1" else v
        runs[name][int(scene), int(seed)] = (int(m[1]), int(m[2]), len(re.findall(r"\+", m[4])), int(m[5] or 0), int(m[6] or 0))
every = {n: r for n, r in runs.items() if "--all" in sys.argv or n != "x4"} if len(runs) > 1 else runs
common = set.intersection(*(set(r) for r in every.values()))
print(f"{len(common)} hunts each, {len({s for s, _ in common})} scenes; finished:", {n: len(r) for n, r in runs.items()})
rng = random.Random(1)


def stats(r, keys):
    n = len(keys)
    return (100 * sum(r[k][0] == 0 for k in keys) / n, sum(r[k][1] for k in keys) / n,
            sum(6000 - r[k][0] for k in keys) / n, sum(r[k][2] for k in keys) / n,
            sum(r[k][3] for k in keys) / n, sum(r[k][1] for k in keys) / max(1, sum(r[k][3] for k in keys)),
            sum(r[k][1] for k in keys) / max(1, sum(r[k][4] for k in keys)) * 60000)


by = defaultdict(list)
for k in common:
    by[k[0]].append(k)
print(f"{'':8}{'deaths %':>16}{'experience':>20}{'health lost':>13}{'kills':>8}{'SP':>7}{'exp/SP':>8}{'exp/min':>9}")
for n, r in sorted(every.items(), key=lambda x: -stats(x[1], common)[1]):
    d, g, h, k, sp, per_sp, per_min = stats(r, common)
    boot = [stats(r, [k for s in rng.choices(list(by), k=len(by)) for k in by[s]])[:2] for _ in range(400)]
    lo, hi = zip(*[(sorted(b)[10], sorted(b)[389]) for b in zip(*boot)])
    print(f"{n:8}{d:6.1f} ({lo[0]:.1f}-{hi[0]:.1f}){g:9.0f} ({lo[1]:.0f}-{hi[1]:.0f}){h:13.0f}{k:8.2f}{sp:7.0f}{per_sp:8.1f}{per_min:9.0f}")
