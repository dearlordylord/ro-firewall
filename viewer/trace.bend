import Base
import ../src/astar.bend as A
import ../src/duel.bend as D
import ../src/agent.bend as G

# Replays fights from their clicks and prints them as JSON for the viewer.
def nums.go(xs: List<&2, U32>) -> String:
  match xs:
    case Nil{}:
      "null]"
    case Con{x, rest}:
      U32.show(x) ++ "," ++ nums.go(rest)

def nums(xs: List<&2, U32>) -> String:
  "[" ++ nums.go(xs)

def small(+t: U32) -> U32:
  U32.min(t, 99999)

def frame(s: D.World) -> String:
  match s:
    case D.World{t, hits, end, _, _, D.Mob{x, y, d, _, _, due, step, speed}, D.Hero{hx, hy, dir, left, hdue, cast, _, _}, D.Fire{fx, fy, vert, u, v, w, _}, _}:
      nums([t, x, y, small(due), step, hx, hy, dir, left, small(hdue), small(cast), fx, fy, vert, u, v, w, hits, end])

def shot(s: G.Shot) -> String:
  match s:
    case G.Shot{now, seen, what, arrives, dir, left, score}:
      nums([now, seen, what, arrives, dir, left, score])

def post.go(cast: Bool, m: D.Mail, s: D.World, at: U32, dir: U32, left: U32) -> D.World:
  match cast m:
    case True{} D.Mail{_, _, walk, wdir, wleft}:
      G.post(s, D.Mail{at, dir, walk, wdir, wleft})
    case False{} D.Mail{cast, aim, _, _, _}:
      G.post(s, D.Mail{cast, aim, at, dir, left})

def post(+s: D.World, h: G.Shot) -> D.World:
  match h:
    case G.Shot{_, _, what, arrives, dir, left, _}:
      post.go(U32.is_eq(what, 1), G.mail_of(s), s, arrives, dir, left)

def seen_of(shots: List<&2, G.Shot>) -> U32:
  match shots:
    case Con{G.Shot{_, seen, _, _, _, _, _}, _}:
      seen
    case Nil{}:
      D.none()

def choose(+s: D.World, shots: List<&2, G.Shot>) -> U32:
  A.pick(U32.is_ne(D.end_of(s), 0), 2, A.pick((D.upcoming(s, (D.time_of(s) + 1 : U32)) > seen_of(shots) : U32), 1, 0))

# mode 0: play the next event, 1: apply the next click, 2: the end.
def film(fuel: Nat, mode: U32, +s: D.World, +shots: List<&2, G.Shot>) -> IO(Unit):
  match fuel mode shots:
    case 0n _ _:
      IO.write("null")
    case 1n+_ 2 _:
      IO.write("null")
    case 1n+f 1 Con{h, rest}:
      +e = post(s, h)
      film(f, choose(e, rest), e, rest)
    case 1n+f _ rest:
      +e = D.event(D.at_time(s, D.upcoming(s, (D.time_of(s) + 1 : U32))))
      do IO<Unit>:
        IO.write(frame(e) ++ ",")
        film(f, choose(e, rest), e, rest)

# [client time, server time it sees]
def views(n: Nat, +now: U32, view: U32, +net: G.Net, +seed: U32) -> IO(Unit):
  match n:
    case 0n:
      IO.write("null")
    case 1n+p:
      +seen = U32.max(view, (now - U32.min(now, G.delay(net, G.mix((seed + now * 7 : U32)))) : U32))
      do IO<Unit>:
        IO.write(U32.show(seen) ++ ",")
        views(p, (now + 50 : U32), seen, net, seed)

def clicks_text(shots: List<&2, G.Shot>) -> String:
  match shots:
    case Nil{}:
      "null]"
    case Con{h, rest}:
      shot(h) ++ "," ++ clicks_text(rest)

def told(t: G.Table, +seed: U32, who: U32, net: G.Net) -> IO(Unit):
  match t:
    case G.Table{s, _, shots}:
      +clicks = List.reverse(&2, G.Shot, shots)
      +open = G.opening(seed)
      do IO<Unit>:
        IO.write("{\"seed\":" ++ U32.show(seed) ++ ",\"who\":" ++ U32.show(who) ++ ",\"shots\":[" ++ clicks_text(clicks) ++ ",\"frames\":[" ++ frame(open) ++ ",")
        film(4000n, choose(open, clicks), open, clicks)
        IO.write("],\"views\":[")
        views(330n, 0, 0, net, G.mix((seed + 777 : U32)))
        IO.print("]},")

def tell(n: Nat, +seed: U32, +net: G.Net) -> IO(Unit):
  match n:
    case 0n:
      IO.pure(Unit, Unit{})
    case 1n+p:
      do IO<Unit>:
        told(G.fight(seed, 0, net, net), seed, 0, net)
        told(G.fight(seed, 12, net, net), seed, 12, net)
        tell(p, (seed + 1 : U32), net)

def main() -> IO(Unit):
  do IO<Unit>:
    IO.print("[")
    tell(12n, 0, G.Net{60, 80, 0, 0})
    IO.print("null]")
