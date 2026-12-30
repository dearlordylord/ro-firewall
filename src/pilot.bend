import Base
import ./astar.bend as A
import ./world.bend as W
import ./hunt.bend as H
import ./agent.bend as G

# The hunter: a fixed rule, and a search that tries many next moves and lets the rule play on after each.

# Clicks and when to send them, counted from now: a walk, a cast, a walk. none() is "no click".
type Plan is Data:
  Plan{c1: U32, to1: U32, c2: U32, to2: U32, c3: U32, to3: U32}

type Planned is Type:
  Planned{a: Array<U32>, p: Plan}

def rest() -> Plan:
  Plan{H.none(), 0, H.none(), 0, H.none(), 0}

# The cell n steps away, kept inside the window.
def hold_in(+v: U32) -> U32:
  A.pick((v > 2147483647 : U32), 1, U32.max(1, U32.min(v, 30)))

def off(+c: U32, +d: U32, +n: U32) -> U32:
  W.at(hold_in((H.cx(c) + W.dx(d) * n : U32)), hold_in((H.cy(c) + W.dy(d) * n : U32)))

# --- the rule ---

# The nearest mob of some sort: how long until it arrives, where it is, how fast it goes, and
# (tx, ty), where it will next choose its way: one step before the end of its present path.
type Near is Data:
  Near{eta: U32, x: U32, y: U32, speed: U32, tx: U32, ty: U32}

def nearer(a: Near, b: Near) -> Near:
  match a b:
    case Near{+ea, xa, ya, sa, ta, ua} Near{+eb, xb, yb, sb, tb, ub}:
      +c = (ea <= eb : U32)
      Near{A.pick(c, ea, eb), A.pick(c, xa, xb), A.pick(c, ya, yb), A.pick(c, sa, sb), A.pick(c, ta, tb), A.pick(c, ua, ub)}

# The cell n steps down a packed path.
def down(n: Nat, c: U32, +lo: U32, +hi: U32) -> U32:
  match n:
    case 0n:
      c
    case 1n+p:
      down(p, off(c, (lo .&. 7 : U32), 1), ((lo >> 3n : U32) .|. ((hi .&. 7 : U32) << 27n : U32) : U32), (hi >> 3n : U32))

# sort 0: awake and fighting hand to hand, 1: awake and shooting, 2: asleep and worth hunting.
def nearest(ms: List<&2, H.Mob>, +sort: U32, +px: U32, +py: U32) -> Near:
  match ms:
    case Nil{}:
      Near{H.none(), 0, 0, 0, 0, 0}
    case Con{H.Mob{H.Breed{_, +speed, +range, _, _, _, _, _, _, prize}, +x, +y, _, lo, hi, len, _, _, _, _, _, awake, hp}, rest}:
      kind = A.pick(U32.is_eq(awake, 1), A.pick((range <= 2 : U32), 0, 1), A.pick((prize > 0 : U32), 2, 3))
      +far = H.dist(x, y, px, py)
      eta = A.pick(U32.is_eq(kind, sort) && (hp > 0 : U32), ((far - U32.min(far, range) : U32) * speed : U32), H.none())
      +turn = down(U32.to_nat((U32.max(len, 1) - 1 : U32)), W.at(x, y), lo, hi)
      nearer(Near{eta, x, y, speed, H.cx(turn), H.cy(turn)}, nearest(rest, sort, px, py))

# The first free cell of up to three; the last one is taken as it is. r has the row of cell a1.
def first_free(n: Nat, r: Array<U32> & U32, +a1: U32, a2: U32, +a3: U32) -> Array<U32> & U32:
  match n r:
    case 0n Tuple{a, _}:
      (a, a1)
    case 1n+p Tuple{a, row}:
      +ok = A.free(row, H.cx(a1))
      +n1 = A.pick(ok, a1, a2)
      first_free(p, a[W.rowslot(H.cy(n1))], n1, A.pick(ok, a1, a3), a3)

def free_of(a: Array<U32>, +a1: U32, a2: U32, a3: U32) -> Array<U32> & U32:
  first_free(2n, a[W.rowslot(H.cy(a1))], a1, a2, a3)

def stepped(r: Array<U32> & U32, aim: U32, w: U32) -> Planned:
  match r:
    case Tuple{a, to}:
      Planned{a, Plan{H.none(), 0, 0, aim, (w + 50 : U32), to}}

def aimed(r: Array<U32> & U32, +here: U32, +back: U32, +n: U32, w: U32) -> Planned:
  match r:
    case Tuple{a, aim}:
      stepped(free_of(a, off(here, back, n), off(here, ((back + 1 : U32) .&. 7 : U32), n), off(here, ((back + 7 : U32) .&. 7 : U32), n)), aim, w)

# Fire beside the line the mob will come along, then back off along it: 4 cells from a fast mob, 3 from
# a slow one. A mob straight north or south gets the fire on the mage's own cell. For one straight
# east or west the mage first steps aside, and the fire goes on the cell it left.
def wall_off.go(aside: Bool, a: Array<U32>, +here: U32, +side: U32, back: U32, inline: Bool, n: U32, w: U32) -> Planned:
  match aside:
    case True{}:
      +from = off(here, 0, 1)
      Planned{a, Plan{0, from, 250, here, (w + 350 : U32), off(from, back, n)}}
    case False{}:
      beside = A.pick(inline, here, off(here, side, 1))
      aimed(free_of(a, beside, off(here, ((side + 4 : U32) .&. 7 : U32), 1), here), here, back, n, w)

def wall_off(a: Array<U32>, +here: U32, m: Near, w: U32) -> Planned:
  match m:
    case Near{_, +x, +y, speed, +tx, +ty}:
      +hx = H.cx(here)
      +hy = H.cy(here)
      +tall = (A.gap(x, hx) <= A.gap(y, hy) : U32)
      ns = A.pick((y >= hy : U32), 0, 4)
      we = A.pick((x < hx : U32), 2, 6)
      side = A.pick(tall, A.pick((tx < hx : U32), 2, 6), A.pick((ty > hy : U32), 0, 4))
      back = ((A.pick(tall, ns, we) + 4 : U32) .&. 7 : U32)
      wall_off.go(Bool.not(tall) && U32.is_eq(ty, hy), a, here, side, back, tall && U32.is_eq(tx, hx), A.pick((speed < 200 : U32), 4, 3), w)

def walk_to(r: Array<U32> & U32) -> Planned:
  match r:
    case Tuple{a, to}:
      Planned{a, Plan{0, to, H.none(), 0, H.none(), 0}}

# Away from the mob, four cells, bending round what is in the way.
def flee(a: Array<U32>, +here: U32, m: Near) -> Planned:
  match m:
    case Near{_, x, y, _, _, _}:
      +d = W.dir_of(W.side(H.cx(here), x), W.side(H.cy(here), y))
      walk_to(free_of(a, off(here, d, 4), off(here, ((d + 1 : U32) .&. 7 : U32), 4), off(here, ((d + 7 : U32) .&. 7 : U32), 4)))

# Go up to three steps along the way to a cell.
def along(f: W.Found, here: U32) -> Planned:
  match f:
    case W.Found{a, W.Path{+lo, _, +len}}:
      +c1 = off(here, (lo .&. 7 : U32), 1)
      +c2 = off(c1, ((lo >> 3n : U32) .&. 7 : U32), 1)
      c3 = off(c2, ((lo >> 6n : U32) .&. 7 : U32), 1)
      go = A.pick((len >= 3 : U32), c3, A.pick(U32.is_eq(len, 2), c2, c1))
      Planned{a, Plan{A.pick((len > 0 : U32), 0, H.none()), go, H.none(), 0, H.none(), 0}}

# The way to a far cell. Beyond twenty steps only the first twenty are right, and three are enough here.
def far_way(r: Array<U32> & Bool, +from: U32, +goal: U32) -> W.Found:
  match r:
    case Tuple{a, False{}}:
      W.Found{a, W.Path{0, 0, 0}}
    case Tuple{a, True{}}:
      W.back(100n, U32.is_eq(from, goal), a[goal], goal, from, W.Path{0, 0, 0})

def approach(a: Array<U32>, +here: U32, m: Near) -> Planned:
  match m:
    case Near{_, x, y, _, _, _}:
      +goal = W.at(x, y)
      along(far_way(A.find(a, here, goal), here, goal), here)

def eta_of(m: Near) -> U32:
  match m:
    case Near{eta, _, _, _, _, _}:
      eta

# A mob to shoot at: how far it is, its place in the list, and how many bolts would kill it.
type Mark is Data:
  Mark{far: U32, k: U32, need: U32}

def better(a: Mark, b: Mark) -> Mark:
  match a b:
    case Mark{+fa, ka, na} Mark{+fb, kb, nb}:
      +c = (fa <= fb : U32)
      Mark{A.pick(c, fa, fb), A.pick(c, ka, kb), A.pick(c, na, nb)}

# The nearest awake mob that fire hurts and a bolt reaches.
def mark(ms: List<&2, H.Mob>, +k: U32, +px: U32, +py: U32) -> Mark:
  match ms:
    case Nil{}:
      Mark{H.none(), 0, 0}
    case Con{H.Mob{H.Breed{_, _, _, _, _, _, +burnt, _, _, _}, x, y, _, _, _, _, _, _, _, _, _, awake, +hp}, rest}:
      +far = H.dist(x, y, px, py)
      fit = (hp > 0 : U32) && (burnt > 0 : U32) && U32.is_eq(awake, 1) && (far <= H.bolt_range() : U32)
      +hit = (U32.max(burnt, 1) * 2 : U32)
      better(Mark{A.pick(fit, far, H.none()), k, ((hp + hit - 1 : U32) / hit : U32)}, mark(rest, (k + 1 : U32), px, py))

# A short bolt, three hits at most: the fire must hold the mob until the cast ends.
def shoot(a: Array<U32>, m: Mark, free: Bool) -> Planned:
  match m:
    case Mark{far, k, need}:
      Planned{a, Plan{H.none(), 0, A.pick(free && U32.is_ne(far, H.none()), 0, H.none()), H.bolt_at(k, U32.min(need, 3)), H.none(), 0}}

# 0: fire, 1: run from the fighter, 2: go hunting, 3: run from the shooter, 4: wait, 5: shoot at what the fire holds.
def rule.go(kind: U32, a: Array<U32>, here: U32, foe: Near, gun: Near, prey: Near, aim: Mark, free: Bool, w: U32) -> Planned:
  match kind:
    case 0:
      wall_off(a, here, foe, w)
    case 1:
      flee(a, here, foe)
    case 2:
      approach(a, here, prey)
    case 3:
      flee(a, here, gun)
    case 5:
      shoot(a, aim, free)
    case _:
      Planned{a, rest()}

# Is there fire between the mob and the mage that will still burn for a while?
def covered(fs: List<&2, H.Flame>, m: Near, +hx: U32, +hy: U32, +t: U32) -> Bool:
  match fs m:
    case Nil{} _:
      False{}
    case Con{H.Flame{+c, n, until}, rest} Near{eta, +x, +y, speed, tx, ty}:
      +fx = H.cx(c)
      +fy = H.cy(c)
      whole = H.dist(x, y, hx, hy)
      between = (H.dist(fx, fy, hx, hy) < whole : U32) && (H.dist(fx, fy, x, y) <= 4 : U32)
      (between && (n > 1 : U32) && (until > t + 2500 : U32)) || covered(rest, Near{eta, x, y, speed, tx, ty}, hx, hy, t)

def speed_of(m: Near) -> U32:
  match m:
    case Near{_, _, _, speed, _, _}:
      speed

# The fire must stand while the mob is still four steps away. lag: from what happens on the server
# to the arrival of the answer.
def rule(a: Array<U32>, s: H.World, +lag: U32) -> Planned:
  match s:
    case H.World{+t, _, _, H.Hero{+x, +y, _, _, _, _, _, _, _, _, _, sp, cool, dex}, _, +fs, +ms}:
      +w = H.cast_time(0, dex)
      +foe = nearest(ms, 0, x, y)
      +gun = nearest(ms, 1, x, y)
      +prey = nearest(ms, 2, x, y)
      full = (H.walls(H.rake(fs, t), 0) >= 3 : U32)
      soon = (eta_of(foe) < w + 300 + lag + speed_of(foe) * 4 : U32)
      quiet = U32.is_eq(eta_of(foe), H.none())
      safe = covered(fs, foe, x, y, t)
      kind = A.pick(soon, A.pick(safe, 5, A.pick(full, 1, 0)), A.pick(Bool.not(quiet), 4, A.pick(U32.is_ne(eta_of(prey), H.none()), 2, A.pick(U32.is_ne(eta_of(gun), H.none()), 3, 4))))
      rule.go(kind, a, W.at(x, y), foe, gun, prey, mark(ms, 0, x, y), (sp >= 16 : U32) && (t + lag >= cool : U32), w)

# --- clicks to arrivals ---

def when(+c: U32, now: U32, r: U32, before: U32) -> U32:
  A.pick(U32.is_eq(c, H.none()), H.none(), U32.max(before, (now + c + r + 1 : U32)))

def seen_last(+x: U32, before: U32) -> U32:
  A.pick(U32.is_eq(x, H.none()), before, x)

# Clicks never overtake each other.
def ship(p: Plan, +now: U32, r1: U32, r2: U32, r3: U32) -> H.Mail:
  match p:
    case Plan{c1, to1, c2, to2, c3, to3}:
      +a1 = when(c1, now, r1, 0)
      +b1 = seen_last(a1, 0)
      +a2 = when(c2, now, r2, b1)
      a3 = when(c3, now, r3, seen_last(a2, b1))
      H.Mail{a1, to1, a2, to2, a3, to3}

def post(s: H.World, m: H.Mail) -> H.World:
  match s:
    case H.World{t, pf, pa, h, _, fs, ms}:
      H.World{t, pf, pa, h, m, fs, ms}

# Nothing on the way, nothing being cast, standing still: time for the next move. So is a cast knocked out
# by a hit: the walk that was to follow it is not clicked, and the mage thinks again at once. After
# a finished cast the walking lock is on, which tells the two apart.
def ready(s: H.World) -> Bool:
  match s:
    case H.World{+t, _, _, H.Hero{_, _, _, _, len, _, _, cast, _, lock, _, _, _, _}, H.Mail{a1, _, a2, _, +a3, _}, _, _}:
      free = U32.is_eq(cast, H.none()) && U32.is_eq(a1, H.none()) && U32.is_eq(a2, H.none())
      broken = (lock <= t : U32) && U32.is_ne(a3, H.none()) && (a3 > t + 150 : U32)
      free && ((U32.is_eq(len, 0) && U32.is_eq(a3, H.none())) || broken)

def handed(r: Planned, +s: H.World, +lag: U32) -> H.Live:
  match r:
    case Planned{a, p}:
      H.Live{a, post(s, ship(p, H.time_of(s), lag, lag, lag))}

def consult(on: Bool, a: Array<U32>, +s: H.World, +lag: U32) -> H.Live:
  match on:
    case False{}:
      H.Live{a, s}
    case True{}:
      handed(rule(a, s, lag), s, lag)

def pa_of(s: H.World) -> U32:
  match s:
    case H.World{_, _, pa, _, _, _, _}:
      pa

def advise(l: H.Live, from: U32, lag: U32) -> H.Live:
  match l:
    case H.Live{a, +s}:
      +t = H.time_of(s)
      consult((t >= from : U32) && U32.is_eq((t % 100 : U32), pa_of(s)) && ready(s), a, s, lag)

def all_dead(ms: List<&2, H.Mob>) -> Bool:
  match ms:
    case Nil{}:
      True{}
    case Con{m, rest}:
      U32.is_eq(H.hp_of(m), 0) && all_dead(rest)

# With every mob dead nothing more will happen.
def settled(r: H.Turn) -> H.Turn:
  match r:
    case H.Turn{over, n, H.Live{a, H.World{t, pf, pa, h, m, fs, +ms}}}:
      H.Turn{over || all_dead(ms), n, H.Live{a, H.World{t, pf, pa, h, m, fs, ms}}}

# Play on with the rule in charge from time `from`.
def tour(fuel: Nat, r: H.Turn, +limit: U32, +from: U32, +lag: U32) -> H.Live:
  match fuel r:
    case 0n H.Turn{_, _, l}:
      l
    case 1n+_ H.Turn{True{}, _, l}:
      l
    case 1n+f H.Turn{False{}, n, H.Live{a, s}}:
      tour(f, settled(H.ahead(advise(H.event(a, s, n), from, lag), limit)), limit, from, lag)

def play(a: Array<U32>, s: H.World, +limit: U32, from: U32, lag: U32) -> H.Live:
  tour(60000n, H.ahead(H.Live{a, s}, limit), limit, from, lag)

# --- tastes: what may be set from outside, in points of experience ---

# habit: how much better another Fire Wall must be before the mage gives up the classic one, straight and along
# the way the mob will come. spare: how much a Fire Wall must bring when another one already stands before the mob.
# sp: the price of one SP, so a wasted Fire Wall costs 40 of these. step: of one walk. roam: of one cell walked while a mob is after the mage.
type Taste is Data:
  Taste{habit: U32, spare: U32, sp: U32, step: U32, roam: U32}

def usual() -> Taste:
  Taste{1000, 1500, 10, 60, 500}

# --- what a position is worth ---

# won: kills, worth half as much again when 24 s old, so that "later" is never as good as "now"; and half the share of a mob worth hunting. threat: the next 3 s of attacks by mobs not held by fire. pull: closeness to prey,
# flat within its notice range, so that waking it earns nothing by itself.
type Tally is Data:
  Tally{won: U32, threat: U32, pull: U32}

def tally(ms: List<&2, H.Mob>, +px: U32, +py: U32, acc: Tally, +fs: List<&2, H.Flame>, +t: U32) -> Tally:
  match ms acc:
    case Nil{} acc:
      acc
    case Con{H.Mob{H.Breed{_, +speed, range, delay, bite, +max, _, +worth, _, +prize}, +x, +y, _, _, _, _, _, _, _, _, fell, awake, +hp}, rest} Tally{won, threat, pull}:
      +dead = U32.is_eq(hp, 0)
      +far = H.dist(x, y, px, py)
      part = A.pick((prize > 0 : U32), ((max - hp : U32) * worth / max / 2 : U32), 0)
      +eta = ((far - U32.min(far, range) : U32) * speed : U32)
      sting = A.pick(U32.is_eq(awake, 1) && Bool.not(dead) && (eta < 3000 : U32) && Bool.not(covered(fs, Near{eta, x, y, speed, x, y}, px, py, t)), (bite * 3000 / delay : U32), 0)
      lure = A.pick(dead, 0, (prize * (22 - U32.min(22, (U32.max(far, 10) - 10 : U32)) : U32) / 73 : U32))
      tally(rest, px, py, Tally{(won + A.pick(dead, (worth + worth * ((t - fell : U32) / 100 : U32) / 480 : U32), part) : U32), (threat + sting : U32), (pull + lure : U32)}, fs, t)

def value.go(price: U32, k: Tally, +hp: U32, sp: U32, t: U32) -> U32:
  match k:
    case Tally{won, threat, pull}:
      +lost = (6000 - hp : U32)
      cost = (lost + lost * lost / 3000 + U32.min(threat, hp) + A.pick(U32.is_eq(hp, 0), (100000 - U32.min((t / 5 : U32), 50000) : U32), 0) + (800 - sp : U32) * price : U32)
      (1000000 + won + pull - cost : U32)

# One million is "nothing happened". Dying later is better than dying sooner.
def value(price: U32, s: H.World) -> U32:
  match s:
    case H.World{+t, _, _, H.Hero{x, y, _, _, _, _, _, _, _, _, hp, sp, cool, dex}, _, fs, ms}:
      value.go(price, tally(ms, x, y, Tally{0, 0, 0}, fs, t), hp, sp, t)

# --- the search ---

# 1057 next moves. A cast from here, a walk and a cast, plain walks, waits, the rule's own move, and from 997 on
# a bolt of one of five levels at one of the first twelve mobs.
def second(+i: U32) -> U32:
  A.pick(U32.is_eq(i, 0), 1, A.pick(U32.is_eq(i, 1), 2, A.pick(U32.is_eq(i, 2), 3, 5)))

def cast_here(+i: U32, +here: U32, w: U32) -> Plan:
  +k = (i / 18 : U32)
  +r = ((i / 2 : U32) % 9 : U32)
  aim = A.pick(U32.is_eq(k, 32), here, off(here, (k .&. 7 : U32), second((k >> 3n : U32))))
  Plan{H.none(), 0, 0, aim, A.pick(U32.is_eq(r, 8), H.none(), (w + 50 + (i % 2 : U32) * 200 : U32)), off(here, r, 4)}

def walk_cast(+i: U32, here: U32, w: U32) -> Plan:
  +k = (i / 24 : U32)
  +d = (k .&. 7 : U32)
  +n = (2 + (k >> 3n : U32) * 2 : U32)
  +there = off(here, d, n)
  +j = (i % 24 : U32)
  +aim = (j / 3 : U32)
  +c2 = (n * H.stride(d, 150) + 100 : U32)
  Plan{0, there, c2, off(there, aim, 1), (c2 + w + 100 : U32), off(there, ((aim + A.pick(U32.is_eq((j % 3 : U32), 0), 2, A.pick(U32.is_eq((j % 3 : U32), 1), 6, 4)) : U32) .&. 7 : U32), 4)}

# plan: what to click; own: the rule clicks at once instead; from: when the rule may take over.
type Next is Data:
  Next{own: Bool, from: U32, p: Plan}

def moves_known() -> U32:
  1057

def bolt_level(+j: U32) -> U32:
  A.pick((j < 4 : U32), (j * 2 + 1 : U32), 10)

def move.go(kind: U32, +i: U32, here: U32, w: U32) -> Next:
  match kind:
    case 0:
      Next{False{}, 0, cast_here(i, here, w)}
    case 1:
      Next{False{}, 0, walk_cast((i - 594 : U32), here, w)}
    case 2:
      Next{False{}, 0, Plan{0, off(here, (i .&. 7 : U32), A.pick((i < 986 : U32), 3, 6)), H.none(), 0, H.none(), 0}}
    case 3:
      Next{False{}, A.pick(U32.is_eq(i, 994), 300, 3000), rest()}
    case 4:
      Next{True{}, 0, rest()}
    case _:
      Next{False{}, 0, Plan{H.none(), 0, 0, H.bolt_at(((i - 997 : U32) / 5 : U32), bolt_level(((i - 997 : U32) % 5 : U32))), H.none(), 0}}

# w: the cast time of a Fire Wall.
def move(+i: U32, here: U32, w: U32) -> Next:
  move.go(A.pick((i < 594 : U32), 0, A.pick((i < 978 : U32), 1, A.pick((i < 994 : U32), 2, A.pick((i < 996 : U32), 3, A.pick(U32.is_eq(i, 996), 4, 5))))), i, here, w)

def here_of(s: H.World) -> U32:
  match s:
    case H.World{_, _, _, H.Hero{x, y, _, _, _, _, _, _, _, _, _, _, _, _}, _, _, _}:
      W.at(x, y)

def wall_time(s: H.World) -> U32:
  match s:
    case H.World{_, _, _, H.Hero{_, _, _, _, _, _, _, _, _, _, _, _, _, dex}, _, _, _}:
      H.cast_time(0, dex)

def with_phases(s: H.World, pf: U32, pa: U32) -> H.World:
  match s:
    case H.World{t, _, _, h, m, fs, ms}:
      H.World{t, pf, pa, h, m, fs, ms}

# From the server's event to the arrival of the answer, on average.
def round_trip(n: G.Net) -> U32:
  match n:
    case G.Net{base, jitter, percent, spike}:
      (base * 2 + jitter + percent * spike / 50 : U32)

# Long enough to lure a slow mob and burn it down on one Fire Wall.
def horizon() -> U32:
  24000

# Straight, along the way the mob will come, and not behind the mage as the mob sees it.
def classic(foe: Near, +from: U32, +aim: U32) -> Bool:
  match foe:
    case Near{_, _, _, _, +tx, +ty}:
      +tall = (A.gap(tx, H.cx(from)) <= A.gap(ty, H.cy(from)) : U32)
      +d = H.bearing(H.cx(from), H.cy(from), H.cx(aim), H.cy(aim))
      ahead = (H.dist(H.cx(aim), H.cy(aim), tx, ty) <= H.dist(H.cx(from), H.cy(from), tx, ty) : U32)
      ahead && (U32.is_eq(d, 2) && tall || U32.is_eq(d, 6) && tall || U32.is_eq(d, 0) && Bool.not(tall) || U32.is_eq(d, 4) && Bool.not(tall))

# What a Fire Wall must bring beyond its SP. A bolt, or no cast, is free of this.
def style(p: Plan, s: H.World, habit: U32, spare: U32) -> U32:
  match p s:
    case Plan{c1, to1, c2, +to2, _, _} H.World{t, _, _, H.Hero{+x, +y, _, _, _, _, _, _, _, _, _, _, _, _}, _, fs, ms}:
      +from = A.pick(U32.is_eq(c1, H.none()), W.at(x, y), to1)
      +foe = nearest(ms, 0, x, y)
      A.pick(U32.is_eq(c2, H.none()) || H.is_bolt(to2), 0, (A.pick(classic(foe, from, to2), 0, habit) + A.pick(covered(fs, foe, x, y, t), spare, 0) : U32))

# How far a walk click goes.
def cells(c: U32, +from: U32, +to: U32) -> U32:
  A.pick(U32.is_eq(c, H.none()), 0, H.dist(H.cx(from), H.cy(from), H.cx(to), H.cy(to)))

def chased(s: H.World) -> Bool:
  match s:
    case H.World{_, _, _, H.Hero{+x, +y, _, _, _, _, _, _, _, _, _, _, _, _}, _, _, ms}:
      U32.is_ne(eta_of(nearest(ms, 0, x, y)), H.none())

# A small price for every walk, so that the mage stands still unless moving is worth something, and in a fight
# one for every cell: whoever runs about gathers mobs from beyond the edge of this little world.
def legwork(p: Plan, +s: H.World, step: U32, roam: U32) -> U32:
  match p:
    case Plan{+c1, +to1, _, _, +c3, to3}:
      +here = here_of(s)
      +mid = A.pick(U32.is_eq(c1, H.none()), here, to1)
      walks = ((A.pick(U32.is_eq(c1, H.none()), 0, 1) + A.pick(U32.is_eq(c3, H.none()), 0, 1) : U32) * step : U32)
      (walks + A.pick(chased(s), ((cells(c1, here, to1) + cells(c3, mid, to3) : U32) * roam : U32), 0) : U32)

def less(r: Array<U32> & U32, n: U32) -> Array<U32> & U32:
  match r:
    case Tuple{a, v}:
      (a, (v - n : U32))

# A fight won early is valued as if watched to the end.
def valued(price: U32, l: H.Live, limit: U32) -> Array<U32> & U32:
  match l:
    case H.Live{a, +s}:
      (a, value(price, H.at_time(s, A.pick(U32.is_eq(H.health(s), 0), H.time_of(s), limit))))

# One future after one move, seen from the view s at client time now. The clock phases are unknown and drawn.
def imagine(a: Array<U32>, +s: H.World, +now: U32, m: Next, +net: G.Net, taste: Taste, +seed: U32) -> Array<U32> & U32:
  match m taste:
    case Next{_, from, +p} Taste{habit, spare, price, step, roam}:
      +r = G.mix(seed)
      mail = ship(p, now, G.delay(net, G.mix((seed + 1 : U32))), G.delay(net, G.mix((seed + 2 : U32))), G.delay(net, G.mix((seed + 3 : U32))))
      less(valued(price, play(a, post(with_phases(s, (r % 100 : U32), ((r >> 8n : U32) % 100 : U32)), mail), (now + horizon() : U32), (now + from : U32), round_trip(net)), (now + horizon() : U32)), (legwork(p, s, step, roam) + style(p, s, habit, spare) : U32))

type Cand is Data:
  Cand{i: U32, sum: U32}

type Judged is Type:
  Judged{a: Array<U32>, c: Cand}

def samples(n: Nat, r: Array<U32> & U32, +s: H.World, +now: U32, +m: Next, +net: G.Net, +taste: Taste, +seed: U32, i: U32, sum: U32) -> Judged:
  match n r:
    case 0n Tuple{a, v}:
      Judged{a, Cand{i, (sum + v : U32)}}
    case 1n+p Tuple{a, v}:
      samples(p, imagine(a, s, now, m, net, taste, seed), s, now, m, net, taste, (seed + 16 : U32), i, (sum + v : U32))

# Judge the moves of one leaf, one after another on one array.
def leaf(cs: List<&2, Cand>, j: Judged, first: Bool, +n: Nat, +s: H.World, +now: U32, +net: G.Net, +taste: Taste, +seed: U32) -> List<&2, Cand>:
  match cs j first:
    case Nil{} Judged{_, c} True{}:
      Nil{}
    case Nil{} Judged{_, c} False{}:
      [c]
    case Con{Cand{+i, sum}, rest} Judged{a, _} True{}:
      leaf(rest, samples(n, (a, 0), s, now, move(i, here_of(s), wall_time(s)), net, taste, seed, i, sum), False{}, n, s, now, net, taste, seed)
    case Con{Cand{i, sum}, rest} Judged{a, c} False{}:
      c <> leaf(rest, samples(n, (a, 0), s, now, move(i, here_of(s), wall_time(s)), net, taste, seed, i, sum), False{}, n, s, now, net, taste, seed)

def load(rows: List<&2, U32>, a: Array<U32>, +y: U32) -> Array<U32>:
  match rows:
    case Nil{}:
      a
    case Con{r, rest}:
      a[(3072 + y : U32)] <- r
      load(rest, a, (y + 1 : U32))

def fresh(rows: List<&2, U32>) -> Array<U32>:
  load(rows, [0 : U32*4096n], 0)

type Halves is Data:
  Halves{l: List<&2, Cand>, r: List<&2, Cand>}

# Deal candidates alternately, so that costly and cheap ones spread over the cores.
def deal(cs: List<&2, Cand>, l: List<&2, Cand>, r: List<&2, Cand>) -> Halves:
  match cs:
    case Nil{}:
      Halves{l, r}
    case Con{c, rest}:
      deal(rest, r, c <> l)

def judge(d: Nat, cs: Halves, +n: Nat, +rows: List<&2, U32>, +s: H.World, +now: U32, +net: G.Net, +taste: Taste, +seed: U32) -> List<&2, Cand>:
  match d cs:
    case 0n Halves{l, r}:
      leaf(List.append(&2, Cand, l, r), Judged{fresh(rows), Cand{0, 0}}, True{}, n, s, now, net, taste, seed)
    case 1n+p Halves{l, r}:
      +p = p
      x y = judge(p, deal(l, Nil{}, Nil{}), n, rows, s, now, net, taste, seed) judge(p, deal(r, Nil{}, Nil{}), n, rows, s, now, net, taste, seed)
      List.append(&2, Cand, x, y)

# --- moves a player could make ---

def free_cell(r: Array<U32> & U32, c: U32, idle: Bool) -> Array<U32> & Bool:
  match r:
    case Tuple{a, row}:
      (a, idle || A.free(row, H.cx(c)))

# A click that is not made is always fine.
def clickable(a: Array<U32>, at: U32, +to: U32) -> Array<U32> & Bool:
  free_cell(a[W.rowslot(H.cy(to))], to, U32.is_eq(at, H.none()))

type Sieve is Type:
  Sieve{a: Array<U32>, cs: List<&2, Cand>}

def third(r: Array<U32> & Bool, ok: Bool) -> Array<U32> & Bool:
  match r:
    case Tuple{a, b}:
      (a, ok && b)

def third_click(r: Array<U32> & Bool, c3: U32, to3: U32) -> Array<U32> & Bool:
  match r:
    case Tuple{a, ok}:
      third(clickable(a, c3, to3), ok)

def second_click(r: Array<U32> & Bool, c2: U32, to2: U32, c3: U32, to3: U32) -> Array<U32> & Bool:
  match r:
    case Tuple{a, ok}:
      third_click(third(clickable(a, c2, to2), ok), c3, to3)

# Is a bolt of this level worth casting at mob n: fire hurts it, and the next lower level would not kill it?
def hurts(n: Nat, ms: List<&2, H.Mob>, +level: U32) -> Bool:
  match n ms:
    case _ Nil{}:
      False{}
    case 0n Con{H.Mob{H.Breed{_, _, _, _, _, _, +burnt, _, _, _}, _, _, _, _, _, _, _, _, _, _, _, _, hp}, _}:
      lower = A.pick(U32.is_eq(level, 10), 7, A.pick((level > 1 : U32), (level - 2 : U32), 0))
      (burnt > 0 : U32) && (burnt * 2 * lower < hp : U32)
    case 1n+p Con{_, rest}:
      hurts(p, rest, level)

# Does a Fire Wall at `aim` stand on the mob's side of the cell where the mage will end up?
def shields(foe: Near, +aim: U32, +end: U32) -> Bool:
  match foe:
    case Near{eta, _, _, _, +tx, +ty}:
      U32.is_eq(eta, H.none()) || (H.dist(H.cx(aim), H.cy(aim), tx, ty) <= H.dist(H.cx(end), H.cy(end), tx, ty) : U32)

def wall_fits(to: U32, end: U32, s: H.World) -> Bool:
  match s:
    case H.World{_, _, _, H.Hero{+x, +y, _, _, _, _, _, _, _, _, _, _, _, _}, _, _, ms}:
      shields(nearest(ms, 0, x, y), to, end)

# Which casts make sense now. wall: somebody is after the mage and the server would take one more Fire Wall.
type Casts is Data:
  Casts{wall: Bool, s: H.World}

# A bolt needs a living mob in range that fire hurts, SP, and the wait after the last bolt nearly over.
def bolt_fits(+to: U32, s: H.World) -> Bool:
  match s:
    case H.World{t, _, _, H.Hero{x, y, _, _, _, _, _, _, _, _, _, sp, cool, dex}, _, _, +ms}:
      H.in_range(to, ms, x, y) && hurts(U32.to_nat(H.target_of(to)), ms, H.level_of(to)) && (sp >= H.cost_of(to) : U32) && (t + 100 >= cool : U32)

def cast_fits(kind: U32, to: U32, end: U32, c: Casts) -> Bool:
  match kind c:
    case 0 _:
      True{}
    case 1 Casts{wall, s}:
      wall && wall_fits(to, end, s)
    case _ Casts{_, s}:
      bolt_fits(to, s)

def shot(on: Bool, r: Array<U32> & Bool, to: U32, s: H.World) -> Array<U32> & Bool:
  match on r s:
    case False{} r _:
      r
    case True{} Tuple{a, _} H.World{_, _, _, H.Hero{x, y, _, _, _, _, _, _, _, _, _, _, _, _}, _, _, ms}:
      H.bolt_sees(a, to, ms, x, y)

# A bolt that fits must also have a clear shot.
def aimable(r: Array<U32> & Bool, +to: U32, c: Casts) -> Array<U32> & Bool:
  match r c:
    case Tuple{a, ok} Casts{_, s}:
      +ok = ok
      shot(ok && H.is_bolt(to), (a, ok), to, s)

def standing(c: Casts) -> U32:
  match c:
    case Casts{_, s}:
      here_of(s)

# Clicks go to free cells only.
def sound(a: Array<U32>, m: Next, +casts: Casts) -> Array<U32> & Bool:
  match m:
    case Next{_, _, Plan{+c1, +to1, +c2, +to2, +c3, +to3}}:
      +kind = A.pick(U32.is_eq(c2, H.none()), 0, A.pick(H.is_bolt(to2), 2, 1))
      aimable(third(second_click(clickable(a, c1, to1), A.pick(U32.is_eq(kind, 1), c2, H.none()), A.pick(U32.is_eq(kind, 1), to2, 0), c3, to3), cast_fits(kind, to2, A.pick(U32.is_ne(c3, H.none()), to3, A.pick(U32.is_ne(c1, H.none()), to1, standing(casts))), casts)), to2, casts)

def casting(c: Casts) -> U32:
  match c:
    case Casts{_, s}:
      wall_time(s)

def sift.put(r: Array<U32> & Bool, c: Cand, kept: List<&2, Cand>) -> Sieve:
  match r:
    case Tuple{a, True{}}:
      Sieve{a, c <> kept}
    case Tuple{a, False{}}:
      Sieve{a, kept}

def sift(cs: List<&2, Cand>, k: Sieve, +here: U32, +casts: Casts) -> List<&2, Cand>:
  match cs k:
    case Nil{} Sieve{_, kept}:
      List.reverse(&2, Cand, kept)
    case Con{Cand{+i, sum}, rest} Sieve{a, kept}:
      sift(rest, sift.put(sound(a, move(i, here, casting(casts)), casts), Cand{i, sum}, kept), here, casts)

# No Fire Wall makes sense: nobody is after the mage, or the server would refuse it.
def alone(s: H.World) -> Bool:
  match s:
    case H.World{t, _, _, H.Hero{+x, +y, _, _, _, _, _, _, _, _, _, sp, cool, dex}, _, fs, +ms}:
      calm = U32.is_eq(eta_of(nearest(ms, 0, x, y)), H.none()) && U32.is_eq(eta_of(nearest(ms, 1, x, y)), H.none())
      calm || (sp < H.fw_cost() : U32) || (H.walls(H.rake(fs, t), 0) >= 3 : U32)

def casts_now(+s: H.World) -> Casts:
  Casts{Bool.not(alone(s)), s}

def above(a: Cand, b: Cand) -> Bool:
  match a b:
    case Cand{_, x} Cand{_, y}:
      (x >= y : U32)

def top(n: Nat, cs: List<&2, Cand>) -> List<&2, Cand>:
  List.take(&2, Cand, List.sort(~Cand, ~above, cs), n)

def all(n: Nat, +i: U32) -> List<&2, Cand>:
  match n:
    case 0n:
      Nil{}
    case 1n+p:
      Cand{i, 0} <> all(p, (i - 1 : U32))

def best(cs: List<&2, Cand>) -> Cand:
  match cs:
    case Con{c, _}:
      c
    case Nil{}:
      Cand{996, 0}

# Keep the better quarter and look at it twice as hard: all moves twice, 256 four times, 64 eight, 16 sixteen.
def search(+rows: List<&2, U32>, +s: H.World, +now: U32, +net: G.Net, +taste: Taste, +seed: U32) -> Cand:
  r1 = top(256n, judge(6n, deal(sift(all(U32.to_nat(moves_known()), (moves_known() - 1 : U32)), Sieve{fresh(rows), Nil{}}, here_of(s), casts_now(s)), Nil{}, Nil{}), 2n, rows, s, now, net, taste, seed))
  r2 = top(64n, judge(5n, deal(r1, Nil{}, Nil{}), 4n, rows, s, now, net, taste, (seed + 1000 : U32)))
  r3 = top(16n, judge(4n, deal(r2, Nil{}, Nil{}), 8n, rows, s, now, net, taste, (seed + 2000 : U32)))
  best(top(1n, judge(4n, deal(r3, Nil{}, Nil{}), 16n, rows, s, now, net, taste, (seed + 3000 : U32))))

# --- what a kind of mob is worth to this mage ---

def lone(k: H.Breed, x: U32, y: U32) -> H.World:
  match k:
    case H.Breed{id, speed, range, delay, bite, +max, burnt, worth, hold, _}:
      H.World{0, 0, 0, H.Hero{16, 10, 0, 0, 0, H.none(), 0, H.none(), 0, 0, 6000, 800, 0, 0}, H.Mail{H.none(), 0, H.none(), 0, H.none(), 0}, Nil{},
        [H.Mob{H.Breed{id, speed, range, delay, bite, max, burnt, worth, hold, 1}, x, y, 0, 0, 0, 0, H.none(), 0, H.none(), 0, 0, 0, max}]}

def field(n: Nat, +y: U32) -> List<&2, U32>:
  match n:
    case 0n:
      Nil{}
    case 1n+p:
      A.pick(U32.is_eq(y, 0) || U32.is_eq(y, 31), 4294967295, 2147483649) <> field(p, (y + 1 : U32))

def tests(n: Nat, r: Array<U32> & U32, +k: H.Breed, +net: G.Net, +i: U32, sum: U32) -> U32:
  match n r:
    case 0n Tuple{_, v}:
      (sum + v : U32)
    case 1n+p Tuple{a, v}:
      s = with_phases(lone(k, (8 + i : U32), 22), ((i * 37 : U32) % 100 : U32), ((i * 61 : U32) % 100 : U32))
      tests(p, valued(10, play(a, s, 40000, 0, round_trip(net)), 40000), k, net, (i + 1 : U32), (sum + v : U32))

# Sixteen hunts of a single mob by the rule on an open field, by a mage without DEX: the average outcome, or 0 when it does not pay.
def prize_of(k: H.Breed, net: G.Net) -> U32:
  mean = (tests(16n, (fresh(field(32n, 0)), 0), k, net, 0, 0) / 16 : U32)
  (U32.max(mean, 1000000) - 1000000 : U32)

def priced(m: H.Mob, net: G.Net) -> H.Mob:
  match m:
    case H.Mob{H.Breed{+id, +speed, +range, +delay, +bite, +max, +burnt, +worth, +hold, _}, x, y, d, lo, hi, len, due, step, burn, swing, wait, awake, hp}:
      v = prize_of(H.Breed{id, speed, range, delay, bite, max, burnt, worth, hold, 1}, net)
      H.Mob{H.Breed{id, speed, range, delay, bite, max, burnt, worth, hold, v}, x, y, d, lo, hi, len, due, step, burn, swing, wait, awake, hp}

def price_all(ms: List<&2, H.Mob>, +net: G.Net) -> List<&2, H.Mob>:
  match ms:
    case Nil{}:
      Nil{}
    case Con{m, rest}:
      priced(m, net) <> price_all(rest, net)

# --- the real exchange ---

# What the client did: when, on what picture, which move, and the arrivals.
type Post is Data:
  Post{now: U32, seen: U32, i: U32, m: H.Mail}

type Table is Type:
  Table{l: H.Live, next: U32, posts: List<&2, Post>}

# With nobody about, waiting is thought over once a second.
def pause(s: H.World, m: H.Mail, wait: U32) -> U32:
  match s m:
    case H.World{_, _, _, H.Hero{+x, +y, _, _, _, _, _, _, _, _, _, _, _, _}, _, _, +ms} H.Mail{a1, _, a2, _, _, _}:
      calm = U32.is_eq(eta_of(nearest(ms, 0, x, y)), H.none()) && U32.is_eq(eta_of(nearest(ms, 1, x, y)), H.none())
      still = U32.is_eq(a1, H.none()) && U32.is_eq(a2, H.none())
      A.pick(calm && still, 1000, U32.max(100, U32.min(wait, 300)))

def sent(r: Planned, +s: H.World, +now: U32, i: U32, wait: U32, +net: G.Net, +seed: U32, posts: List<&2, Post>) -> Table:
  match r:
    case Planned{a, p}:
      +mail = ship(p, now, G.delay(net, G.mix((seed + 1 : U32))), G.delay(net, G.mix((seed + 2 : U32))), G.delay(net, G.mix((seed + 3 : U32))))
      Table{H.Live{a, post(s, mail)}, (now + pause(s, mail, wait) : U32), Post{now, H.time_of(s), i, mail} <> posts}

def carry(m: Next, a: Array<U32>, +s: H.World, now: U32, i: U32, +net: G.Net, seed: U32, posts: List<&2, Post>) -> Table:
  match m:
    case Next{True{}, from, _}:
      sent(rule(a, s, round_trip(net)), s, now, i, from, net, seed, posts)
    case Next{False{}, from, p}:
      sent(Planned{a, p}, s, now, i, from, net, seed, posts)

# The connection the search plans for.
def believed(net: G.Net) -> G.Net:
  net

# who 0: the search, 1: the rule alone.
def choice(who: U32, rows: List<&2, U32>, s: H.World, now: U32, net: G.Net, taste: Taste, seed: U32) -> Cand:
  match who:
    case 0:
      search(rows, s, now, believed(net), taste, seed)
    case _:
      Cand{996, 0}

def decide(c: Cand, a: Array<U32>, +s: H.World, now: U32, net: G.Net, seed: U32, posts: List<&2, Post>) -> Table:
  match c:
    case Cand{+i, _}:
      carry(move(i, here_of(s), wall_time(s)), a, s, now, i, net, seed, posts)

def step(on: Bool, a: Array<U32>, +s: H.World, who: U32, rows: List<&2, U32>, +now: U32, +net: G.Net, taste: Taste, +seed: U32, next: U32, posts: List<&2, Post>) -> Table:
  match on:
    case False{}:
      Table{H.Live{a, s}, next, posts}
    case True{}:
      decide(choice(who, rows, s, now, net, taste, (seed + 7919 : U32)), a, s, now, net, seed, posts)

def look(l: H.Live, who: U32, rows: List<&2, U32>, +now: U32, net: G.Net, taste: Taste, seed: U32, +next: U32, posts: List<&2, Post>) -> Table:
  match l:
    case H.Live{a, +s}:
      step((now >= next : U32) && ready(s) && (H.health(s) > 0 : U32), a, s, who, rows, now, net, taste, seed, next, posts)

# Every 50 ms the client gets a delayed picture; when the mage is free it chooses the next move.
def hunt(fuel: Nat, t: Table, +who: U32, +rows: List<&2, U32>, +now: U32, view: U32, +net: G.Net, +taste: Taste, +seed: U32) -> Table:
  match fuel t:
    case 0n t:
      t
    case 1n+f Table{H.Live{a, s}, next, posts}:
      +r = G.mix((seed + now * 7 : U32))
      +seen = U32.max(view, (now - U32.min(now, G.delay(net, r)) : U32))
      hunt(f, look(H.until(a, s, seen), who, rows, now, net, taste, (r + 5 : U32), next, posts), who, rows, (now + 50 : U32), seen, net, taste, seed)

# DEX of the mage in recorded hunts and batches; the page has its own setting.
def usual_dex() -> U32:
  50

def opening(+hero: U32, ms: List<&2, H.Mob>, seed: U32) -> H.World:
  +r = G.mix(seed)
  H.World{0, (r % 100 : U32), ((r >> 8n : U32) % 100 : U32), H.Hero{H.cx(hero), H.cy(hero), 0, 0, 0, H.none(), 0, H.none(), 0, 0, 6000, 800, 0, usual_dex()},
    H.Mail{H.none(), 0, H.none(), 0, H.none(), 0}, Nil{}, ms}

# steps: length of the hunt in 50 ms steps.
def start(steps: Nat, +rows: List<&2, U32>, hero: U32, ms: List<&2, H.Mob>, who: U32, +net: G.Net, taste: Taste, +seed: U32) -> Table:
  hunt(steps, Table{H.Live{fresh(rows), opening(hero, price_all(ms, net), seed)}, 0, Nil{}}, who, rows, 0, 0, net, taste, seed)
