import Base
import ./astar.bend as A

# d: last direction walked. lo, hi: steps ahead, 3 bits each, next one lowest. len: how many.
type Mob is Data:
  Mob{x: U32, y: U32, d: U32, lo: U32, hi: U32, len: U32, due: U32, step: U32, next: U32, speed: U32}

# The map and scratch array, charges of the three fire cells, hits, and the contact time or none.
type Env is Type:
  Env{a: Array<U32>, u: U32, v: U32, w: U32, hits: U32, end: U32}

type Duo is Type:
  Duo{m: Mob, e: Env}

type Team is Type:
  Team{ms: List<&2, Mob>, e: Env}

# Player, bottom fire cell, tick phases.
type Conf is Data:
  Conf{px: U32, py: U32, wx: U32, wy: U32, phase: U32, ai: U32}

def none() -> U32:
  4294967295

def dx(+d: U32) -> U32:
  A.pick(U32.is_eq(d, 0), 0, A.pick(U32.is_eq(d, 4), 0, A.pick((d < 4 : U32), 4294967295, 1)))

def dy(+d: U32) -> U32:
  A.pick(U32.is_eq(d, 2) || U32.is_eq(d, 6), 0, A.pick((d <= 1 : U32) || U32.is_eq(d, 7), 1, 4294967295))

# Direction of a step given sign(dx)+1 and sign(dy)+1.
def dir_of(+sx: U32, +sy: U32) -> U32:
  A.pick(U32.is_eq(sx, 0), (3 - sy : U32),
    A.pick(U32.is_eq(sx, 1), A.pick(U32.is_eq(sy, 2), 0, 4), (5 + sy : U32)))

# sign(a - b) + 1
def side(+a: U32, +b: U32) -> U32:
  A.pick((a > b : U32), 2, A.pick((a < b : U32), 0, 1))

def near(x: U32, y: U32, px: U32, py: U32) -> Bool:
  ((x - px + 1 : U32) <= 2 : U32) && ((y - py + 1 : U32) <= 2 : U32)

def at(x: U32, y: U32) -> U32:
  (y * 32 + x : U32)

def rowslot(y: U32) -> U32:
  (3072 + (y .&. 31 : U32) : U32)

type Path is Data:
  Path{lo: U32, hi: U32, len: U32}

type Found is Type:
  Found{a: Array<U32>, p: Path}

def append(+lo: U32, +hi: U32, +n: U32, +d: U32) -> Path:
  +low = (n < 10 : U32)
  +k = U32.to_nat((A.pick(low, n, (n - 10 : U32)) * 3 : U32))
  Path{A.pick(low, (lo .|. (d << k : U32) : U32), lo), A.pick(low, hi, (hi .|. (d << k : U32) : U32)), (n + 1 : U32)}

def prepend(+lo: U32, hi: U32, n: U32, d: U32) -> Path:
  Path{(((lo << 3n : U32) .&. 1073741823 : U32) .|. d : U32), ((hi << 3n : U32) .|. (lo >> 27n : U32) : U32), (n + 1 : U32)}

# Read the found path back from the goal; more than 20 steps counts as no path.
def back(fuel: Nat, done: Bool, r: Array<U32> & U32, +c: U32, +from: U32, p: Path) -> Found:
  match fuel done r p:
    case 0n _ Tuple{a, _} _:
      Found{a, Path{0, 0, 0}}
    case 1n+_ True{} Tuple{a, _} Path{lo, hi, len}:
      Found{a, Path{lo, hi, len}}
    case 1n+f False{} Tuple{a, node} Path{lo, hi, len}:
      +d = ((node >> 13n : U32) .&. 7 : U32)
      +q = (c - A.delta(d) : U32)
      back(f, U32.is_eq(q, from), a[(q .&. 1023 : U32)], q, from, prepend(lo, hi, len, d))

def full.go(r: Array<U32> & Bool, +from: U32, +goal: U32) -> Found:
  match r:
    case Tuple{a, False{}}:
      Found{a, Path{0, 0, 0}}
    case Tuple{a, True{}}:
      back(21n, U32.is_eq(from, goal), a[goal], goal, from, Path{0, 0, 0})

# Walk diagonal-then-straight while it is clear; r has the row being entered, cur the current row.
# mode 0: try a step, 1: arrived, 2: blocked, so run the full search.
def direct(fuel: Nat, mode: U32, r: Array<U32> & U32, +x: U32, +y: U32, +cur: U32, +from: U32, +gx: U32, +gy: U32, p: Path) -> Found:
  match fuel mode r p:
    case 0n _ Tuple{a, _} _:
      Found{a, Path{0, 0, 0}}
    case 1n+_ 1 Tuple{a, _} p:
      Found{a, p}
    case 1n+_ 2 Tuple{a, _} _:
      +goal = at(gx, gy)
      full.go(A.find(a, from, goal), from, goal)
    case 1n+f _ Tuple{a, +row} Path{lo, hi, len}:
      +sx = side(gx, x)
      +sy = side(gy, y)
      +nx = (x + sx - 1 : U32)
      +ny = (y + sy - 1 : U32)
      +ok = A.free(row, nx) && (U32.is_eq(sx, 1) || U32.is_eq(sy, 1) || (A.free(cur, nx) && A.free(row, x)))
      home = U32.is_eq(nx, gx) && U32.is_eq(ny, gy)
      direct(f, A.pick(ok, A.pick(home, 1, 0), 2), a[rowslot((ny + side(gy, ny) - 1 : U32))], nx, ny, row, from, gx, gy,
        append(lo, hi, len, dir_of(sx, sy)))

def route.go(r: Array<U32> & U32, +x: U32, +y: U32, +gx: U32, +gy: U32) -> Found:
  match r:
    case Tuple{a, cur}:
      same = U32.is_eq(x, gx) && U32.is_eq(y, gy)
      direct(21n, A.pick(same, 1, 0), a[rowslot((y + side(gy, y) - 1 : U32))], x, y, cur, at(x, y), gx, gy, Path{0, 0, 0})

def route(a: Array<U32>, x: U32, +y: U32, gx: U32, gy: U32) -> Found:
  route.go(a[rowslot(y)], x, y, gx, gy)

def lowbits(n: U32) -> U32:
  (n .&. 7 : U32)

# Start walking the next step of the path, or stand still when there is none.
def leave.go(idle: Bool, m: Mob, +t: U32) -> Mob:
  match idle m:
    case True{} Mob{x, y, d, _, _, _, _, step, next, speed}:
      Mob{x, y, d, 0, 0, 0, none(), step, next, speed}
    case False{} Mob{x, y, d, +lo, hi, len, _, _, next, +speed}:
      +s = A.pick(U32.is_eq((lo .&. 1 : U32), 1), (speed * 14 / 10 : U32), speed)
      Mob{x, y, d, lo, hi, len, (t + s : U32), s, next, speed}

def len_of(m: Mob) -> U32:
  match m:
    case Mob{_, _, _, _, _, len, _, _, _, _}:
      len

def due_of(m: Mob) -> U32:
  match m:
    case Mob{_, _, _, _, _, _, due, _, _, _}:
      due

def leave(+m: Mob, t: U32) -> Mob:
  leave.go(U32.is_eq(len_of(m), 0), m, t)

def plan.set(f: Found, m: Mob, u: U32, v: U32, w: U32, hits: U32, end: U32, t: U32) -> Duo:
  match f m:
    case Found{a, Path{lo, hi, len}} Mob{x, y, d, _, _, _, due, step, next, speed}:
      Duo{leave(Mob{x, y, d, lo, hi, len, due, step, next, speed}, t), Env{a, u, v, w, hits, end}}

def plan.to(m: Mob, e: Env, gx: U32, gy: U32, t: U32) -> Duo:
  match m e:
    case Mob{+x, +y, d, lo, hi, len, due, step, next, speed} Env{a, u, v, w, hits, end}:
      plan.set(route(a, x, y, gx, gy), Mob{x, y, d, lo, hi, len, due, step, next, speed}, u, v, w, hits, end, t)

# The cell next to the player to walk to: the facing one, else the first free one in server order.
# r has the wall row of candidate (gx, gy). mode 0: judge it, 1: walk there, 2: try direction i, 3: give up.
def choose(fuel: Nat, mode: U32, r: Array<U32> & U32, +i: U32, +gx: U32, +gy: U32, m: Mob, u: U32, v: U32, w: U32, hits: U32, end: U32, +px: U32, +py: U32, t: U32) -> Duo:
  match fuel mode r:
    case 0n _ Tuple{a, _}:
      Duo{leave.go(True{}, m, t), Env{a, u, v, w, hits, end}}
    case 1n+f 0 Tuple{a, +row}:
      choose(f, A.pick(A.free(row, gx), 1, A.pick(U32.is_eq(i, 8), 3, 2)), (a, row), i, gx, gy, m, u, v, w, hits, end, px, py, t)
    case 1n+_ 1 Tuple{a, _}:
      plan.to(m, Env{a, u, v, w, hits, end}, gx, gy, t)
    case 1n+f 2 Tuple{a, _}:
      +ny = (py - dy(i) : U32)
      choose(f, 0, a[rowslot(ny)], (i + 1 : U32), (px - dx(i) : U32), ny, m, u, v, w, hits, end, px, py, t)
    case 1n+_ _ Tuple{a, _}:
      Duo{leave.go(True{}, m, t), Env{a, u, v, w, hits, end}}

def plan(+m: Mob, e: Env, +px: U32, +py: U32, t: U32) -> Duo:
  match m e:
    case Mob{x, y, _, _, _, _, _, _, _, _} Env{a, u, v, w, hits, end}:
      +gx = (px + side(x, px) - 1 : U32)
      +gy = (py + side(y, py) - 1 : U32)
      choose(40n, 0, a[rowslot(gy)], 0, gx, gy, m, u, v, w, hits, end, px, py, t)

def advance(m: Mob) -> Mob:
  match m:
    case Mob{x, y, _, +lo, +hi, len, _, step, next, speed}:
      +d = lowbits(lo)
      Mob{(x + dx(d) : U32), (y + dy(d) : U32), d, ((lo >> 3n : U32) .|. ((hi .&. 7 : U32) << 27n : U32) : U32), (hi >> 3n : U32), (len - 1 : U32), none(), step, next, speed}

def stop_run(m: Mob, e: Env, t: U32) -> Duo:
  match e:
    case Env{a, u, v, w, hits, _}:
      Duo{m, Env{a, u, v, w, hits, t}}

def close(m: Mob, px: U32, py: U32) -> Bool:
  match m:
    case Mob{x, y, _, _, _, _, _, _, _, _}:
      near(x, y, px, py)

# 0: reached the player, 1: re-plan, 2: next step of the path.
def walked(kind: U32, +m: Mob, e: Env, px: U32, py: U32, t: U32) -> Duo:
  match kind:
    case 0:
      stop_run(m, e, t)
    case 1:
      plan(m, e, px, py, t)
    case _:
      Duo{leave(m, t), e}

def walk(due: Bool, m: Mob, e: Env, +px: U32, +py: U32, t: U32) -> Duo:
  match due:
    case False{}:
      Duo{m, e}
    case True{}:
      +n = advance(m)
      walked(A.pick(close(n, px, py), 0, A.pick(U32.is_eq(len_of(n), 1), 1, 2)), n, e, px, py, t)

def charge(+i: U32, u: U32, v: U32, w: U32) -> U32:
  A.pick(U32.is_eq(i, 0), u, A.pick(U32.is_eq(i, 1), v, w))

def cell_of(m: Mob, wx: U32, wy: U32) -> U32:
  match m:
    case Mob{x, y, _, _, _, _, _, _, _, _}:
      A.pick(U32.is_eq(x, wx), U32.min((y - wy : U32), 3), 3)

def halt.go(full: Bool, m: Mob) -> Mob:
  match full m:
    case True{} m:
      advance(m)
    case False{} m:
      m

def halt(+m: Mob, t: U32) -> Mob:
  match m:
    case Mob{_, _, _, _, _, _, +due, step, _, _}:
      halt.go(U32.is_ne(due, none()) && ((due - t : U32) <= (step >> 1n : U32) : U32), m)

# Pushed back up to two cells; a wall stops it. r has the row of the cell behind.
def push_back(fuel: Nat, mode: U32, r: Array<U32> & U32, m: Mob, u: U32, v: U32, w: U32, hits: U32, +t: U32) -> Duo:
  match fuel mode r m:
    case 1n+f 0 Tuple{a, row} Mob{+x, +y, +d, lo, hi, len, due, step, next, speed}:
      +bx = (x - dx(d) : U32)
      +by = (y - dy(d) : U32)
      push_back(f, A.pick(A.free(row, bx), 1, 2), (a, 0), Mob{x, y, d, lo, hi, len, due, step, next, speed}, u, v, w, hits, t)
    case 1n+f 1 Tuple{a, _} Mob{+x, +y, +d, _, _, _, _, step, next, speed}:
      +by = (y - dy(d) : U32)
      push_back(f, 0, a[rowslot((by - dy(d) : U32))], Mob{(x - dx(d) : U32), by, d, 0, 0, 0, none(), step, next, speed}, u, v, w, hits, t)
    case _ _ Tuple{a, _} Mob{x, y, d, _, _, _, _, step, _, speed}:
      Duo{Mob{x, y, d, 0, 0, 0, none(), step, (t + 20 : U32), speed}, Env{a, u, v, w, hits, none()}}

def shove(m: Mob, a: Array<U32>, u: U32, v: U32, w: U32, hits: U32, t: U32) -> Duo:
  match m:
    case Mob{x, +y, +d, lo, hi, len, due, step, next, speed}:
      push_back(4n, 0, a[rowslot((y - dy(d) : U32))], Mob{x, y, d, lo, hi, len, due, step, next, speed}, u, v, w, hits, t)

def burn(hit: Bool, +m: Mob, e: Env, +i: U32, +t: U32) -> Duo:
  match hit e:
    case False{} e:
      Duo{m, e}
    case True{} Env{a, +u, +v, +w, hits, _}:
      shove(halt(m, t), a, (u - A.pick(U32.is_eq(i, 0), 1, 0) : U32), (v - A.pick(U32.is_eq(i, 1), 1, 0) : U32),
        (w - A.pick(U32.is_eq(i, 2), 1, 0) : U32), (hits + 1 : U32), t)

def next_of(m: Mob) -> U32:
  match m:
    case Mob{_, _, _, _, _, _, _, _, next, _}:
      next

def fire(d: Duo, on: Bool, wx: U32, wy: U32, +t: U32) -> Duo:
  match d:
    case Duo{+m, Env{a, +u, +v, +w, hits, +end}}:
      +i = cell_of(m, wx, wy)
      burn(on && U32.is_eq(end, none()) && (i < 3 : U32) && (charge(i, u, v, w) > 0 : U32) && (t >= next_of(m) : U32),
        m, Env{a, u, v, w, hits, end}, i, t)

def think.go(kind: U32, m: Mob, e: Env, px: U32, py: U32, t: U32) -> Duo:
  match kind:
    case 0:
      Duo{m, e}
    case 1:
      stop_run(m, e, t)
    case _:
      plan(m, e, px, py, t)

def think(d: Duo, on: Bool, +px: U32, +py: U32, t: U32) -> Duo:
  match d:
    case Duo{+m, Env{a, u, v, w, hits, +end}}:
      idle = on && U32.is_eq(end, none()) && U32.is_eq(due_of(m), none())
      think.go(A.pick(idle, A.pick(close(m, px, py), 1, 2), 0), m, Env{a, u, v, w, hits, end}, px, py, t)

def act(live: Bool, +m: Mob, e: Env, c: Conf, +t: U32) -> Duo:
  match live c:
    case False{} _:
      Duo{m, e}
    case True{} Conf{+px, +py, wx, wy, phase, ai}:
      +now = (t % 100 : U32)
      think(fire(walk(U32.is_eq(due_of(m), t), m, e, px, py, t), U32.is_eq(now, phase), wx, wy, t), U32.is_eq(now, ai), px, py, t)

def turn(m: Mob, e: Env, c: Conf, t: U32) -> Duo:
  match e:
    case Env{a, u, v, w, hits, +end}:
      act(U32.is_eq(end, none()), m, Env{a, u, v, w, hits, end}, c, t)

# Every mob acts in turn on the same fire; done holds the ones that did, newest first.
def turns(ms: List<&2, Mob>, d: Duo, done: List<&2, Mob>, +c: Conf, +t: U32) -> Team:
  match ms d:
    case Nil{} Duo{m, e}:
      Team{m <> done, e}
    case Con{n, rest} Duo{m, e}:
      turns(rest, turn(n, e, c, t), m <> done, c, t)

def flip(ms: List<&2, Mob>, acc: List<&2, Mob>) -> List<&2, Mob>:
  match ms:
    case Nil{}:
      acc
    case Con{m, rest}:
      flip(rest, m <> acc)

def settle(r: Team) -> Team:
  match r:
    case Team{ms, e}:
      Team{flip(ms, Nil{}), e}

def round(ms: List<&2, Mob>, e: Env, +c: Conf, +t: U32) -> Team:
  match ms:
    case Nil{}:
      Team{Nil{}, e}
    case Con{m, rest}:
      settle(turns(rest, turn(m, e, c, t), Nil{}, c, t))

def soonest(ms: List<&2, Mob>, best: U32) -> U32:
  match ms:
    case Nil{}:
      best
    case Con{m, rest}:
      soonest(rest, U32.min(best, due_of(m)))

def next_at(+t: U32, phase: U32) -> U32:
  +r = ((t + 100 - phase : U32) % 100 : U32)
  A.pick(U32.is_eq(r, 0), t, (t + 100 - r : U32))

def event(+ms: List<&2, Mob>, c: Conf, +t: U32) -> U32:
  match c:
    case Conf{_, _, _, _, phase, ai}:
      soonest(ms, U32.min(next_at(t, phase), next_at(t, ai)))

type Turn is Type:
  Turn{over: Bool, t: U32, ms: List<&2, Mob>, e: Env}

# Look past time t: is the fight over, and when is the next event?
def ahead(r: Team, c: Conf, t: U32) -> Turn:
  match r:
    case Team{+ms, Env{a, u, v, w, hits, +end}}:
      +n = event(ms, c, t)
      Turn{U32.is_ne(end, none()) || (n > 14000 : U32), n, ms, Env{a, u, v, w, hits, end}}

# Answers the array and hits * 65536 + contact time, 65535 when nothing reached the player.
def play(fuel: Nat, s: Turn, +c: Conf) -> Array<U32> & U32:
  match fuel s:
    case 1n+f Turn{False{}, +t, ms, e}:
      play(f, ahead(round(ms, e, c, t), c, (t + 1 : U32)), c)
    case _ Turn{_, _, _, Env{a, _, _, _, hits, end}}:
      (a, (hits * 65536 + U32.min(end, 65535) : U32))

def fight(a: Array<U32>, ms: List<&2, Mob>, u: U32, v: U32, w: U32, +c: Conf) -> Array<U32> & U32:
  play(14002n, ahead(Team{ms, Env{a, u, v, w, 0, none()}}, c, 0), c)
