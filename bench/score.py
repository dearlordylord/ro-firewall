#!/usr/bin/env python3
"""Sum up recorded hunts in build/hunts (SCENE.WHO.json): deaths and kills, the agent against the rule."""
import json
from pathlib import Path

root = Path(__file__).resolve().parent.parent / "build/hunts"
for who, name in ((0, "agent"), (1, "rule")):
    dead = kills = lost = n = 0
    for f in sorted(root.glob(f"*.{who}.json"), key=lambda p: int(p.name.split(".")[0])):
        last = [x for x in json.loads(f.read_text())["frames"] if isinstance(x, list)][-1]
        mobs = [last[10][i:i + 9] for i in range(0, len(last[10]) - 1, 9)]
        killed = [m[0] for m in mobs if m[5] == 0]
        n, dead, kills, lost = n + 1, dead + (last[8] == 0), kills + len(killed), lost + 6000 - last[8]
        print(f"{name} scene {f.name.split('.')[0]}: health {last[8]}, {last[0] // 1000} s, killed {killed} of {[m[0] for m in mobs]}")
    print(f"TOTAL {name}: {n} scenes, {dead} deaths, {kills} kills, {lost} health lost\n")
