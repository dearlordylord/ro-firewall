import Base
import ../../src/astar.bend as A
import ../../src/hunt.bend as H
import ../../src/agent.bend as G
import ../../src/pilot.bend as P

# The core as a service for the browser: one request per run, words in, text out. Nothing is kept
# between requests; the state travels as numbers: 32 map rows, the clocks, the mage, the clicks in flight,
# the flames and the mobs. The page splits the search over workers and draws.
#
#   0 NET BREED                          what a kind of mob is worth to this mage
#   1 NOW VIEW NEXT LIMIT SEED NET STATE  run the exchange until the mage must choose, or until LIMIT
#   2 STATE                              the moves a player could make now
#   3 SAMPLES NOW SEED NET TASTE N I.. STATE  how N moves do, as sums over the samples
#   4 I NOW SEED NET STATE             make move I

type Read is Data:
  Read{s: H.World, rows: List<&2, U32>}

type Got<-A: Data> is Data:
  Got{x: A, rest: List<&2, U32>}

def nothing() -> H.World:
  H.World{0, 0, 0, H.Hero{0, 0, 0, 0, 0, H.none(), 0, H.none(), 0, 0, 0, 0, 0, 0}, H.Mail{H.none(), 0, H.none(), 0, H.none(), 0}, Nil{}, Nil{}}

def split(n: Nat, xs: List<&2, U32>, acc: List<&2, U32>) -> Got<List<&2, U32>>:
  match n xs:
    case 0n rest:
      Got{List.reverse(&2, U32, acc), rest}
    case 1n+p Con{x, rest}:
      split(p, rest, x <> acc)
    case 1n+_ Nil{}:
      Got{List.reverse(&2, U32, acc), Nil{}}

def mobs(n: Nat, xs: List<&2, U32>) -> List<&2, H.Mob>:
  match n xs:
    case 1n+p Con{id, Con{speed, Con{range, Con{delay, Con{bite, Con{max, Con{burnt, Con{worth, Con{hold, Con{prize, Con{mx, Con{y_, Con{d_, Con{lo_, Con{hi_, Con{len_, Con{due_, Con{step_, Con{burn_, Con{swing_, Con{wait_, Con{awake_, Con{hp_, rest}}}}}}}}}}}}}}}}}}}}}}}:
      H.Mob{H.Breed{id, speed, range, delay, bite, max, burnt, worth, hold, prize}, mx, y_, d_, lo_, hi_, len_, due_, step_, burn_, swing_, wait_, awake_, hp_} <> mobs(p, rest)
    case _ _:
      Nil{}

type Fires is Data:
  Fires{fs: List<&2, H.Flame>, rest: List<&2, U32>}

def flames(n: Nat, xs: List<&2, U32>, acc: List<&2, H.Flame>) -> Fires:
  match n xs:
    case 1n+p Con{c, Con{k, Con{until, rest}}}:
      flames(p, rest, H.Flame{c, k, until} <> acc)
    case _ rest:
      Fires{List.reverse(&2, H.Flame, acc), rest}

def crowd(xs: List<&2, U32>) -> List<&2, H.Mob>:
  match xs:
    case Con{n, rest}:
      mobs(U32.to_nat(n), rest)
    case Nil{}:
      Nil{}

def finish(f: Fires, t: U32, pf: U32, pa: U32, h: H.Hero, m: H.Mail) -> H.World:
  match f:
    case Fires{fs, rest}:
      H.World{t, pf, pa, h, m, fs, crowd(rest)}

def world(xs: List<&2, U32>) -> H.World:
  match xs:
    case Con{t, Con{pf, Con{pa, Con{x, Con{y, Con{lo, Con{hi, Con{len, Con{due, Con{step, Con{cast, Con{tc, Con{lock, Con{hp, Con{sp, Con{cool, Con{dex, Con{at1, Con{to1, Con{at2, Con{to2, Con{at3, Con{to3, Con{n, rest}}}}}}}}}}}}}}}}}}}}}}}}:
      finish(flames(U32.to_nat(n), rest, Nil{}), t, pf, pa, H.Hero{x, y, lo, hi, len, due, step, cast, tc, lock, hp, sp, cool, dex}, H.Mail{at1, to1, at2, to2, at3, to3})
    case _:
      nothing()

def state.go(g: Got<List<&2, U32>>) -> Read:
  match g:
    case Got{rows, rest}:
      Read{world(rest), rows}

def state(xs: List<&2, U32>) -> Read:
  state.go(split(32n, xs, Nil{}))

# --- writing ---

def nums(xs: List<&2, U32>) -> String:
  match xs:
    case Nil{}:
      ""
    case Con{x, rest}:
      U32.show(x) ++ " " ++ nums(rest)

def flames_text(fs: List<&2, H.Flame>) -> String:
  match fs:
    case Nil{}:
      ""
    case Con{H.Flame{c, n, until}, rest}:
      nums([c, n, until]) ++ flames_text(rest)

def mobs_text(ms: List<&2, H.Mob>) -> String:
  match ms:
    case Nil{}:
      ""
    case Con{H.Mob{H.Breed{id, speed, range, delay, bite, max, burnt, worth, hold, prize}, mx, y_, d_, lo_, hi_, len_, due_, step_, burn_, swing_, wait_, awake_, hp_}, rest}:
      nums([id, speed, range, delay, bite, max, burnt, worth, hold, prize, mx, y_, d_, lo_, hi_, len_, due_, step_, burn_, swing_, wait_, awake_, hp_]) ++ mobs_text(rest)

def world_text(s: H.World) -> String:
  match s:
    case H.World{t, pf, pa, H.Hero{x, y, lo, hi, len, due, step, cast, tc, lock, hp, sp, cool, dex}, H.Mail{at1, to1, at2, to2, at3, to3}, +fs, +ms}:
      nums([t, pf, pa, x, y, lo, hi, len, due, step, cast, tc, lock, hp, sp, cool, dex, at1, to1, at2, to2, at3, to3]) ++ Nat.show(List.length(&2, H.Flame, fs)) ++ " " ++ flames_text(fs) ++ Nat.show(List.length(&2, H.Mob, ms)) ++ " " ++ mobs_text(ms)

# --- requests ---

# The state after the last event, as text, and what comes next.
type Reel is Type:
  Reel{over: Bool, n: U32, l: H.Live, text: String}

def reel.go(r: H.Turn) -> Reel:
  match r:
    case H.Turn{over, n, H.Live{a, +s}}:
      Reel{over, n, H.Live{a, s}, "f " ++ world_text(s)}

def reel(l: H.Live, limit: U32) -> Reel:
  reel.go(H.ahead(l, limit))

# Play events up to limit and print the state after each.
def film(fuel: Nat, r: Reel, fresh: Bool, +limit: U32) -> IO(H.Live):
  match fuel r fresh:
    case 1n+f Reel{False{}, n, H.Live{a, s}, text} True{}:
      do IO<H.Live>:
        IO.print(text)
        film(f, reel(H.event(a, s, n), limit), True{}, limit)
    case 1n+f Reel{False{}, n, H.Live{a, s}, _} False{}:
      film(f, reel(H.event(a, s, n), limit), True{}, limit)
    case _ Reel{_, _, l, text} True{}:
      do IO<H.Live>:
        IO.print(text)
        IO.pure(H.Live, l)
    case _ Reel{_, _, l, _} False{}:
      IO.pure(H.Live, l)

# kind 0: go on, 1: the mage must choose, 2: over.
type Pause is Type:
  Pause{kind: U32, l: H.Live}

def weigh(l: H.Live, +now: U32, next: U32, limit: U32) -> Pause:
  match l:
    case H.Live{a, +s}:
      over = U32.is_eq(H.health(s), 0) || (now >= limit : U32)
      Pause{A.pick(U32.is_eq(H.health(s), 0), 2, A.pick((now >= next : U32) && P.ready(s), 1, A.pick(over, 2, 0))), H.Live{a, s}}

def final(l: H.Live) -> String:
  match l:
    case H.Live{_, s}:
      world_text(s)

# The client's clock: every 50 ms a delayed picture, until the mage is free to choose. now is the next tick.
def go(fuel: Nat, p: Pause, +now: U32, view: U32, +next: U32, +limit: U32, +net: G.Net, +seed: U32) -> IO(Unit):
  match fuel p:
    case 1n+f Pause{0, l}:
      +seen = U32.max(view, (now - U32.min(now, G.delay(net, G.mix((seed + now * 7 : U32)))) : U32))
      do IO<Unit>:
        m : H.Live <- film(60000n, reel(l, seen), False{}, seen)
        IO.print("v " ++ U32.show(now) ++ " " ++ U32.show(seen))
        go(f, weigh(m, now, next, limit), (now + 50 : U32), seen, next, limit, net, seed)
    case 1n+_ Pause{1, l}:
      IO.print("choose " ++ U32.show((now - 50 : U32)) ++ " " ++ U32.show(view) ++ " " ++ final(l))
    case _ Pause{_, l}:
      IO.print("over " ++ U32.show((now - 50 : U32)) ++ " " ++ U32.show(view) ++ " " ++ final(l))

def go_on(r: Read, now: U32, view: U32, next: U32, limit: U32, seed: U32, net: G.Net) -> IO(Unit):
  match r:
    case Read{s, rows}:
      go(2000n, Pause{0, H.Live{P.fresh(rows), s}}, now, view, next, limit, net, seed)

def ids(cs: List<&2, P.Cand>) -> List<&2, U32>:
  match cs:
    case Nil{}:
      Nil{}
    case Con{P.Cand{i, _}, rest}:
      i <> ids(rest)

def sums(cs: List<&2, P.Cand>) -> List<&2, U32>:
  match cs:
    case Nil{}:
      Nil{}
    case Con{P.Cand{_, sum}, rest}:
      sum <> sums(rest)

def cands(xs: List<&2, U32>) -> List<&2, P.Cand>:
  match xs:
    case Nil{}:
      Nil{}
    case Con{i, rest}:
      P.Cand{i, 0} <> cands(rest)

def moves(r: Read) -> IO(Unit):
  match r:
    case Read{+s, rows}:
      IO.print(nums(ids(P.sift(P.all(U32.to_nat(P.moves_known()), (P.moves_known() - 1 : U32)), P.Sieve{P.fresh(rows), Nil{}}, P.here_of(s), P.casts_now(s)))))

def judge.go(r: Read, chosen: List<&2, U32>, n: U32, now: U32, seed: U32, net: G.Net, taste: P.Taste) -> IO(Unit):
  match r:
    case Read{s, rows}:
      IO.print(nums(sums(P.leaf(cands(chosen), P.Judged{P.fresh(rows), P.Cand{0, 0}}, True{}, U32.to_nat(n), s, now, P.believed(net), taste, seed))))

def judge(g: Got<List<&2, U32>>, n: U32, now: U32, seed: U32, net: G.Net, taste: P.Taste) -> IO(Unit):
  match g:
    case Got{chosen, rest}:
      judge.go(state(rest), chosen, n, now, seed, net, taste)

def acted(t: P.Table) -> IO(Unit):
  match t:
    case P.Table{H.Live{_, s}, next, _}:
      IO.print(U32.show(next) ++ " " ++ world_text(s))

def act(r: Read, +i: U32, now: U32, seed: U32, net: G.Net) -> IO(Unit):
  match r:
    case Read{+s, rows}:
      acted(P.carry(P.move(i, P.here_of(s), P.wall_time(s)), P.fresh(rows), s, now, i, net, seed, Nil{}))

def digits(x: Maybe<&2, U32>) -> U32:
  match x:
    case Some{v}:
      v
    case None{}:
      0

def numbers(xs: List<String>) -> List<&2, U32>:
  match xs:
    case Nil{}:
      Nil{}
    case Con{x, rest}:
      digits(U32.read(x)) <> numbers(rest)

# 0 prize, 1 go, 2 moves, 3 judge, 4 act
def serve(xs: List<&2, U32>) -> IO(Unit):
  match xs:
    case Con{0, Con{b, Con{j, Con{q, Con{k, Con{id, Con{speed, Con{range, Con{delay, Con{bite, Con{max, Con{burnt, Con{worth, Con{hold, _}}}}}}}}}}}}}}:
      IO.print(U32.show(P.prize_of(H.Breed{id, speed, range, delay, bite, max, burnt, worth, hold, 1}, G.Net{b, j, q, k})))
    case Con{1, Con{now, Con{view, Con{next, Con{limit, Con{seed, Con{b, Con{j, Con{q, Con{k, rest}}}}}}}}}}:
      go_on(state(rest), now, view, next, limit, seed, G.Net{b, j, q, k})
    case Con{2, rest}:
      moves(state(rest))
    case Con{3, Con{n, Con{now, Con{seed, Con{b, Con{j, Con{q, Con{k, Con{habit, Con{spare, Con{price, Con{walk, Con{roam, Con{count, rest}}}}}}}}}}}}}}:
      judge(split(U32.to_nat(count), rest, Nil{}), n, now, seed, G.Net{b, j, q, k}, P.Taste{habit, spare, price, walk, roam})
    case Con{4, Con{i, Con{now, Con{seed, Con{b, Con{j, Con{q, Con{k, rest}}}}}}}}:
      act(state(rest), i, now, seed, G.Net{b, j, q, k})
    case _:
      IO.print("?")

def tail(xs: List<String>) -> List<String>:
  match xs:
    case Nil{}:
      Nil{}
    case Con{_, rest}:
      rest

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    serve(numbers(tail(args)))
