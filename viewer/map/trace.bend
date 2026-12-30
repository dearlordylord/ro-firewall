import Base
import ../../src/astar.bend as A
import ../../src/hunt.bend as H
import ../../src/agent.bend as G
import ../../src/scenes.bend as S
import ../../src/pilot.bend as P

# usage: trace SCENE SECONDS WHO. Plays a hunt, then replays it from its clicks as one JSON object.
def net() -> G.Net:
  G.Net{60, 80, 5, 300}

def num(x: U32) -> String:
  U32.show(U32.min(x, 9999999)) ++ ","

def nums(xs: List<&2, U32>) -> String:
  match xs:
    case Nil{}:
      "0"
    case Con{x, rest}:
      U32.show(x) ++ "," ++ nums(rest)

def flames(fs: List<&2, H.Flame>) -> String:
  match fs:
    case Nil{}:
      "0"
    case Con{H.Flame{c, n, until}, rest}:
      num(c) ++ num(n) ++ num(until) ++ flames(rest)

def mobs(ms: List<&2, H.Mob>) -> String:
  match ms:
    case Nil{}:
      "0"
    case Con{H.Mob{H.Breed{id, _, _, _, _, max, _, _, _, _}, x, y, _, _, _, _, due, step, _, swing, _, awake, hp}, rest}:
      num(id) ++ num(x) ++ num(y) ++ num(due) ++ num(step) ++ num(hp) ++ num(max) ++ num(awake) ++ num(swing) ++ mobs(rest)

def frame(s: H.World) -> String:
  match s:
    case H.World{t, _, _, H.Hero{x, y, _, _, len, due, step, cast, tc, _, hp, sp, cool, dex}, _, fs, ms}:
      "[" ++ num(t) ++ num(x) ++ num(y) ++ num(len) ++ num(due) ++ num(step) ++ num(cast) ++ num(tc) ++ num(hp) ++ "[" ++ flames(fs) ++ "],[" ++ mobs(ms) ++ "]],\n"

def shot(p: P.Post) -> String:
  match p:
    case P.Post{now, seen, i, H.Mail{a1, c1, a2, c2, a3, c3}}:
      "[" ++ num(now) ++ num(seen) ++ num(i) ++ num(a1) ++ num(c1) ++ num(a2) ++ num(c2) ++ num(a3) ++ num(c3) ++ "0],"

def shots(ps: List<&2, P.Post>) -> String:
  match ps:
    case Nil{}:
      "0"
    case Con{p, rest}:
      shot(p) ++ shots(rest)

def seen_of(ps: List<&2, P.Post>) -> U32:
  match ps:
    case Con{P.Post{_, seen, _, _}, _}:
      seen
    case Nil{}:
      H.none()

def posted(s: H.World, p: P.Post) -> H.World:
  match p:
    case P.Post{_, _, _, m}:
      P.post(s, m)

type Reel is Type:
  Reel{l: H.Live, mode: U32, n: U32, text: String}

# mode 0: play the next event at n, 1: apply the next click, 2: the end.
def reel(l: H.Live, ps: List<&2, P.Post>, limit: U32) -> Reel:
  match l:
    case H.Live{a, +s}:
      +n = H.upcoming(s, (H.time_of(s) + 1 : U32))
      over = (n > limit : U32) || U32.is_eq(H.health(s), 0)
      Reel{H.Live{a, s}, A.pick(over, 2, A.pick((n > seen_of(ps) : U32), 1, 0)), n, frame(s)}

def film(fuel: Nat, r: Reel, +ps: List<&2, P.Post>, +limit: U32) -> IO(Unit):
  match fuel r ps:
    case 1n+f Reel{H.Live{a, s}, 0, n, text} ps:
      do IO<Unit>:
        IO.write(text)
        film(f, reel(H.event(a, s, n), ps, limit), ps, limit)
    case 1n+f Reel{H.Live{a, s}, 1, _, _} Con{p, rest}:
      film(f, reel(H.Live{a, posted(s, p)}, rest, limit), rest, limit)
    case _ Reel{_, _, _, text} _:
      IO.write(text)

def views(n: Nat, +now: U32, view: U32, +seed: U32) -> IO(Unit):
  match n:
    case 0n:
      IO.write("0")
    case 1n+p:
      +seen = U32.max(view, (now - U32.min(now, G.delay(net(), G.mix((seed + now * 7 : U32)))) : U32))
      do IO<Unit>:
        IO.write(U32.show(seen) ++ ",")
        views(p, (now + 50 : U32), seen, seed)

def told(t: P.Table, i: U32, who: U32, +rows: List<&2, U32>, start: H.World, +seconds: U32, seed: U32) -> IO(Unit):
  match t:
    case P.Table{_, _, posts}:
      +ps = List.reverse(&2, P.Post, posts)
      do IO<Unit>:
        IO.write("{\"scene\":" ++ U32.show(i) ++ ",\"who\":" ++ U32.show(who) ++ ",\"rows\":[" ++ nums(rows) ++ "],\"shots\":[" ++ shots(ps) ++ "],\"views\":[")
        views(U32.to_nat((seconds * 20 : U32)), 0, 0, seed)
        IO.write("],\"frames\":[")
        film(200000n, reel(H.Live{P.fresh(rows), start}, ps, (seconds * 1000 : U32)), ps, (seconds * 1000 : U32))
        IO.print("0]}")

def tell(s: S.Scene, i: U32, +seconds: U32, +who: U32, +seed: U32) -> IO(Unit):
  match s:
    case S.Scene{+rows, +hero, +ms}:
      told(P.start(U32.to_nat((seconds * 20 : U32)), rows, hero, ms, who, net(), P.usual(), seed), i, who, rows, P.opening(hero, ms, seed), seconds, seed)

def number(x: Maybe<&2, U32>) -> U32:
  match x:
    case Some{v}:
      v
    case None{}:
      0

def read(x: String) -> U32:
  number(U32.read(x))

def asked(args: List<String>) -> IO(Unit):
  match args:
    case Con{_, Con{a, Con{b, Con{c, _}}}}:
      +i = read(a)
      tell(S.scene(i), i, read(b), read(c), (i + 41 : U32))
    case _:
      IO.print("usage: trace SCENE SECONDS WHO")

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    asked(args)
