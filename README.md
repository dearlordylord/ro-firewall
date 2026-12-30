# ro-firewall

**Play with it: https://dearlordylord.github.io/ro-firewall/viewer/live/** A wall of fights, mages with Fire Wall against Stings: as many at once as the computer can think through. Green: won, yellow: would not fight, red: died. A click on a fight copies its code; `node tools/replay.mjs CODE` plays it again move by move, and the page opened with `#CODE` shows it alone.

A simulation of the vertical Fire Wall technique from Ragnarok Online, with a Bend 2 core. See [ROADMAP.md](ROADMAP.md) for the goals and [docs/MODEL.md](docs/MODEL.md) for the rules.

- `src/astar.bend`: the server's A*, including its order among equal paths, on a 32x32 window.
- `src/duel.bend`: one mage and one mob on open ground, with cast time, walking and clicks in flight. Version 1, meant to be replaced.
- `src/agent.bend`: delayed view, the search that picks a plan, and a fixed rule to compare with.
- `viewer/`: open `index.html` to watch recorded fights; `viewer/build.sh` records them again.
- `src/world.bend`: several mobs, obstacles, knockback and shared fire. The player stands still.
- `src/hunt.bend`: a mage and any number of mobs of any kind on a piece of a real map. Mobs are plain numbers.
- `src/scenes.bend`: scenes with real walls, spawns and stats, made by `tools/scenes.py` from an rAthena checkout.
- `test/duel_match.bend`: `hunt.bend` against `duel.bend` on 16384 random fights. `test/strike.bend`: burnt, strikes, then flies back.
- `viewer/live/`: the page above. `core.bend` answers requests and is compiled to WebAssembly (`build.sh`, needs Emscripten); `engine.js` splits the search over web workers; `scene.js` makes situations; `config.js` holds every choice: map, mob, crowd, ping, the agent's tastes (its habit for the vertical Fire Wall, the price of SP and of walking) and how hard it thinks.
- `bench/wall.mjs FIRST COUNT [DIR]`: plays fights of the wall by number and adds them up: deaths, kills, casts per kill, walls that hit nobody. DIR is another copy of `viewer/live` to compare with.
- `reference/`: the same rules in JavaScript, for comparing results.
- `lab/blood-lag/`: an exhaustive search over lag patterns, in Blood.

Compare the core with the reference; the sums must match:

    bend bench/astar_bench.bend -o /tmp/astar && /tmp/astar && node reference/astar.mjs
    bend bench/world_bench.bend -o /tmp/world && /tmp/world && node reference/world.mjs

Compare the search with the rule at three latencies:

    bend bench/agent_bench.bend -o /tmp/agent && /tmp/agent

## License

GPL-3.0-only. The game rules are reconstructed from the [rAthena](https://github.com/rathena/rathena) source, which is GPL-3.0.
