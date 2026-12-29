# ro-firewall

A simulation of the vertical Fire Wall technique from Ragnarok Online, with a Bend 2 core. See [docs/MODEL.md](docs/MODEL.md).

- `src/astar.bend`: the server's A*, including its order among equal paths, on a 32x32 window.
- `src/duel.bend`: one mage and one mob on open ground, with cast time, walking and clicks in flight. Version 1, meant to be replaced.
- `src/agent.bend`: delayed view, the search that picks a plan, and a fixed rule to compare with.
- `viewer/`: open `index.html` to watch recorded fights; `viewer/build.sh` records them again.
- `src/world.bend`: several mobs, obstacles, knockback and shared fire. The player stands still.
- `reference/`: the same rules in JavaScript, for comparing results.
- `lab/blood-lag/`: an exhaustive search over lag patterns, in Blood.

Compare the core with the reference; the sums must match:

    bend bench/astar_bench.bend -o /tmp/astar && /tmp/astar && node reference/astar.mjs
    bend bench/world_bench.bend -o /tmp/world && /tmp/world && node reference/world.mjs

Compare the search with the rule at three latencies:

    bend bench/agent_bench.bend -o /tmp/agent && /tmp/agent

## License

GPL-3.0-only. The game rules are reconstructed from the [rAthena](https://github.com/rathena/rathena) source, which is GPL-3.0.
