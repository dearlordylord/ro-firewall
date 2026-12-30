// Everything about the wall that is a matter of choice. A change here changes the fights, and so their codes.

// Where and against whom.
export const MAP='gl_sew03',MOB=1207; // the sewer F3, Sting
// [how many mobs, how often]
export const CROWD=[[1,48],[2,26],[3,13],[4,8],[6,5]];
// The mage's DEX, 0 to 149: every cast takes (150 - DEX) / 150 of its full time, 650 ms for Fire Wall, 700 a level for bolts.
export const DEX=50;
// One-way delay in ms: at least, up to so much more, and in how many cases of 100 a spike of how much.
export const NET=[60,80,5,300];

// The tastes of the agent, in points of experience (a Sting is worth 4081).
export const TASTE={
  habit:1000, // how much better another Fire Wall must be before it gives up the classic one along the mob's way; 0: no habit
  spare:1500, // how much a Fire Wall must bring when another one already stands before the mob
  sp:10,     // the price of one SP: a Fire Wall that burns nobody costs 40 of these
  step:60,   // the price of one walk
  roam:500,  // the price of one cell walked while a mob is after the mage: a sprawling fight gathers more mobs
};

// How hard it thinks. first and again: rounds of [samples, how many moves stay], each looks harder at fewer moves.
// again is for a quiet moment, over the `top` moves of the last full look, for `hold` ms, every `quiet` ms.
export const EFFORT={first:[[1,48],[3,12],[8,1]],again:[[2,6],[6,1]],hold:1500,top:16,quiet:500};
