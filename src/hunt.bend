import Base
import ./astar.bend as A
import ./world.bend as W

# A mage and any number of mobs of any kind on a 32x32 piece of a real map.
# Times are ms, a cell is y*32+x, none() is "never". The array holds the map and path scratch.

# What a mob is: numbers only. hold 0: fire neither stops nor pushes it (undead, fire element).
# burnt: damage of one fire hit. worth: experience for the kill. prize: worth after what the hunt costs, 0 if it does not pay.
type Breed is Data:
  Breed{id: U32, speed: U32, range: U32, delay: U32, bite: U32, max: U32, burnt: U32, worth: U32, hold: U32, prize: U32}

# due, step, lo, hi, len: walking, as in world.bend. burn: next fire hit. swing: next attack. wait: no new path before.
type Mob is Data:
  Mob{k: Breed, x: U32, y: U32, d: U32, lo: U32, hi: U32, len: U32, due: U32, step: U32, burn: U32, swing: U32, wait: U32, awake: U32, hp: U32}

# cast: when the running cast ends. tc: what it is aimed at, see `bolt_at`. lock: no walking before. cool: no casting before.
# dex shortens every cast; at 150 there would be none left.
type Hero is Data:
  Hero{x: U32, y: U32, lo: U32, hi: U32, len: U32, due: U32, step: U32, cast: U32, tc: U32, lock: U32, hp: U32, sp: U32, cool: U32, dex: U32}

type Flame is Data:
  Flame{c: U32, n: U32, until: U32}

# Clicks in flight: a walk, a cast, a walk.
type Mail is Data:
  Mail{at1: U32, to1: U32, at2: U32, to2: U32, at3: U32, to3: U32}

type World is Data:
  World{t: U32, pf: U32, pa: U32, h: Hero, m: Mail, fs: List<&2, Flame>, ms: List<&2, Mob>}

type Env is Type:
  Env{a: Array<U32>, h: Hero, fs: List<&2, Flame>}

type Duo is Type:
  Duo{m: Mob, e: Env}

type Live is Type:
  Live{a: Array<U32>, s: World}

def none() -> U32:
  4294967295

def cx(c: U32) -> U32:
  (c .&. 31 : U32)

def cy(c: U32) -> U32:
  (c >> 5n : U32)

def dist(ax: U32, ay: U32, bx: U32, by: U32) -> U32:
  U32.max(A.gap(ax, bx), A.gap(ay, by))

def stride(d: U32, +speed: U32) -> U32:
  A.pick(U32.is_eq((d .&. 1 : U32), 1), (speed * 14 / 10 : U32), speed)

def tick_at(+t: U32, phase: U32, +period: U32) -> U32:
  +r = ((t + period - phase : U32) % period : U32)
  A.pick(U32.is_eq(r, 0), t, (t + period - r : U32))

# What a cast is aimed at, one number: a cell for a Fire Wall; for a Fire Bolt 1024 + 64 * level + which mob.
def bolt_at(k: U32, level: U32) -> U32:
  (1024 + level * 64 + k : U32)

def is_bolt(tc: U32) -> Bool:
  (tc >= 1024 : U32)

def level_of(tc: U32) -> U32:
  ((tc - 1024 : U32) / 64 : U32)

def target_of(tc: U32) -> U32:
  (tc .&. 63 : U32)

# --- fire ---

def lit(fs: List<&2, Flame>, +c: U32, +t: U32) -> Bool:
  match fs:
    case Nil{}:
      False{}
    case Con{Flame{fc, n, until}, rest}:
      (U32.is_eq(fc, c) && (n > 0 : U32) && (until > t : U32)) || lit(rest, c, t)

def spend(fs: List<&2, Flame>, +c: U32) -> List<&2, Flame>:
  match fs:
    case Nil{}:
      Nil{}
    case Con{Flame{+fc, +n, until}, rest}:
      Flame{fc, (n - A.pick(U32.is_eq(fc, c) && (n > 0 : U32), 1, 0) : U32), until} <> spend(rest, c)

def keep(on: Bool, f: Flame, fs: List<&2, Flame>) -> List<&2, Flame>:
  match on:
    case True{}:
      f <> fs
    case False{}:
      fs

# Drop spent and old flames, and the ones a new wall replaces.
def rake(fs: List<&2, Flame>, +t: U32) -> List<&2, Flame>:
  match fs:
    case Nil{}:
      Nil{}
    case Con{Flame{c, +n, +until}, rest}:
      keep((n > 0 : U32) && (until > t : U32), Flame{c, n, until}, rake(rest, t))

# Walls standing: the cells of one wall share their end time and lie side by side in the list.
def walls(fs: List<&2, Flame>, last: U32) -> U32:
  match fs:
    case Nil{}:
      0
    case Con{Flame{_, _, +until}, rest}:
      (A.pick(U32.is_eq(until, last), 0, 1) + walls(rest, until) : U32)

# The server's direction from one cell to another: straight beyond a slope of 3, else diagonal.
def bearing(+ax: U32, +ay: U32, +bx: U32, +by: U32) -> U32:
  +gx = A.gap(ax, bx)
  +gy = A.gap(ay, by)
  sx = A.pick((gy >= gx * 3 : U32) && (gy > 0 : U32), 1, W.side(bx, ax))
  sy = A.pick((gx >= gy * 3 : U32) && (gx > 0 : U32), 1, W.side(by, ay))
  A.pick(U32.is_eq(gx, 0) && U32.is_eq(gy, 0), 6, W.dir_of(sx, sy))

# Cell i of a wall aimed at c: three in a line, or five in a staircase.
def wall_cell(+d: U32, +c: U32, +i: U32) -> U32:
  straight = A.pick(U32.is_eq((d .&. 3 : U32), 0), (c + i - 1 : U32), (c + i * 32 - 32 : U32))
  +side = A.pick(U32.is_eq((d .&. 2 : U32), 2), 4294967295, 1)
  bent = A.pick(U32.is_eq(i, 0), c, A.pick(U32.is_eq(i, 1), (c + side : U32), A.pick(U32.is_eq(i, 2), (c + side + 32 : U32),
    A.pick(U32.is_eq(i, 3), (c - 32 : U32), (c - 32 - side : U32)))))
  A.pick(U32.is_eq((d .&. 1 : U32), 0), straight, bent)

# Can (gx, gy) be shot at from (x, y), with no map wall on the line? The server's own line. mode 0: go on, 1: clear, 2: blocked.
def sight(fuel: Nat, mode: U32, r: Array<U32> & U32, +x: U32, +y: U32, +gx: U32, +gy: U32, +ex: U32, +ey: U32, +down: Bool, wx: U32, +wy: U32, +w: U32) -> Array<U32> & Bool:
  match fuel mode r:
    case 1n+f 0 Tuple{a, row}:
      here = U32.is_eq(x, gx) && U32.is_eq(y, gy)
      open = A.free(row, x)
      +ax = (wx + ex : U32)
      nx = (x + A.pick((ax >= w : U32), 1, 0) : U32)
      +drop = down && (wy < ey : U32)
      +lift = Bool.not(down) && (wy + ey >= w : U32)
      +ny = A.pick(drop, (y - 1 : U32), A.pick(lift, (y + 1 : U32), y))
      nw = A.pick(down, A.pick(drop, (wy + w - ey : U32), (wy - ey : U32)), A.pick(lift, (wy + ey - w : U32), (wy + ey : U32)))
      sight(f, A.pick(here, 1, A.pick(open, 0, 2)), a[W.rowslot(ny)], nx, ny, gx, gy, ex, ey, down, A.pick((ax >= w : U32), (ax - w : U32), ax), nw, w)
    case _ 1 Tuple{a, _}:
      (a, True{})
    case _ _ Tuple{a, _}:
      (a, False{})

# The line always runs from the lower x to the higher one, as on the server.
def clear_shot(a: Array<U32>, +x: U32, +y: U32, +gx: U32, +gy: U32) -> Array<U32> & Bool:
  +flip = (gx < x : U32)
  +sx = A.pick(flip, gx, x)
  +sy = A.pick(flip, gy, y)
  +tx = A.pick(flip, x, gx)
  +ty = A.pick(flip, y, gy)
  +ex = (tx - sx : U32)
  +ey = A.gap(sy, ty)
  sight(40n, 0, a[W.rowslot(sy)], sx, sy, tx, ty, ex, ey, (ty < sy : U32), 0, 0, U32.max(ex, ey))

def as_num(r: Array<U32> & Bool) -> Array<U32> & U32:
  match r:
    case Tuple{a, b}:
      (a, A.pick(b, 1, 0))

# Cell by cell, two questions each. stage 0: r has the map row of cell i, nothing burns on a blocked cell.
# stage 1: r says whether there is a clear shot from the mage at (hx, hy); behind a map wall nothing burns.
def raise(fuel: Nat, stage: U32, r: Array<U32> & U32, open: Bool, +i: U32, +d: U32, +c: U32, +until: U32, h: Hero, +hx: U32, +hy: U32, fs: List<&2, Flame>) -> Env:
  match fuel stage r:
    case 0n _ Tuple{a, _}:
      Env{a, h, fs}
    case 1n+p 0 Tuple{a, row}:
      +f = wall_cell(d, c, i)
      raise(p, 1, as_num(clear_shot(a, cx(f), cy(f), hx, hy)), A.free(row, cx(f)), i, d, c, until, h, hx, hy, fs)
    case 1n+p _ Tuple{a, seen}:
      raise(p, 0, a[W.rowslot(cy(wall_cell(d, c, (i + 1 : U32))))], False{}, (i + 1 : U32), d, c, until, h, hx, hy,
        keep(open && U32.is_eq(seen, 1), Flame{wall_cell(d, c, i), 12, until}, fs))

# Two questions for each of the three or five cells.
def count_of(d: U32) -> Nat:
  U32.to_nat(A.pick(U32.is_eq((d .&. 1 : U32), 0), 6, 10))

# --- walking ---

def leave.go(still: Bool, m: Mob, t: U32) -> Mob:
  match still m:
    case True{} Mob{k, x, y, d, _, _, _, _, step, burn, swing, wait, awake, hp}:
      Mob{k, x, y, d, 0, 0, 0, none(), step, burn, swing, wait, awake, hp}
    case False{} Mob{Breed{id, +speed, range, delay, bite, max, burnt, worth, hold, prize}, x, y, d, +lo, hi, len, _, _, burn, swing, wait, awake, hp}:
      +s = stride(lo, speed)
      Mob{Breed{id, speed, range, delay, bite, max, burnt, worth, hold, prize}, x, y, d, lo, hi, len, (t + s : U32), s, burn, swing, wait, awake, hp}

def len_of(m: Mob) -> U32:
  match m:
    case Mob{_, _, _, _, _, _, len, _, _, _, _, _, _, _}:
      len

def leave(+m: Mob, t: U32) -> Mob:
  leave.go(U32.is_eq(len_of(m), 0), m, t)

def idle(m: Mob) -> Mob:
  leave.go(True{}, m, 0)

# With no way to go the mob gives the mage up, and looks round again only after a while.
def routed(f: W.Found, m: Mob, h: Hero, fs: List<&2, Flame>, +t: U32) -> Duo:
  match f m:
    case W.Found{a, W.Path{lo, hi, +len}} Mob{k, x, y, d, _, _, _, due, step, burn, swing, _, awake, hp}:
      Duo{leave(Mob{k, x, y, d, lo, hi, len, due, step, burn, swing, A.pick(U32.is_eq(len, 0), (t + 1000 : U32), 0), A.pick(U32.is_eq(len, 0), 0, awake), hp}, t), Env{a, h, fs}}

def set_off(m: Mob, a: Array<U32>, gx: U32, gy: U32, h: Hero, fs: List<&2, Flame>, t: U32) -> Duo:
  match m:
    case Mob{k, +x, +y, d, lo, hi, len, due, step, burn, swing, wait, awake, hp}:
      routed(W.route(a, x, y, gx, gy), Mob{k, x, y, d, lo, hi, len, due, step, burn, swing, wait, awake, hp}, h, fs, t)

# The cell next to the mage to walk to: the facing one, else the first free one in server order.
# r has the map row of candidate (gx, gy). mode 0: judge it, 1: go there, 2: try direction i, 3: give up.
def choose(fuel: Nat, mode: U32, r: Array<U32> & U32, +i: U32, +gx: U32, gy: U32, +px: U32, +py: U32, m: Mob, h: Hero, fs: List<&2, Flame>, t: U32) -> Duo:
  match fuel mode r:
    case 0n _ Tuple{a, _}:
      Duo{idle(m), Env{a, h, fs}}
    case 1n+f 0 Tuple{a, +row}:
      choose(f, A.pick(A.free(row, gx), 1, A.pick(U32.is_eq(i, 8), 3, 2)), (a, row), i, gx, gy, px, py, m, h, fs, t)
    case 1n+_ 1 Tuple{a, _}:
      set_off(m, a, gx, gy, h, fs, t)
    case 1n+f 2 Tuple{a, _}:
      +ny = (py - W.dy(i) : U32)
      choose(f, 0, a[W.rowslot(ny)], (i + 1 : U32), (px - W.dx(i) : U32), ny, px, py, m, h, fs, t)
    case 1n+_ _ Tuple{a, _}:
      Duo{idle(m), Env{a, h, fs}}

def chase(m: Mob, e: Env, t: U32) -> Duo:
  match m e:
    case Mob{k, +x, +y, d, lo, hi, len, due, step, burn, swing, wait, awake, hp} Env{a, Hero{+px, +py, hlo, hhi, hlen, hdue, hstep, cast, tc, lock, hhp, sp, cool, dex}, fs}:
      gx = (px + W.side(x, px) - 1 : U32)
      +gy = (py + W.side(y, py) - 1 : U32)
      choose(40n, 0, a[W.rowslot(gy)], 0, gx, gy, px, py, Mob{k, x, y, d, lo, hi, len, due, step, burn, swing, wait, awake, hp},
        Hero{px, py, hlo, hhi, hlen, hdue, hstep, cast, tc, lock, hhp, sp, cool, dex}, fs, t)

def advance(m: Mob) -> Mob:
  match m:
    case Mob{k, x, y, _, +lo, +hi, len, _, step, burn, swing, wait, awake, hp}:
      +d = (lo .&. 7 : U32)
      Mob{k, (x + W.dx(d) : U32), (y + W.dy(d) : U32), d, ((lo >> 3n : U32) .|. ((hi .&. 7 : U32) << 27n : U32) : U32), (hi >> 3n : U32), (len - 1 : U32), none(), step, burn, swing, wait, awake, hp}

# After a change of cell: when does the fire here hit next? Never, for a dead mob. pf is the phase of the fire clock.
# The server looks at the fire every 100 ms, so a fast mob may finish a step, and strike, before it flies
# back. What fire cannot stop takes five hits per look; here that is one every 20 ms.
def feel(m: Mob, fs: List<&2, Flame>, +t: U32, +pf: U32) -> Mob:
  match m:
    case Mob{Breed{id, speed, range, delay, bite, max, burnt, worth, +hold, prize}, +x, +y, d, lo, hi, len, due, step, _, swing, wait, awake, +hp}:
      beat = A.pick(U32.is_eq(hold, 1), tick_at(t, pf, 100), tick_at(t, (pf % 20 : U32), 20))
      Mob{Breed{id, speed, range, delay, bite, max, burnt, worth, hold, prize}, x, y, d, lo, hi, len, due, step, A.pick((hp > 0 : U32) && lit(fs, W.at(x, y), t), beat, none()), swing, wait, awake, hp}

# --- attacks ---

def struck(h: Hero, bite: U32) -> Hero:
  match h:
    case Hero{x, y, lo, hi, len, due, step, _, tc, lock, +hp, sp, cool, dex}:
      Hero{x, y, lo, hi, len, due, step, none(), tc, lock, (hp - U32.min(hp, bite) : U32), sp, cool, dex}

# The mob stands still; if its attack is ready the mage is hit and loses the cast.
def attack.go(ready: Bool, m: Mob, e: Env, t: U32) -> Duo:
  match ready m e:
    case True{} Mob{Breed{id, speed, range, +delay, +bite, max, burnt, worth, hold, prize}, x, y, d, lo, hi, len, due, step, burn, _, wait, awake, hp} Env{a, h, fs}:
      Duo{Mob{Breed{id, speed, range, delay, bite, max, burnt, worth, hold, prize}, x, y, d, lo, hi, len, due, step, burn, (t + delay : U32), wait, awake, hp}, Env{a, struck(h, bite), fs}}
    case False{} m e:
      Duo{m, e}

def swing_of(m: Mob) -> U32:
  match m:
    case Mob{_, _, _, _, _, _, _, _, _, _, swing, _, _, _}:
      swing

def attack(+m: Mob, e: Env, +t: U32) -> Duo:
  attack.go((t >= swing_of(m) : U32), idle(m), e, t)

# --- one mob at one moment ---

def awake_of(m: Mob) -> U32:
  match m:
    case Mob{_, _, _, _, _, _, _, _, _, _, _, _, awake, _}:
      awake

def wake(m: Mob) -> Mob:
  match m:
    case Mob{k, x, y, d, lo, hi, len, due, step, burn, swing, wait, _, hp}:
      Mob{k, x, y, d, lo, hi, len, due, step, burn, swing, wait, 1, hp}

def judged.go(seen: Bool, awake: Bool, go: Bool, m: Mob, e: Env, t: U32) -> Duo:
  match seen awake go:
    case True{} True{} _:
      attack(m, e, t)
    case True{} False{} True{}:
      chase(wake(m), e, t)
    case False{} True{} True{}:
      chase(m, e, t)
    case _ _ _:
      Duo{m, e}

# The AI has looked at the mage. near: close enough to attack, or to notice when asleep.
def judged(r: Array<U32> & Bool, +m: Mob, h: Hero, fs: List<&2, Flame>, go: Bool, t: U32) -> Duo:
  match r:
    case Tuple{a, seen}:
      judged.go(seen, U32.is_eq(awake_of(m), 1), go, m, Env{a, h, fs}, t)

def think.go(look: Bool, m: Mob, e: Env, x: U32, y: U32, go: Bool, t: U32) -> Duo:
  match look e:
    case True{} Env{a, Hero{+px, +py, lo, hi, len, due, step, cast, tc, lock, hp, sp, cool, dex}, fs}:
      judged(clear_shot(a, x, y, px, py), m, Hero{px, py, lo, hi, len, due, step, cast, tc, lock, hp, sp, cool, dex}, fs, go, t)
    case False{} Env{a, h, fs}:
      judged((a, False{}), m, h, fs, go, t)

# Every 100 ms: attack what is in reach, one cell further when it walks; wake up; set off again.
def think(on: Bool, m: Mob, e: Env, +t: U32) -> Duo:
  match on m e:
    case False{} m e:
      Duo{m, e}
    case True{} Mob{Breed{id, speed, +range, delay, bite, max, burnt, worth, hold, prize}, +x, +y, d, lo, hi, len, +due, step, burn, swing, +wait, +awake, hp} Env{a, Hero{+px, +py, hlo, hhi, +hlen, hdue, hstep, cast, tc, lock, hhp, sp, cool, dex}, fs}:
      far = dist(x, y, px, py)
      reach = A.pick(U32.is_eq(awake, 1), (range + U32.min(hlen, 1) : U32), 10)
      think.go((far <= reach : U32), Mob{Breed{id, speed, range, delay, bite, max, burnt, worth, hold, prize}, x, y, d, lo, hi, len, due, step, burn, swing, wait, awake, hp},
        Env{a, Hero{px, py, hlo, hhi, hlen, hdue, hstep, cast, tc, lock, hhp, sp, cool, dex}, fs}, x, y, U32.is_eq(due, none()) && (t >= wait : U32), t)

def close(m: Mob, h: Hero) -> Bool:
  match m h:
    case Mob{_, x, y, _, _, _, _, _, _, _, _, _, _, _} Hero{px, py, _, _, _, _, _, _, _, _, _, _, _, _}:
      (dist(x, y, px, py) <= 1 : U32)

# 0: next to the mage, 1: re-plan one cell before the end, 2: next step.
def walked(kind: U32, m: Mob, e: Env, t: U32) -> Duo:
  match kind:
    case 0:
      attack(m, e, t)
    case 1:
      chase(m, e, t)
    case _:
      Duo{leave(m, t), e}

def walk(due: Bool, m: Mob, e: Env, +t: U32, pf: U32) -> Duo:
  match due e:
    case False{} e:
      Duo{m, e}
    case True{} Env{a, +h, +fs}:
      +n = feel(advance(m), fs, t, pf)
      walked(A.pick(close(n, h), 0, A.pick(U32.is_eq(len_of(n), 1), 1, 2)), n, Env{a, h, fs}, t)

# Pushed back up to two cells, a wall stops it. r has the row of the cell behind.
def shove(fuel: Nat, mode: U32, r: Array<U32> & U32, m: Mob, h: Hero, +fs: List<&2, Flame>, t: U32, pf: U32) -> Duo:
  match fuel mode r m:
    case 1n+f 0 Tuple{a, row} Mob{k, +x, y, +d, lo, hi, len, due, step, burn, swing, wait, awake, hp}:
      shove(f, A.pick(A.free(row, (x - W.dx(d) : U32)), 1, 2), (a, 0), Mob{k, x, y, d, lo, hi, len, due, step, burn, swing, wait, awake, hp}, h, fs, t, pf)
    case 1n+f 1 Tuple{a, _} Mob{k, x, y, +d, lo, hi, len, due, step, burn, swing, wait, awake, hp}:
      +by = (y - W.dy(d) : U32)
      shove(f, 0, a[W.rowslot((by - W.dy(d) : U32))], Mob{k, (x - W.dx(d) : U32), by, d, lo, hi, len, due, step, burn, swing, wait, awake, hp}, h, fs, t, pf)
    case _ _ Tuple{a, _} m:
      Duo{feel(idle(m), fs, (t + 1 : U32), pf), Env{a, h, fs}}

def halt.go(full: Bool, m: Mob) -> Mob:
  match full:
    case True{}:
      advance(m)
    case False{}:
      m

# A stopped mob finishes a step that is at least half done.
def halt(m: Mob, t: U32) -> Mob:
  match m:
    case Mob{k, x, y, d, lo, hi, len, +due, +step, burn, swing, wait, awake, hp}:
      halt.go(U32.is_ne(due, none()) && ((due - t : U32) <= (step >> 1n : U32) : U32), Mob{k, x, y, d, lo, hi, len, due, step, burn, swing, wait, awake, hp})

def row_behind(m: Mob) -> U32:
  match m:
    case Mob{_, _, y, d, _, _, _, _, _, _, _, _, _, _}:
      W.rowslot((y - W.dy(d) : U32))

def pushed(d: Duo, t: U32, pf: U32) -> Duo:
  match d:
    case Duo{+m, Env{a, h, fs}}:
      shove(5n, 0, a[row_behind(m)], m, h, fs, t, pf)

# A step finished under fire may bring the mob next to the mage, and then it strikes first.
def lunge(near: Bool, m: Mob, e: Env, t: U32) -> Duo:
  match near:
    case True{}:
      attack(m, e, t)
    case False{}:
      Duo{m, e}

def scorch.go(hold: Bool, m: Mob, e: Env, +t: U32, pf: U32) -> Duo:
  match hold e:
    case True{} Env{a, +h, fs}:
      +n = halt(m, t)
      pushed(lunge(close(n, h), n, Env{a, h, fs}, t), t, pf)
    case False{} Env{a, h, +fs}:
      Duo{feel(m, fs, (t + 1 : U32), pf), Env{a, h, fs}}

def scorch.lit(on: Bool, hold: U32, m: Mob, left: U32, c: U32, e: Env, t: U32, pf: U32) -> Duo:
  match on m e:
    case False{} m e:
      Duo{m, e}
    case True{} Mob{k, x, y, d, lo, hi, len, due, step, burn, swing, wait, awake, _} Env{a, h, fs}:
      scorch.go(U32.is_eq(hold, 1), Mob{k, x, y, d, lo, hi, len, due, step, burn, swing, wait, awake, left}, Env{a, h, spend(fs, c)}, t, pf)

def scorch(on: Bool, m: Mob, e: Env, +t: U32, pf: U32) -> Duo:
  match on m e:
    case False{} m e:
      Duo{m, e}
    case True{} Mob{Breed{id, speed, range, delay, bite, max, +burnt, worth, +hold, prize}, +x, +y, d, lo, hi, len, due, step, _, swing, wait, _, +hp} Env{a, h, +fs}:
      +c = W.at(x, y)
      left = (hp - U32.min(hp, burnt) : U32)
      scorch.lit(lit(fs, c, t), hold, Mob{Breed{id, speed, range, delay, bite, max, burnt, worth, hold, prize}, x, y, d, lo, hi, len, due, step, none(), swing, wait, 1, hp}, left, c, Env{a, h, fs}, t, pf)

# The flame may have been spent by another mob a moment ago.
def burn_of(m: Mob) -> U32:
  match m:
    case Mob{_, _, _, _, _, _, _, _, _, burn, _, _, _, _}:
      burn

def due_of(m: Mob) -> U32:
  match m:
    case Mob{_, _, _, _, _, _, _, due, _, _, _, _, _, _}:
      due

def hp_of(m: Mob) -> U32:
  match m:
    case Mob{_, _, _, _, _, _, _, _, _, _, _, _, _, hp}:
      hp

# A dead mob keeps the time of its death in `wait`.
def bury(m: Mob, t: U32) -> Mob:
  match m:
    case Mob{k, x, y, d, _, _, _, _, step, _, _, _, _, _}:
      Mob{k, x, y, d, 0, 0, 0, none(), step, none(), none(), t, 0, 0}

def after_fire.go(dead: Bool, ai: Bool, m: Mob, e: Env, t: U32) -> Duo:
  match dead:
    case True{}:
      Duo{bury(m, t), e}
    case False{}:
      think(ai, m, e, t)

def after_fire(d: Duo, ai: Bool, t: U32) -> Duo:
  match d:
    case Duo{+m, e}:
      after_fire.go(U32.is_eq(hp_of(m), 0), ai, m, e, t)

def after_walk(d: Duo, ai: Bool, +t: U32, pf: U32) -> Duo:
  match d:
    case Duo{+m, e}:
      after_fire(scorch(U32.is_eq(burn_of(m), t), m, e, t, pf), ai, t)

def turn(alive: Bool, +m: Mob, e: Env, ai: Bool, +t: U32, +pf: U32) -> Duo:
  match alive:
    case False{}:
      Duo{m, e}
    case True{}:
      after_walk(walk(U32.is_eq(due_of(m), t), m, e, t, pf), ai, t, pf)

# --- the mage ---

# SP for one Fire Wall, spent when the cast ends. SP does not come back during a hunt.
def fw_cost() -> U32:
  40

# Fire Bolt of a level: SP, and the wait before the next cast. Cast times before DEX: 650 for Fire Wall 10 and 700 a level here.
def cost_of(+tc: U32) -> U32:
  A.pick(is_bolt(tc), (10 + level_of(tc) * 2 : U32), fw_cost())

def cooldown(+tc: U32) -> U32:
  A.pick(is_bolt(tc), (800 + level_of(tc) * 200 : U32), 0)

def cast_time(+tc: U32, dex: U32) -> U32:
  (A.pick(is_bolt(tc), (level_of(tc) * 700 : U32), 650) * (150 - U32.min(dex, 149) : U32) / 150 : U32)

def bolt_range() -> U32:
  9

# Where mob k is, and whether it lives.
type Spot is Data:
  Spot{x: U32, y: U32, alive: Bool}

def spot(n: Nat, ms: List<&2, Mob>) -> Spot:
  match n ms:
    case _ Nil{}:
      Spot{0, 0, False{}}
    case 0n Con{Mob{_, x, y, _, _, _, _, _, _, _, _, _, _, hp}, _}:
      Spot{x, y, (hp > 0 : U32)}
    case 1n+p Con{_, rest}:
      spot(p, rest)

def reachable(s: Spot, x: U32, y: U32) -> Bool:
  match s:
    case Spot{mx, my, alive}:
      alive && (dist(mx, my, x, y) <= bolt_range() : U32)

# May a bolt at tc be cast from (x, y), as far as distance goes?
def in_range(tc: U32, ms: List<&2, Mob>, x: U32, y: U32) -> Bool:
  reachable(spot(U32.to_nat(target_of(tc)), ms), x, y)

def with_hero(s: World, h: Hero, m: Mail) -> World:
  match s:
    case World{t, pf, pa, _, _, fs, ms}:
      World{t, pf, pa, h, m, fs, ms}

def feel_all(ms: List<&2, Mob>, +fs: List<&2, Flame>, +t: U32, +pf: U32) -> List<&2, Mob>:
  match ms:
    case Nil{}:
      Nil{}
    case Con{m, rest}:
      feel(m, fs, t, pf) <> feel_all(rest, fs, t, pf)

def built(e: Env, +t: U32, +pf: U32, pa: U32, m: Mail, ms: List<&2, Mob>) -> Live:
  match e:
    case Env{a, h, +fs}:
      Live{a, World{t, pf, pa, h, m, fs, feel_all(ms, fs, t, pf)}}

# A bolt takes the health at once: a hit a level, each twice as strong as one of a Fire Wall. The mob stops on
# the nearest cell and wakes up, but is not thrown back.
def pierce.go(dead: Bool, m: Mob, fs: List<&2, Flame>, +t: U32, pf: U32) -> Mob:
  match dead:
    case True{}:
      bury(m, t)
    case False{}:
      feel(idle(halt(m, t)), fs, t, pf)

def pierce(m: Mob, level: U32, +fs: List<&2, Flame>, +t: U32, pf: U32) -> Mob:
  match m:
    case Mob{Breed{id, speed, range, delay, bite, max, +burnt, worth, hold, prize}, x, y, d, lo, hi, len, due, step, burn, swing, wait, _, +hp}:
      +left = (hp - U32.min(hp, (burnt * 2 * level : U32)) : U32)
      pierce.go(U32.is_eq(left, 0), Mob{Breed{id, speed, range, delay, bite, max, burnt, worth, hold, prize}, x, y, d, lo, hi, len, due, step, burn, swing, wait, 1, left}, fs, t, pf)

def pierce_at(n: Nat, ms: List<&2, Mob>, level: U32, fs: List<&2, Flame>, t: U32, pf: U32) -> List<&2, Mob>:
  match n ms:
    case _ Nil{}:
      Nil{}
    case 0n Con{m, rest}:
      pierce(m, level, fs, t, pf) <> rest
    case 1n+p Con{m, rest}:
      m <> pierce_at(p, rest, level, fs, t, pf)

def struck_by(ok: Bool, +tc: U32, ms: List<&2, Mob>, fs: List<&2, Flame>, t: U32, pf: U32) -> List<&2, Mob>:
  match ok:
    case False{}:
      ms
    case True{}:
      pierce_at(U32.to_nat(target_of(tc)), ms, level_of(tc), fs, t, pf)

# The bolt lands if the mob is alive, near enough and in clear shot; a bolt that fails costs no SP.
def bolt_lands(r: Array<U32> & Bool, near: Bool, s: World) -> Live:
  match r s:
    case Tuple{a, seen} World{+t, +pf, pa, Hero{x, y, lo, hi, len, due, step, _, +tc, _, hp, +sp, cool, dex}, m, +fs, +ms}:
      +ok = seen && near
      Live{a, World{t, pf, pa, Hero{x, y, lo, hi, len, due, step, none(), tc, (t + 300 : U32), hp, (sp - A.pick(ok, U32.min(sp, cost_of(tc)), 0) : U32), A.pick(ok, (t + cooldown(tc) : U32), cool), dex}, m, fs,
        struck_by(ok, tc, ms, fs, t, pf)}}

def bolt_flies(to: Spot, a: Array<U32>, s: World) -> Live:
  match to s:
    case Spot{+mx, +my, alive} World{t, pf, pa, Hero{+x, +y, lo, hi, len, due, step, cast, tc, lock, hp, sp, cool, dex}, m, fs, ms}:
      bolt_lands(clear_shot(a, x, y, mx, my), alive && (dist(mx, my, x, y) <= bolt_range() : U32), World{t, pf, pa, Hero{x, y, lo, hi, len, due, step, cast, tc, lock, hp, sp, cool, dex}, m, fs, ms})

def bolt_end(a: Array<U32>, s: World) -> Live:
  match s:
    case World{t, pf, pa, Hero{x, y, lo, hi, len, due, step, cast, +tc, lock, hp, sp, cool, dex}, m, fs, +ms}:
      bolt_flies(spot(U32.to_nat(target_of(tc)), ms), a, World{t, pf, pa, Hero{x, y, lo, hi, len, due, step, cast, tc, lock, hp, sp, cool, dex}, m, fs, ms})

def wall_end(a: Array<U32>, s: World) -> Live:
  match s:
    case World{+t, pf, pa, Hero{+x, +y, lo, hi, len, due, step, _, +tc, _, hp, +sp, cool, dex}, m, fs, ms}:
      +d = bearing(x, y, cx(tc), cy(tc))
      built(raise(count_of(d), 0, a[W.rowslot(cy(wall_cell(d, tc, 0)))], False{}, 0, d, tc, (t + 14000 : U32),
        Hero{x, y, lo, hi, len, due, step, none(), tc, (t + 300 : U32), hp, (sp - U32.min(sp, fw_cost()) : U32), cool, dex}, x, y, rake(fs, t)), t, pf, pa, m, ms)

def tc_of(s: World) -> U32:
  match s:
    case World{_, _, _, Hero{_, _, _, _, _, _, _, _, tc, _, _, _, _, _}, _, _, _}:
      tc

# 0: no cast ends now, 1: a Fire Wall, 2: a bolt.
def cast_end.go(kind: U32, a: Array<U32>, s: World) -> Live:
  match kind:
    case 0:
      Live{a, s}
    case 1:
      wall_end(a, s)
    case _:
      bolt_end(a, s)

def cast_end(on: Bool, a: Array<U32>, +s: World) -> Live:
  cast_end.go(A.pick(on, A.pick(is_bolt(tc_of(s)), 2, 1), 0), a, s)

# seen: a clear shot at the target of a bolt; without one the server does not even begin.
def begin_cast(on: Bool, s: World, seen: Bool) -> World:
  match on s:
    case False{} s:
      s
    case True{} World{+t, pf, pa, Hero{+x, +y, lo, hi, len, due, step, +cast, tc, lock, hp, +sp, +cool, +dex}, Mail{at1, to1, at2, +to2, at3, to3}, +fs, +ms}:
      +able = A.pick(is_bolt(to2), A.pick(seen && in_range(to2, ms, x, y), 1, 0), A.pick((walls(rake(fs, t), 0) < 3 : U32), 1, 0))
      +free = U32.is_eq(cast, none()) && U32.is_eq(able, 1) && (sp >= cost_of(to2) : U32) && (t >= cool : U32)
      World{t, pf, pa, Hero{x, y, A.pick(free, 0, lo), A.pick(free, 0, hi), A.pick(free, 0, len), A.pick(free, none(), due), step,
        A.pick(free, (t + cast_time(to2, dex) : U32), cast), A.pick(free, to2, tc), lock, hp, sp, cool, dex}, Mail{at1, to1, none(), to2, at3, to3}, fs, ms}

def hero_speed() -> U32:
  150

def paced(x: U32, y: U32, +lo: U32, hi: U32, +len: U32, cast: U32, tc: U32, lock: U32, hp: U32, sp: U32, cool: U32, dex: U32, t: U32) -> Hero:
  +s = stride(lo, hero_speed())
  Hero{x, y, lo, hi, len, A.pick(U32.is_eq(len, 0), none(), (t + s : U32)), s, cast, tc, lock, hp, sp, cool, dex}

def hero_off(f: W.Found, s: World) -> Live:
  match f s:
    case W.Found{a, W.Path{lo, hi, len}} World{+t, pf, pa, Hero{x, y, _, _, _, _, _, cast, tc, lock, hp, sp, cool, dex}, m, fs, ms}:
      Live{a, World{t, pf, pa, paced(x, y, lo, hi, len, cast, tc, lock, hp, sp, cool, dex, t), m, fs, ms}}

# 0: nothing, 1: walk to the cell `to`.
def begin_walk(kind: U32, a: Array<U32>, s: World, x: U32, y: U32, +to: U32) -> Live:
  match kind:
    case 0:
      Live{a, s}
    case _:
      hero_off(W.route(a, x, y, cx(to), cy(to)), s)

# A walk click is lost while casting and waits for the lock after it. Slot 1 or 3 of the mail.
def walk_click(on: Bool, l: Live) -> Live:
  match on l:
    case _ Live{a, World{+t, pf, pa, Hero{+x, +y, lo, hi, len, due, step, +cast, tc, +lock, hp, sp, cool, dex}, Mail{+at1, +to1, at2, to2, +at3, +to3}, fs, ms}}:
      +first = U32.is_eq(at1, t)
      +now = first || U32.is_eq(at3, t)
      wait = now && U32.is_eq(cast, none()) && (t < lock : U32)
      +after = A.pick(wait, lock, none())
      go = A.pick(now && U32.is_eq(cast, none()) && (t >= lock : U32), 1, 0)
      begin_walk(go, a, World{t, pf, pa, Hero{x, y, lo, hi, len, due, step, cast, tc, lock, hp, sp, cool, dex},
        Mail{A.pick(first, after, at1), to1, at2, to2, A.pick(Bool.not(first) && now, after, at3), to3}, fs, ms}, x, y, A.pick(first, to1, to3))

def hero_step(on: Bool, s: World) -> World:
  match on s:
    case False{} s:
      s
    case True{} World{+t, pf, pa, Hero{x, y, +lo, +hi, len, _, _, cast, tc, lock, hp, sp, cool, dex}, m, fs, ms}:
      +d = (lo .&. 7 : U32)
      World{t, pf, pa, paced((x + W.dx(d) : U32), (y + W.dy(d) : U32), ((lo >> 3n : U32) .|. ((hi .&. 7 : U32) << 27n : U32) : U32), (hi >> 3n : U32), (len - 1 : U32), cast, tc, lock, hp, sp, cool, dex, t), m, fs, ms}

def cast_due(s: World) -> Bool:
  match s:
    case World{t, _, _, Hero{_, _, _, _, _, _, _, cast, _, _, _, _, _, _}, _, _, _}:
      U32.is_eq(cast, t)

def step_due(s: World) -> Bool:
  match s:
    case World{t, _, _, Hero{_, _, _, _, _, due, _, _, _, _, _, _, _, _}, _, _, _}:
      U32.is_eq(due, t)

def click_due(s: World) -> Bool:
  match s:
    case World{t, _, _, _, Mail{_, _, at2, _, _, _}, _, _}:
      U32.is_eq(at2, t)

def seen_from(to: Spot, a: Array<U32>, x: U32, y: U32) -> Array<U32> & Bool:
  match to:
    case Spot{mx, my, _}:
      clear_shot(a, x, y, mx, my)

# Is there a clear shot from (x, y) at the target of the bolt tc?
def bolt_sees(a: Array<U32>, tc: U32, ms: List<&2, Mob>, x: U32, y: U32) -> Array<U32> & Bool:
  seen_from(spot(U32.to_nat(target_of(tc)), ms), a, x, y)

def click_sees(bolt: Bool, a: Array<U32>, s: World) -> Array<U32> & Bool:
  match bolt s:
    case True{} World{_, _, _, Hero{x, y, _, _, _, _, _, _, _, _, _, _, _, _}, Mail{_, _, _, to2, _, _}, _, ms}:
      bolt_sees(a, to2, ms, x, y)
    case False{} _:
      (a, True{})

def bolt_click(s: World) -> Bool:
  match s:
    case World{_, _, _, _, Mail{_, _, _, to2, _, _}, _, _}:
      is_bolt(to2)

def clicked(r: Array<U32> & Bool, on: Bool, s: World) -> Live:
  match r:
    case Tuple{a, seen}:
      walk_click(True{}, Live{a, begin_cast(on, s, seen)})

def hero_moves(l: Live) -> Live:
  match l:
    case Live{a, +s}:
      +n = hero_step(step_due(s), s)
      +on = click_due(n)
      clicked(click_sees(on && bolt_click(n), a, n), on, n)

def hero_turn(a: Array<U32>, +s: World) -> Live:
  hero_moves(cast_end(cast_due(s), a, s))

# --- everyone ---

type Team is Type:
  Team{ms: List<&2, Mob>, e: Env}

def join(m: Mob, r: Team) -> Team:
  match r:
    case Team{ms, e}:
      Team{m <> ms, e}

def flip(ms: List<&2, Mob>, acc: List<&2, Mob>) -> List<&2, Mob>:
  match ms:
    case Nil{}:
      acc
    case Con{m, rest}:
      flip(rest, m <> acc)

# done holds the mobs that have acted, newest first; d the last of them with the shared state.
def turns(ms: List<&2, Mob>, d: Duo, done: List<&2, Mob>, +ai: Bool, +t: U32, +pf: U32) -> Team:
  match ms d:
    case Nil{} Duo{m, e}:
      Team{flip(m <> done, Nil{}), e}
    case Con{+n, rest} Duo{m, e}:
      turns(rest, turn((hp_of(n) > 0 : U32), n, e, ai, t, pf), m <> done, ai, t, pf)

def round(ms: List<&2, Mob>, e: Env, +ai: Bool, +t: U32, +pf: U32) -> Team:
  match ms:
    case Nil{}:
      Team{Nil{}, e}
    case Con{+m, rest}:
      turns(rest, turn((hp_of(m) > 0 : U32), m, e, ai, t, pf), Nil{}, ai, t, pf)

def gather(r: Team, t: U32, pf: U32, pa: U32, m: Mail) -> Live:
  match r:
    case Team{ms, Env{a, h, fs}}:
      Live{a, World{t, pf, pa, h, m, fs, ms}}

def mobs_turn(l: Live) -> Live:
  match l:
    case Live{a, World{+t, +pf, +pa, h, m, fs, ms}}:
      gather(round(ms, Env{a, h, fs}, U32.is_eq((t % 100 : U32), pa), t, pf), t, pf, pa, m)

def soonest(ms: List<&2, Mob>, best: U32) -> U32:
  match ms:
    case Nil{}:
      best
    case Con{+m, rest}:
      soonest(rest, U32.min(best, U32.min(due_of(m), burn_of(m))))

# The next moment, from t on, when anything happens.
def upcoming(s: World, t: U32) -> U32:
  match s:
    case World{_, _, pa, Hero{_, _, _, _, _, due, _, cast, _, _, _, _, _, _}, Mail{at1, _, at2, _, at3, _}, _, ms}:
      soonest(ms, U32.min(U32.min(tick_at(t, pa, 100), U32.min(due, cast)), U32.min(at1, U32.min(at2, at3))))

def at_time(s: World, t: U32) -> World:
  match s:
    case World{_, pf, pa, h, m, fs, ms}:
      World{t, pf, pa, h, m, fs, ms}

def time_of(s: World) -> U32:
  match s:
    case World{t, _, _, _, _, _, _}:
      t

def health(s: World) -> U32:
  match s:
    case World{_, _, _, Hero{_, _, _, _, _, _, _, _, _, _, hp, sp, cool, dex}, _, _, _}:
      hp

type Turn is Type:
  Turn{over: Bool, n: U32, l: Live}

def ahead(l: Live, limit: U32) -> Turn:
  match l:
    case Live{a, +s}:
      +n = upcoming(s, (time_of(s) + 1 : U32))
      Turn{(n > limit : U32) || U32.is_eq(health(s), 0), n, Live{a, s}}

def event(a: Array<U32>, s: World, n: U32) -> Live:
  mobs_turn(hero_turn(a, at_time(s, n)))

# Play every event up to limit, or until the mage falls.
def run(fuel: Nat, r: Turn, +limit: U32) -> Live:
  match fuel r:
    case 0n Turn{_, _, l}:
      l
    case 1n+_ Turn{True{}, _, l}:
      l
    case 1n+f Turn{False{}, n, Live{a, s}}:
      run(f, ahead(event(a, s, n), limit), limit)

def until(a: Array<U32>, s: World, +limit: U32) -> Live:
  run(60000n, ahead(Live{a, s}, limit), limit)

# What the fight has brought: each mob counts by the share of its health that is gone.
def gain(ms: List<&2, Mob>) -> U32:
  match ms:
    case Nil{}:
      0
    case Con{Mob{Breed{_, _, _, _, _, +max, _, worth, _, _}, _, _, _, _, _, _, _, _, _, _, _, _, hp}, rest}:
      ((max - hp : U32) * worth / max + gain(rest) : U32)

def max_of(k: Breed) -> U32:
  match k:
    case Breed{_, _, _, _, _, max, _, _, _, _}:
      max
