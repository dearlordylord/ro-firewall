# Roadmap

**The point of it all:** a clean model of the vertical Fire Wall process, played by an agent that could sit in a bot, and a simulation that is a pleasure to watch. It is never run on a live server.

Rules for the work:
- Any version may be thrown away. No polishing of a step that the next one replaces.
- Each step ends with something to watch, not only numbers.
- An agent that is good enough beats a perfect one. If two rounds of tuning do not move the result, take the next item.

## Done
- [x] Rules taken from the server source, checked against an independent copy.
- [x] Variable ping, spikes, delayed picture; clicks arrive in order.
- [x] One mob on open ground, search agent, viewer in the browser.
- [x] Real maps with walls, any mob as plain numbers, shooters, undead, several walls at once.
- [x] The mob burns, still strikes, then flies back.

## Now: an agent for real maps
- [x] A fixed rule that can hunt one mob. On open ground it kills a Sting 16 times of 16 unhurt, a Cramp always but gets bitten, and always dies to a Gargoyle.
- [x] Scenes with a real crowd: mostly one mob, then 2, 3, 4, seldom 6. Spawn density agrees: 1.0 to 1.3 mobs per screen.
- [ ] Search over next moves, with the rule playing on after each.
- [ ] Test on the sewer: hunts Stings, avoids Gargoyles, takes Cramps when it suits.
- [ ] Viewer for maps: walls, several mobs, what the player sees.
- **Stop when** it clearly beats the rule on scenes with walls, or after two rounds of tuning.

## Next
- [ ] Live in the browser: a random scene is made and the agent thinks right there, the Bend core compiled to WebAssembly. Tried on 2026-12-29: `tools/wasm_port.py` and Emscripten give a 316 KB module with the same answer as the native program, 2.3 times slower on one thread. Left to do: a step-by-step interface instead of a whole hunt, and splitting the search over web workers.
- [ ] Casting into the mobs while the wall holds them: that is what the wall is for. Bolts first, then Storm Gust; SP.
- [ ] Trains: pull several mobs into one line. Measure mobs hit per wall.
- [ ] A second and third wall for a crowd. Placing the next one is walking and positioning too.
- [ ] Do not wake neighbours: asleep mobs nearby stay asleep unless wanted.
- [ ] Where to retreat: dead ends, corners, corridors.
- [ ] Mob skills that change the plan, such as the Sting's Quagmire.

## Raised at the start, still open
- [ ] Camera rotation and misclicks, as an error on the clicked cell.
- [ ] The mob drawn off its real tile: the client's own guess of movement, not only a delayed picture.
- [ ] Mobs do not share a cell; asleep mobs wander; a mob loses its target.
- [ ] Moving view: the 32x32 window follows the mage across the whole map.

## Finale
- [ ] The simulation drawn properly: a full hunt on a real map, with the agent's plans visible.

## Maybe later
- Tune the rule's numbers offline, then a learned value of a position. Only if the search runs out of depth.
- Exhaustive search for failures in Blood; proofs of simple laws in Bend.
