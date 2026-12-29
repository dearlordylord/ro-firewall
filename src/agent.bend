import Base
import ./astar.bend as A
import ./world.bend as W
import ./duel.bend as D

# One-way delay: base + up to jitter, and now and then a spike on top.
type Net is Data:
  Net{base: U32, jitter: U32, percent: U32, spike: U32}

# What the mage knows about its own clicks: when it cast, and the latest arrival so far (clicks never overtake).
type Sent is Data:
  Sent{cast: U32, last: U32}

type Best is Data:
  Best{score: U32, i: U32}

# A click: what is 1 for the cast, 2 for the walk.
type Shot is Data:
  Shot{now: U32, seen: U32, what: U32, arrives: U32, dir: U32, left: U32, score: U32}

def mix(x: U32) -> U32:
  +a = (x * 2654435761 : U32)
  +b = ((a .^. (a >> 15n : U32) : U32) * 2246822519 : U32)
  +c = ((b .^. (b >> 13n : U32) : U32) * 3266489917 : U32)
  (c .^. (c >> 16n : U32) : U32)

def delay(n: Net, +r: U32) -> U32:
  match n:
    case Net{base, jitter, percent, spike}:
      (base + r % jitter + A.pick((((r >> 16n : U32) % 100 : U32) < percent : U32), spike, 0) : U32)

# A plan is a number. Before the cast: aim 2 bits, retreat side 2, retreat length 1, walk click 3, wait 2.
# After it: retreat side 2, length 1, wait before the walk click 3.
def quarter(i: U32) -> U32:
  ((i .&. 3 : U32) * 2 : U32)

def cells(bit: U32) -> U32:
  (3 + (bit .&. 1 : U32) : U32)

def wait_of(i: U32) -> U32:
  +k = ((i >> 8n : U32) .&. 3 : U32)
  A.pick(U32.is_eq(k, 0), 0, A.pick(U32.is_eq(k, 1), 100, A.pick(U32.is_eq(k, 2), 300, 600)))

def mail_before(+i: U32, now: U32, r1: U32, r2: U32) -> D.Mail:
  +at = (now + wait_of(i) : U32)
  +there = (at + r1 : U32)
  D.Mail{(there + 1 : U32), quarter(i), (U32.max(there, (at + 550 + ((i >> 5n : U32) .&. 7 : U32) * 100 + r2 : U32)) + 1 : U32), quarter((i >> 2n : U32)), cells((i >> 4n : U32))}

def mail_after(+i: U32, now: U32, r1: U32, r2: U32, seen: U32, cast: U32, +pending: Bool, aim: U32) -> D.Mail:
  +there = A.pick(pending, U32.max((seen + 1 : U32), (cast + r1 : U32)), D.none())
  D.Mail{there, aim, (U32.max(A.pick(pending, there, 0), (now + ((i >> 3n : U32) .&. 7 : U32) * 100 + r2 : U32)) + 1 : U32), quarter(i), cells((i >> 2n : U32))}

def worth(+s: D.World) -> U32:
  (D.hits_of(s) + A.pick(U32.is_eq(D.end_of(s), 2), 40, 0) : U32)

# Imagine one future from what the client saw. The server's clock phases are unknown, so they are drawn.
def imagine(s: D.World, after: Bool, now: U32, cast: U32, +net: Net, i: U32, +seed: U32) -> U32:
  match s after:
    case D.World{+t, hits, end, _, _, mob, hero, fire, D.Mail{mc, aim, _, _, _}} False{}:
      +r = mix(seed)
      worth(D.until(D.World{t, hits, end, (r % 100 : U32), ((r >> 8n : U32) % 100 : U32), mob, hero, fire,
        mail_before(i, now, delay(net, mix((seed + 1 : U32))), delay(net, mix((seed + 2 : U32))))}, (t + 20000 : U32)))
    case D.World{t, hits, end, _, _, mob, hero, fire, D.Mail{mc, aim, _, _, _}} True{}:
      +r = mix(seed)
      worth(D.until(D.World{t, hits, end, (r % 100 : U32), ((r >> 8n : U32) % 100 : U32), mob, hero, fire,
        mail_after(i, now, delay(net, mix((seed + 1 : U32))), delay(net, mix((seed + 2 : U32))), t, cast, U32.is_ne(mc, D.none()), aim)}, (t + 20000 : U32)))

# Every plan is tried on the same futures, so the comparison is fair.
def average(n: Nat, +s: D.World, +after: Bool, +now: U32, +cast: U32, +net: Net, +i: U32, +seed: U32, sum: U32) -> U32:
  match n:
    case 0n:
      sum
    case 1n+p:
      average(p, s, after, now, cast, net, i, (seed + 16 : U32), (sum + imagine(s, after, now, cast, net, i, seed) : U32))

def better(a: Best, b: Best) -> Best:
  match a b:
    case Best{+sa, ia} Best{+sb, ib}:
      +c = (sa >= sb : U32)
      Best{A.pick(c, sa, sb), A.pick(c, ia, ib)}

def search(d: Nat, +i: U32, +s: D.World, +after: Bool, +now: U32, +cast: U32, +net: Net, +seed: U32) -> Best:
  match d:
    case 0n:
      Best{average(8n, s, after, now, cast, net, i, seed, 0), i}
    case 1n+p:
      +p = p
      a b = search(p, (i * 2 : U32), s, after, now, cast, net, seed) search(p, (i * 2 + 1 : U32), s, after, now, cast, net, seed)
      better(a, b)

# --- a fixed rule to compare with: fire beside the mob's line once it is `reach` cells away, step 4 cells back 700 ms later ---

def rule.go(after: Bool, aim: U32, back: U32, close: Bool, ready: Bool) -> Best:
  match after:
    case False{}:
      Best{0, (aim + back * 4 + A.pick(close, 0, 256) : U32)}
    case True{}:
      Best{0, (back + 4 + A.pick(ready, 0, 8) : U32)}

def rule(s: D.World, after: Bool, now: U32, cast: U32, reach: U32) -> Best:
  match s after:
    case D.World{_, _, _, _, _, D.Mob{+x, +y, _, _, _, _, _, _}, D.Hero{+hx, +hy, _, _, _, _, _, _}, _, _} after:
      +tall = (A.gap(x, hx) <= A.gap(y, hy) : U32)
      +ns = A.pick((y >= hy : U32), 0, 2)
      +we = A.pick((x < hx : U32), 1, 3)
      back = ((A.pick(tall, ns, we) + 2 : U32) .&. 3 : U32)
      rule.go(after, A.pick(tall, we, ns), back, (D.dist(x, y, hx, hy) <= reach : U32), (now >= cast + 700 : U32))

# who 0: the search, else the rule with that reach. phase 0: before the cast, 1: before the walk, 2: nothing to decide.
def decide(who: U32, phase: U32, s: D.World, now: U32, cast: U32, net: Net, seed: U32) -> Best:
  match who phase:
    case _ 2:
      Best{0, 1023}
    case 0 0:
      search(10n, 0, s, False{}, now, cast, net, seed)
    case 0 _:
      search(6n, 0, s, True{}, now, cast, net, seed)
    case reach 0:
      rule(s, False{}, now, cast, reach)
    case reach _:
      rule(s, True{}, now, cast, reach)

# --- the real exchange ---

def phase_of(s: D.World, cast: U32) -> U32:
  match s:
    case D.World{_, _, _, _, _, _, D.Hero{x, y, _, left, _, _, _, _}, _, D.Mail{_, _, walk, _, _}}:
      still = U32.is_eq(x, 64) && U32.is_eq(y, 64) && U32.is_eq(left, 0) && U32.is_eq(walk, D.none())
      A.pick(U32.is_eq(cast, D.none()), 0, A.pick(still, 1, 2))

def post(s: D.World, m: D.Mail) -> D.World:
  match s:
    case D.World{t, hits, end, pf, pa, mob, hero, fire, _}:
      D.World{t, hits, end, pf, pa, mob, hero, fire, m}

def mail_of(s: D.World) -> D.Mail:
  match s:
    case D.World{_, _, _, _, _, _, _, _, m}:
      m

type Table is Data:
  Table{s: D.World, sent: Sent, shots: List<&2, Shot>}

# kind 0: keep waiting, 1: send the cast, 2: send the walk.
def click(kind: U32, +s: D.World, m: D.Mail, sent: Sent, shots: List<&2, Shot>, b: Best, +now: U32, took: U32) -> Table:
  match kind m sent b:
    case 1 D.Mail{_, _, walk, dir, left} Sent{_, last} Best{score, +i}:
      +there = U32.max(last, (now + took + 1 : U32))
      Table{post(s, D.Mail{there, quarter(i), walk, dir, left}), Sent{now, there}, Shot{now, D.time_of(s), 1, there, quarter(i), 0, score} <> shots}
    case 2 D.Mail{cast, aim, _, _, _} Sent{at, last} Best{score, +i}:
      +there = U32.max(last, (now + took + 1 : U32))
      +left = cells((i >> 2n : U32))
      Table{post(s, D.Mail{cast, aim, there, quarter(i), left}), Sent{at, there}, Shot{now, D.time_of(s), 2, there, quarter(i), left, score} <> shots}
    case _ _ sent _:
      Table{s, sent, shots}

def act(b: Best, +phase: U32, t: Table, now: U32, took: U32) -> Table:
  match b t:
    case Best{score, +i} Table{+s, sent, shots}:
      go = A.pick(U32.is_eq(phase, 0), A.pick(U32.is_eq((i >> 8n : U32), 0), 1, 0),
        A.pick(U32.is_eq(phase, 1) && U32.is_eq((i >> 3n : U32), 0), 2, 0))
      click(go, s, mail_of(s), sent, shots, Best{score, i}, now, took)

def cast_of(t: Table) -> U32:
  match t:
    case Table{_, Sent{cast, _}, _}:
      cast

def world_of(t: Table) -> D.World:
  match t:
    case Table{s, _, _}:
      s

def see(t: Table, limit: U32) -> Table:
  match t:
    case Table{s, sent, shots}:
      Table{D.until(s, limit), sent, shots}

# Every 50 ms the client looks at a delayed picture of the server and may click.
# net is the real connection, guess is the one the agent believes in.
def episode(fuel: Nat, stop: Bool, t: Table, +now: U32, view: U32, +who: U32, +net: Net, +guess: Net, +seed: U32) -> Table:
  match fuel stop:
    case 0n _:
      t
    case 1n+_ True{}:
      t
    case 1n+f False{}:
      +r = mix((seed + now * 7 : U32))
      lag = delay(net, r)
      +seen = U32.max(view, (now - U32.min(now, lag) : U32))
      +v = see(t, seen)
      +w = world_of(v)
      +phase = A.pick(U32.is_ne(D.end_of(w), 0), 2, phase_of(w, cast_of(v)))
      b = decide(who, phase, w, now, cast_of(v), guess, (r + 99991 : U32))
      u = act(b, phase, v, now, delay(net, mix((r + 5 : U32))))
      episode(f, U32.is_ne(D.end_of(w), 0), u, (now + 50 : U32), seen, who, net, guess, seed)

# The mage at (64,64); the mob 9 to 12 cells away along one axis, up to 8 aside along the other.
def opening(seed: U32) -> D.World:
  +r = mix(seed)
  +far = (9 + r % 4 : U32)
  side = ((r >> 4n : U32) % 17 : U32)
  +up = U32.is_eq(((r >> 9n : U32) .&. 1 : U32), 0)
  +major = A.pick(U32.is_eq(((r >> 10n : U32) .&. 1 : U32), 0), (64 + far : U32), (64 - far : U32))
  +minor = (56 + side : U32)
  D.World{0, 0, 0, ((r >> 11n : U32) % 100 : U32), ((r >> 16n : U32) % 100 : U32),
    D.Mob{A.pick(up, minor, major), A.pick(up, major, minor), 0, 0, 0, D.none(), 0, (150 + ((r >> 23n : U32) % 6 : U32) * 10 : U32)},
    D.Hero{64, 64, 0, 0, D.none(), D.none(), 0, 0}, D.Fire{0, 0, 0, 0, 0, 0, D.none()},
    D.Mail{D.none(), 0, D.none(), 0, 0}}

def fight(+seed: U32, who: U32, net: Net, guess: Net) -> Table:
  episode(1200n, False{}, Table{opening(seed), Sent{D.none(), 0}, Nil{}}, 0, 0, who, net, guess, mix((seed + 777 : U32)))
