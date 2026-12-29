#!/usr/bin/env python3
"""Cut 32x32 scenes out of real maps and fill them with the mobs that spawn there.

usage: scenes.py RATHENA_DIR map:count ... > src/scenes.bend
       scenes.py RATHENA_DIR --live map ... > viewer/live/data.js   whole maps for the browser

Everything about a mob comes from the database: speed, reach, attacks, element. MATK is the mage's.
"""
import base64, json, os, random, re, struct, sys, zlib
from pathlib import Path

MATK, HOLD_FIRE = 700, {"Undead", "Fire"}
root = Path(sys.argv[1])


def field(block, name, default):
    m = re.search(rf"^    {name}: (.+)$", block, re.M)
    return m[1] if m else default


def mobs():
    out = {}
    for b in (root / "db/pre-re/mob_db.yml").read_text().split("\n  - Id: ")[1:]:
        out[int(b.split("\n", 1)[0])] = b
    return out


def fire_table():
    text = (root / "db/pre-re/attr_fix.yml").read_text()
    out = {}
    for lv in range(1, 5):
        body = re.search(rf"- Level: {lv}\n(.*?)(?=\n  - Level|\Z)", text, re.S)[1]
        fire = re.search(r"^    Fire:\n((?:      .*\n?)+)", body, re.M)
        out[lv] = {k: int(v) for k, v in re.findall(r"(\w+): (-?\d+)", fire[1])} if fire else {}
    return out


def maps():
    d = (root / "db/map_cache.dat").read_bytes()
    n = struct.unpack_from("<H", d, 4)[0]
    o, out = 8, {}
    for _ in range(n):
        name, xs, ys, size = struct.unpack_from("<12shhi", d, o)
        out[name.split(b"\0")[0].decode()] = (xs, ys, d[o + 20:o + 20 + size])
        o += 20 + size
    return out


def modes():
    text = (root / "doc/mob_db_mode_list.txt").read_text()
    out = {}
    for a, m in re.findall(r"^(\d\d): (0x[0-9A-Fa-f]+)", text, re.M):
        out.setdefault(int(a), int(m, 16))  # a second list further down numbers the mob classes
    return out


def walks(i):
    """Rooted mobs such as Hydras are left out: the simulation has no place for them yet."""
    return MODES.get(int(field(db[i], "Ai", 6)), 1) & 1


def spawns(name):
    out = {}
    for f in (root / "npc/pre-re/mobs").rglob("*.txt"):
        for m in re.finditer(rf"^{name},\d+,\d+\S*\tmonster\t[^\t]+\t(\d+),(\d+)", f.read_text(errors="replace"), re.M):
            out[int(m[1])] = out.get(int(m[1]), 0) + int(m[2])
    return {i: n for i, n in out.items() if walks(i)}


def flood(free, start):
    seen, todo = {start}, [start]
    while todo:
        x, y = todo.pop()
        for q in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if q in free and q not in seen:
                seen.add(q)
                todo.append(q)
    return seen


db, fire, cache, MODES = mobs(), fire_table(), maps(), modes()


def breed(i):
    b = db[i]
    element, level = field(b, "Element", "Neutral"), int(field(b, "ElementLevel", 1))
    hit = MATK * 0.5 * max(0, fire[level].get(element, 100)) / 100 * (100 - int(field(b, "MagicDefense", 0))) / 100
    undead = element in HOLD_FIRE or field(b, "Race", "") == "Undead"
    atk = [int(field(b, k, 0)) for k in ("Attack", "Attack2")]
    nums = (i, field(b, "WalkSpeed", 150), field(b, "AttackRange", 1), field(b, "AttackDelay", 1000), sum(atk) // 2,
            field(b, "Hp", 1), int(hit), field(b, "BaseExp", 0), 0 if undead else 1, 0)
    return "H.Breed{" + ", ".join(map(str, nums)) + "}"


# How many mobs a mage meets at once: mostly one, now and then more.
CROWD = {1: 48, 2: 26, 3: 13, 4: 8, 6: 5}


def scene(name, rng):
    count = rng.choices(list(CROWD), weights=list(CROWD.values()))[0]
    xs, ys, packed = cache[name]
    g = zlib.decompress(packed)
    kinds = spawns(name)
    while True:
        ox, oy = rng.randrange(xs - 32), rng.randrange(ys - 32)
        free = {(x, y) for x in range(1, 31) for y in range(1, 31) if g[(oy + y) * xs + ox + x] in (0, 3, 6)}
        if not 380 <= len(free) <= 720:
            continue
        hero = min(free, key=lambda c: abs(c[0] - 15) + abs(c[1] - 15))
        room = flood(free, hero)
        far = sorted(c for c in room if max(abs(c[0] - hero[0]), abs(c[1] - hero[1])) >= 8)
        if len(room) < 350 or len(far) < 120:
            continue
        rows = [sum(1 << x for x in range(32) if (x, y) not in free) for y in range(32)]
        ids = rng.choices(list(kinds), weights=list(kinds.values()), k=count)
        return name, ox, oy, rows, hero, list(zip(ids, rng.sample(far, count)))


def live(names):
    """Whole maps, one bit per cell, with their aggressive mobs, for the page to make its own scenes."""
    out, kinds = [], {}
    for name in names:
        xs, ys, packed = cache[name]
        g = zlib.decompress(packed)
        bits = bytearray((xs * ys + 7) // 8)
        for i, c in enumerate(g):
            if c in (0, 3, 6):
                bits[i >> 3] |= 1 << (i & 7)
        live_ones = {i: n for i, n in spawns(name).items() if MODES.get(int(field(db[i], "Ai", 6)), 1) & 4}
        for i in live_ones:
            nums = [int(x) for x in re.findall(r"-?\d+", breed(i))]
            kinds[i] = {"name": field(db[i], "Name", "?"), "k": nums}
        out.append({"name": name, "w": xs, "h": ys, "free": base64.b64encode(bits).decode(), "spawns": live_ones})
    print("// Made by tools/scenes.py from rAthena maps, spawns and mob data (GPL-3.0). Do not edit.")
    print("export const MAPS=" + json.dumps(out, separators=(",", ":")) + ";\nexport const KINDS=" + json.dumps(kinds, separators=(",", ":")) + ";")


if sys.argv[2] == "--live":
    live(sys.argv[3:])
    sys.exit()

rng = random.Random(int(os.environ.get("SCENE_SEED", 7)))
print("import Base\nimport ./hunt.bend as H\n\n# Made by tools/scenes.py from rAthena maps, spawns and mob data. Do not edit.")
print("type Scene is Data:\n  Scene{rows: List<&2, U32>, hero: U32, ms: List<&2, H.Mob>}\n")
print("def mob(+k: H.Breed, x: U32, y: U32) -> H.Mob:\n  H.Mob{k, x, y, 0, 0, 0, 0, H.none(), 0, H.none(), 0, 0, 0, H.max_of(k)}\n")
total, legend = 0, []
for arg in sys.argv[2:]:
    name, n = arg.split(":")
    xs, ys, packed = cache[name]
    room = sum(c in (0, 3, 6) for c in zlib.decompress(packed))
    print(f"{name}: {sum(spawns(name).values()) * 550 / room:.1f} mobs per scene by spawn density", file=sys.stderr)
    for _ in range(int(n)):
        name, ox, oy, rows, hero, ms = scene(name, rng)
        print(f"# {name} at {ox},{oy}: " + ", ".join(field(db[i], "Name", "?") for i, _ in ms))
        print(f"def scene{total}() -> Scene:\n  Scene{{[{', '.join(map(str, rows))}], {hero[1] * 32 + hero[0]},\n    [" +
              ",\n     ".join(f"mob({breed(i)}, {x}, {y})" for i, (x, y) in ms) + "]}\n")
        total += 1
        legend.append(name)
print("def count() -> U32:\n  " + str(total) + "\n")
print("def scene(i: U32) -> Scene:\n  match i:")
for i in range(total - 1):
    print(f"    case {i}:\n      scene{i}()")
print(f"    case _:\n      scene{total - 1}()")
