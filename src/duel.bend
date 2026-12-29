import Base
import ./astar.bend as A
import ./world.bend as W

# One mage, one mob, open ground. Times are ms, distances are cells, none() is "never".
# Directions: 0 north, counter-clockwise, as on the server.

type Mob is Data:
  Mob{x: U32, y: U32, d: U32, gx: U32, gy: U32, due: U32, step: U32, speed: U32}

# left: steps still to walk in direction dir. cast: when the cast ends. aim: where the fire goes.
# lock: no walking before this time.
type Hero is Data:
  Hero{x: U32, y: U32, dir: U32, left: U32, due: U32, cast: U32, aim: U32, lock: U32}

# (x, y) is the middle cell; vert is 1 for a north-south line. u, v, w: charges.
type Fire is Data:
  Fire{x: U32, y: U32, vert: U32, u: U32, v: U32, w: U32, until: U32}

# Clicks on their way to the server, by arrival time.
type Mail is Data:
  Mail{cast: U32, aim: U32, walk: U32, dir: U32, left: U32}

# end: 0 going on, 1 the mob reached the mage, 2 the fire is spent. pf, pa: phases of the fire and AI clocks.
type World is Data:
  World{t: U32, hits: U32, end: U32, pf: U32, pa: U32, mob: Mob, hero: Hero, fire: Fire, mail: Mail}

def none() -> U32:
  4294967295

def cast_time() -> U32:
  650

def hero_speed() -> U32:
  150

def dist(ax: U32, ay: U32, bx: U32, by: U32) -> U32:
  U32.max(A.gap(ax, bx), A.gap(ay, by))

def stride(d: U32, +speed: U32) -> U32:
  A.pick(U32.is_eq((d .&. 1 : U32), 1), (speed * 14 / 10 : U32), speed)

def mob_reach(m: Mob, h: Hero, extra: U32) -> Bool:
  match m h:
    case Mob{x, y, _, _, _, _, _, _} Hero{hx, hy, _, left, _, _, _, _}:
      (dist(x, y, hx, hy) <= 1 + U32.min(left, extra) : U32)

def leave(m: Mob, t: U32) -> Mob:
  match m:
    case Mob{+x, +y, d, +gx, +gy, _, _, +speed}:
      +s = stride(W.dir_of(W.side(gx, x), W.side(gy, y)), speed)
      Mob{x, y, d, gx, gy, (t + s : U32), s, speed}

def plan(m: Mob, h: Hero, t: U32) -> Mob:
  match m h:
    case Mob{+x, +y, d, _, _, due, step, speed} Hero{+hx, +hy, _, _, _, _, _, _}:
      leave(Mob{x, y, d, (hx + W.side(x, hx) - 1 : U32), (hy + W.side(y, hy) - 1 : U32), due, step, speed}, t)

def advance(m: Mob) -> Mob:
  match m:
    case Mob{+x, +y, _, +gx, +gy, _, step, speed}:
      +sx = W.side(gx, x)
      +sy = W.side(gy, y)
      Mob{(x + sx - 1 : U32), (y + sy - 1 : U32), W.dir_of(sx, sy), gx, gy, none(), step, speed}

def idle(m: Mob) -> Mob:
  match m:
    case Mob{x, y, d, gx, gy, _, step, speed}:
      Mob{x, y, d, gx, gy, none(), step, speed}

def togo(m: Mob) -> U32:
  match m:
    case Mob{x, y, _, gx, gy, _, _, _}:
      dist(x, y, gx, gy)

# rest: steps left to the goal. The mob re-plans one step before it.
def onward(rest: U32, m: Mob, h: Hero, t: U32) -> Mob:
  match rest:
    case 0:
      m
    case 1:
      plan(m, h, t)
    case _:
      leave(m, t)

def due_of(m: Mob) -> U32:
  match m:
    case Mob{_, _, _, _, _, due, _, _}:
      due

def set_mob(s: World, m: Mob) -> World:
  match s:
    case World{t, hits, end, pf, pa, _, hero, fire, mail}:
      World{t, hits, end, pf, pa, m, hero, fire, mail}

def set_end(s: World, end: U32) -> World:
  match s:
    case World{t, hits, _, pf, pa, mob, hero, fire, mail}:
      World{t, hits, end, pf, pa, mob, hero, fire, mail}

# --- the mage ---

def cast_begin.go(on: Bool, s: World) -> World:
  match on s:
    case False{} s:
      s
    case True{} World{+t, hits, end, pf, pa, mob, Hero{x, y, dir, _, _, _, _, lock}, fire, Mail{_, +aim, walk, wdir, left}}:
      World{t, hits, end, pf, pa, mob, Hero{x, y, dir, 0, none(), (t + cast_time() : U32), aim, lock}, fire, Mail{none(), aim, walk, wdir, left}}

def cast_begin(s: World) -> World:
  match s:
    case World{+t, hits, end, pf, pa, mob, hero, fire, Mail{+cast, aim, walk, dir, left}}:
      cast_begin.go(U32.is_eq(cast, t), World{t, hits, end, pf, pa, mob, hero, fire, Mail{cast, aim, walk, dir, left}})

def cast_end.go(on: Bool, s: World) -> World:
  match on s:
    case False{} s:
      s
    case True{} World{+t, hits, end, pf, pa, mob, Hero{+x, +y, dir, left, due, _, +aim, _}, _, mail}:
      vert = A.pick(U32.is_eq((aim .&. 3 : U32), 2), 1, 0)
      World{t, hits, end, pf, pa, mob, Hero{x, y, dir, left, due, none(), aim, (t + 300 : U32)},
        Fire{(x + W.dx(aim) : U32), (y + W.dy(aim) : U32), vert, 12, 12, 12, (t + 14000 : U32)}, mail}

def cast_end(s: World) -> World:
  match s:
    case World{+t, hits, end, pf, pa, mob, Hero{x, y, dir, left, due, +cast, aim, lock}, fire, mail}:
      cast_end.go(U32.is_eq(cast, t), World{t, hits, end, pf, pa, mob, Hero{x, y, dir, left, due, cast, aim, lock}, fire, mail})

# 0: no click now, 1: lost, because a cast is running, 2: kept until the lock ends, 3: walk.
def walk_begin.go(kind: U32, s: World) -> World:
  match kind s:
    case 0 s:
      s
    case 1 World{t, hits, end, pf, pa, mob, hero, fire, Mail{cast, aim, _, dir, left}}:
      World{t, hits, end, pf, pa, mob, hero, fire, Mail{cast, aim, none(), dir, left}}
    case 2 World{t, hits, end, pf, pa, mob, Hero{x, y, hd, hl, due, hc, ha, +lock}, fire, Mail{cast, aim, _, dir, left}}:
      World{t, hits, end, pf, pa, mob, Hero{x, y, hd, hl, due, hc, ha, lock}, fire, Mail{cast, aim, lock, dir, left}}
    case _ World{+t, hits, end, pf, pa, mob, Hero{x, y, _, _, _, hc, ha, lock}, fire, Mail{cast, aim, _, +dir, +left}}:
      World{t, hits, end, pf, pa, mob, Hero{x, y, dir, left, (t + stride(dir, hero_speed()) : U32), hc, ha, lock}, fire, Mail{cast, aim, none(), dir, left}}

def walk_begin(s: World) -> World:
  match s:
    case World{+t, hits, end, pf, pa, mob, Hero{x, y, hd, hl, due, +hc, ha, +lock}, fire, Mail{cast, aim, +walk, dir, left}}:
      kind = A.pick(U32.is_ne(walk, t), 0, A.pick(U32.is_ne(hc, none()), 1, A.pick((t < lock : U32), 2, 3)))
      walk_begin.go(kind, World{t, hits, end, pf, pa, mob, Hero{x, y, hd, hl, due, hc, ha, lock}, fire, Mail{cast, aim, walk, dir, left}})

def hero_step(s: World) -> World:
  match s:
    case World{+t, hits, end, pf, pa, mob, Hero{x, y, +dir, left, +due, cast, aim, lock}, fire, mail}:
      +on = U32.is_eq(due, t)
      +rest = (left - A.pick(on, 1, 0) : U32)
      World{t, hits, end, pf, pa, mob, Hero{(x + A.pick(on, W.dx(dir), 0) : U32), (y + A.pick(on, W.dy(dir), 0) : U32), dir, rest,
        A.pick(on, A.pick((rest > 0 : U32), (t + stride(dir, hero_speed()) : U32), none()), due), cast, aim, lock}, fire, mail}

# --- the mob ---

def arrive(reached: Bool, +m: Mob, h: Hero, t: U32, s: World) -> World:
  match reached:
    case True{}:
      set_end(set_mob(s, m), 1)
    case False{}:
      set_mob(s, onward(togo(m), m, h, t))

def mob_step.go(on: Bool, m: Mob, +h: Hero, t: U32, s: World) -> World:
  match on:
    case False{}:
      s
    case True{}:
      +n = advance(m)
      arrive(mob_reach(n, h, 0), n, h, t, s)

def mob_step(s: World) -> World:
  match s:
    case World{+t, hits, end, pf, pa, +mob, +hero, fire, mail}:
      mob_step.go(U32.is_eq(due_of(mob), t), mob, hero, t, World{t, hits, end, pf, pa, mob, hero, fire, mail})

# Index of the live fire cell under the mob, 3 when there is none.
def burning(m: Mob, f: Fire) -> U32:
  match m f:
    case Mob{+x, +y, _, _, _, _, _, _} Fire{+fx, +fy, vert, u, v, w, _}:
      +up = U32.is_eq(vert, 1)
      across = A.pick(up, (x - fx : U32), (y - fy : U32))
      along = U32.min((A.pick(up, (y - fy : U32), (x - fx : U32)) + 1 : U32), 3)
      +i = A.pick(U32.is_eq(across, 0), along, 3)
      A.pick((A.pick(U32.is_eq(i, 0), u, A.pick(U32.is_eq(i, 1), v, A.pick(U32.is_eq(i, 2), w, 0))) > 0 : U32), i, 3)

def spend(f: Fire, +i: U32) -> Fire:
  match f:
    case Fire{x, y, vert, u, v, w, until}:
      Fire{x, y, vert, (u - A.pick(U32.is_eq(i, 0), 1, 0) : U32), (v - A.pick(U32.is_eq(i, 1), 1, 0) : U32), (w - A.pick(U32.is_eq(i, 2), 1, 0) : U32), until}

def ash(f: Fire) -> U32:
  match f:
    case Fire{_, _, _, u, v, w, _}:
      A.pick(U32.is_eq((u + v + w : U32), 0), 2, 0)

# The hit stops the mob. A step at least half done is finished first, and may reach the mage.
def halt.go(full: Bool, m: Mob) -> Mob:
  match full:
    case True{}:
      advance(m)
    case False{}:
      idle(m)

def halt(m: Mob, t: U32) -> Mob:
  match m:
    case Mob{x, y, d, gx, gy, +due, +step, speed}:
      halt.go(U32.is_ne(due, none()) && ((due - t : U32) <= (step >> 1n : U32) : U32), Mob{x, y, d, gx, gy, due, step, speed})

def shove(m: Mob) -> Mob:
  match m:
    case Mob{x, y, +d, gx, gy, _, step, speed}:
      Mob{(x - W.dx(d) - W.dx(d) : U32), (y - W.dy(d) - W.dy(d) : U32), d, gx, gy, none(), step, speed}

def burn.go(hit: Bool, i: U32, s: World) -> World:
  match hit s:
    case False{} s:
      s
    case True{} World{+t, hits, _, pf, pa, mob, +hero, fire, mail}:
      +m = halt(mob, t)
      +f = spend(fire, i)
      World{t, (hits + 1 : U32), A.pick(mob_reach(m, hero, 0), 1, ash(f)), pf, pa, shove(m), hero, f, mail}

def burn(s: World) -> World:
  match s:
    case World{+t, hits, +end, +pf, pa, +mob, hero, +fire, mail}:
      +i = burning(mob, fire)
      burn.go(U32.is_eq(end, 0) && U32.is_eq((t % 100 : U32), pf) && (i < 3 : U32), i, World{t, hits, end, pf, pa, mob, hero, fire, mail})

# 0: nothing, 1: the mage is in reach, one cell further while walking, 2: set off again.
def think.go(kind: U32, m: Mob, h: Hero, t: U32, s: World) -> World:
  match kind:
    case 0:
      s
    case 1:
      set_end(s, 1)
    case _:
      set_mob(s, plan(m, h, t))

def think(s: World) -> World:
  match s:
    case World{+t, hits, +end, pf, +pa, +mob, +hero, fire, mail}:
      on = U32.is_eq(end, 0) && U32.is_eq((t % 100 : U32), pa)
      think.go(A.pick(on, A.pick(mob_reach(mob, hero, 1), 1, A.pick(U32.is_eq(due_of(mob), none()), 2, 0)), 0), mob, hero, t,
        World{t, hits, end, pf, pa, mob, hero, fire, mail})

def expire(s: World) -> World:
  match s:
    case World{+t, hits, +end, pf, pa, mob, hero, Fire{x, y, vert, u, v, w, +until}, mail}:
      World{t, hits, A.pick(U32.is_eq(end, 0) && U32.is_eq(until, t), 2, end), pf, pa, mob, hero, Fire{x, y, vert, u, v, w, until}, mail}

# --- the clock ---

def next_at(+t: U32, phase: U32, +period: U32) -> U32:
  +r = ((t + period - phase : U32) % period : U32)
  A.pick(U32.is_eq(r, 0), t, (t + period - r : U32))

def upcoming(s: World, +t: U32) -> U32:
  match s:
    case World{_, _, _, pf, pa, +mob, Hero{_, _, _, _, hdue, cast, _, _}, Fire{x, y, vert, u, v, w, +until}, Mail{mc, _, mw, _, _}}:
      flame = A.pick((burning(mob, Fire{x, y, vert, u, v, w, until}) < 3 : U32), next_at(t, pf, 100), none())
      U32.min(U32.min(U32.min(next_at(t, pa, 100), due_of(mob)), U32.min(hdue, cast)), U32.min(U32.min(until, flame), U32.min(mc, mw)))

def event(s: World) -> World:
  expire(think(burn(mob_step(hero_step(walk_begin(cast_begin(cast_end(s))))))))

def at_time(s: World, t: U32) -> World:
  match s:
    case World{_, hits, end, pf, pa, mob, hero, fire, mail}:
      World{t, hits, end, pf, pa, mob, hero, fire, mail}

def time_of(s: World) -> U32:
  match s:
    case World{t, _, _, _, _, _, _, _, _}:
      t

def end_of(s: World) -> U32:
  match s:
    case World{_, _, end, _, _, _, _, _, _}:
      end

def hits_of(s: World) -> U32:
  match s:
    case World{_, hits, _, _, _, _, _, _, _}:
      hits

def over(s: World, n: U32, limit: U32) -> Bool:
  U32.is_ne(end_of(s), 0) || (n > limit : U32)

# Play every event after the world's time up to limit. n is the next event.
def run(fuel: Nat, stop: Bool, s: World, +n: U32, +limit: U32) -> World:
  match fuel stop:
    case 0n _:
      s
    case 1n+_ True{}:
      s
    case 1n+f False{}:
      +e = event(at_time(s, n))
      +m = upcoming(e, (n + 1 : U32))
      run(f, over(e, m, limit), e, m, limit)

def until(+s: World, +limit: U32) -> World:
  +n = upcoming(s, (time_of(s) + 1 : U32))
  run(30000n, over(s, n, limit), s, n, limit)
