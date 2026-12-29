# ro-firewall

A simulation of the vertical Fire Wall technique from Ragnarok Online, with a Bend 2 core. See [docs/MODEL.md](docs/MODEL.md).

- `src/astar.bend`: the server's A*, including its order among equal paths, on a 32x32 window.
- `src/world.bend`: several mobs, obstacles, knockback and shared fire. The player stands still.
- `reference/`: the same rules in JavaScript, for comparing results.
- `lab/blood-lag/`: an exhaustive search over lag patterns, in Blood.

Compare the core with the reference; the sums must match:

    bend bench/astar_bench.bend -o /tmp/astar && /tmp/astar && node reference/astar.mjs
    bend bench/world_bench.bend -o /tmp/world && /tmp/world && node reference/world.mjs
