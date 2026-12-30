# Model

Goal: a decision module that plays a mage using a vertical Fire Wall, run in our own simulation and drawn later.
Mechanics come from rAthena commit 1c33058; hits per fire cell follow the iRO wiki (skill level + 2).

## Words
- **Wall**: a wall of the map. **Fire Wall** (FW): the spell.
- **Clear shot**: no wall between two cells. Fire Wall cells and ranged attacks both need it.

## Server rules
- A mob walks to the cell next to its target that faces it, diagonal first, then straight. If that cell is blocked it takes the first free one of eight.
- It plans a new path one cell before the end of the current one, or after being stopped.
- Fire knocks it back 2 cells against its last step. A blocked cell stops the knockback.
- A step at least half done when the damage lands is completed first.
- A fire cell is skipped when it lies on a map wall, or when a map wall stands between it and the mage. At a corner only a part of the Fire Wall may appear. Charges are shared by all mobs.
- Three cells in a line for a straight cast, five for a diagonal one.

Fire Bolt: range 9 and a clear shot, asked when the cast begins and again when it ends; 700 ms and one hit per level; a hit takes 100% MATK, twice a Fire Wall hit; SP 10 + 2 per level; no other cast for 800 + 200 ms per level after it, walking is free after 300 ms. The mob stops on the nearest cell and is not thrown back (`damage_walk_delay: 0`). Simplified: the damage comes at the end of the cast, without the short delay of the caster's motion. DEX shortens every cast by DEX/150; the wait after a bolt stays.

## Corrections from the review

In `duel.bend` except where marked.
- Whether all three cells get crossed depends on the player's cell when the mob re-plans, not on the final one. The agent therefore also chooses when to retreat.
- Keep 3 cells between the player and the near fire cell for mobs faster than 190 ms per cell, otherwise 2.
- (not yet) Fire never stops undead and fire-element mobs, not even on the first hit.
- The server looks at the fire every 100 ms. A mob faster than 200 ms per cell can be burnt, finish its step, strike the mage and only then fly back. Fire takes five hits per look from what it cannot stop; the code spreads them as one every 20 ms.
- The player cannot walk while casting, and a walk request that arrives during the cast is lost.
- A mob reaches one cell further against a walking player. Attack range depends on the mob.
- (not yet) Other mobs: a hard mask on cells inside an aggressive mob's view, not a cost.

## Structure
- A pure event-driven core. Messages carry their delivery time and sit in the state; they never overtake each other.
- The agent sees only the client view. Its rollouts start from that view, never from the server state.
- Solver: enumerate cast cell, retreat cell and departure time, roll out under sampled latency, solve again on each event.

## What version 1 showed (128 fights per line, one-way latency)

| Latency | Rule, cast at 12 cells, retreat 3 | Same, retreat 4 | Search blind to ping | Search |
|---|---|---|---|---|
| 20-30 ms | 87 unhurt, 3189 hits | 116, 3372 | 114, 3636 | 111, 3617 |
| 60-140 ms | 87, 3182 | 115, 3358 | 89, 2879 | 107, 3561 |
| 100-250 ms, 5% spikes of 400 | 80, 2988 | 108, 3170 | 51, 1613 | 103, 3318 |

- On open ground a well-tuned rule is at least as safe as the search. The search trades a little safety for 5-7% more hits.
- Planning for the latency matters: without it the search drops from 103 to 51 at the worst setting.
- 11 of the 128 mobs start exactly in line with the mage. No plan in version 1 can make them walk along the wall; the mage has to step aside first or cast on its own cell.

## Order of work
1. Done: one mob, open ground, cast, retreat, variable latency, agent, viewer.
2. Obstacles, on the map code already here. This is where a fixed rule should break.
3. Several mobs, pulled into one line.
