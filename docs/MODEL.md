# Model

Goal: a decision module that plays a mage using a vertical Fire Wall, run in our own simulation and drawn later.
Mechanics come from rAthena commit 1c33058; hits per fire cell follow the iRO wiki (skill level + 2).

## Server rules
- A mob walks to the cell next to its target that faces it, diagonal first, then straight. If that cell is blocked it takes the first free one of eight.
- It plans a new path one cell before the end of the current one, or after being stopped.
- Fire knocks it back 2 cells against its last step. A blocked cell stops the knockback.
- A step at least half done when the damage lands is completed first.
- Fire cells are not placed on blocked cells. Charges are shared by all mobs.
- Three cells in a line for a straight cast, five for a diagonal one.

## Corrections from the review

In `duel.bend` except where marked.
- Whether all three cells get crossed depends on the player's cell when the mob re-plans, not on the final one. The agent therefore also chooses when to retreat.
- Keep 3 cells between the player and the near fire cell for mobs faster than 190 ms per cell, otherwise 2.
- (not yet) Fire never stops undead and fire-element mobs, not even on the first hit.
- Run the fire at 20 ms with one hit per tick to match the wiki on bosses.
- The player cannot walk while casting, and a walk request that arrives during the cast is lost.
- A mob reaches one cell further against a walking player. Attack range depends on the mob.
- (not yet) Other mobs: a hard mask on cells inside an aggressive mob's view, not a cost.

## Structure
- A pure event-driven core. Messages carry their delivery time and sit in the state; they never overtake each other.
- The agent sees only the client view. Its rollouts start from that view, never from the server state.
- Solver: enumerate cast cell, retreat cell and departure time, roll out under sampled latency, solve again on each event.

## What version 1 showed (128 fights per line, one-way latency)

| Latency | Rule, cast at 10 cells | Rule, cast at 12 cells | Search blind to ping | Search |
|---|---|---|---|---|
| 20-30 ms | 116 unhurt, 3598 hits | 116, 3535 | 116, 3781 | 116, 3786 |
| 60-140 ms | 107, 3321 | 116, 3549 | 106, 3439 | 116, 3798 |
| 100-250 ms, 5% spikes of 400 | 83, 2559 | 109, 3350 | 80, 2625 | 109, 3544 |

- On open ground a well-tuned rule keeps the mage as safe as the search does. The search adds 6-7% hits.
- Planning for the latency matters: without it the search drops from 109 to 80 at the worst setting.
- 11 of the 128 mobs start exactly in line with the mage. No plan in version 1 can make them walk along the wall; the mage has to step aside first or cast on its own cell.

## Order of work
1. Done: one mob, open ground, cast, retreat, variable latency, agent, viewer.
2. Obstacles, on the map code already here. This is where a fixed rule should break.
3. Several mobs, pulled into one line.
