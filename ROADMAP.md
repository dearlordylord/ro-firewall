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

- [x] An agent for real maps: search over the next move with the rule playing on. Hunts Stings, leaves sleeping Gargoyles alone, pays for every cast.
- [x] Live in the browser: the Bend core as WebAssembly on several threads. A wall of fights against Stings that start by themselves, as many as the machine can take.

## Left over from the agent for real maps
- [x] A fixed rule that can hunt one mob. On open ground it kills a Sting 16 times of 16 unhurt, a Cramp always but gets bitten, and always dies to a Gargoyle.
- [x] Scenes with a real crowd: mostly one mob, then 2, 3, 4, seldom 6. Spawn density agrees: 1.0 to 1.3 mobs per screen.
- [x] Spare Fire Walls: on the wall of fights about one in 20 never burns anything.
- [ ] Dies in 7 to 9 of 100 random situations (389 hunts, 96 scenes, 11 maps), nearly always in the same ten scenes: groups of Marduks, pairs of Anolians, a Gargoyle nearby.
- [ ] The habit for the vertical wall and against spare walls costs lives there: 9.3% deaths against 6.9% without, for 14% less SP. On Stings alone it costs nothing. It should give way in a crowd.
- **Stop when** it clearly beats the rule on scenes with walls, or after two rounds of tuning.

## Next
- [x] Fire Bolt into the mobs while the wall holds them: that is what the wall is for. Levels 1, 3, 5, 7, 10.
- [ ] Other casts: cold and lightning bolts for mobs that fire does not hurt, then Storm Gust.
- [x] DEX of the mage, a setting.
- [ ] Trains: pull several mobs into one line. Measure mobs hit per wall.
- [ ] Use the whole wall: hits per Fire Wall (36 at most) are about 6 with one Sting, 8 to 12 with several.
- [ ] Compact fights: a price per cell walked in a fight cut the span from 8.6 to 6.3 cells. Crowds still sprawl, because the mage takes them one by one. New mobs coming from outside are not modelled.
- [ ] A second and third wall for a crowd. Placing the next one is walking and positioning too.
- [ ] Do not wake neighbours: asleep mobs nearby stay asleep unless wanted.
- [ ] Where to retreat: dead ends, corners, corridors.
- [ ] Mob skills that change the plan, such as the Sting's Quagmire.

## Raised at the start, still open
- [ ] Camera rotation and misclicks, as an error on the clicked cell.
- [ ] The mob drawn off its real tile: the client's own guess of movement, not only a delayed picture.
- [ ] Mobs do not share a cell; asleep mobs wander. A mob gives up when it has no way to the mage, but not yet by distance.
- [ ] Moving view: the 32x32 window follows the mage across the whole map.

## Finale
- [ ] The simulation drawn properly: a full hunt on a real map, with the agent's plans visible.

## Maybe later
- Tune the rule's numbers offline, then a learned value of a position. Only if the search runs out of depth.
- Exhaustive search for failures in Blood; proofs of simple laws in Bend.
