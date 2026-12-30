import Base
import ../src/astar.bend as A
import ../src/hunt.bend as H
import ../src/agent.bend as G
import ../src/scenes.bend as S
import ../src/pilot.bend as P

# usage: hunts FIRST_SCENE COUNT SECONDS WHO SEED   (WHO 0: the search, 1: the rule alone)
def net() -> G.Net:
  G.Net{60, 80, 5, 300}

# "kind+" for a dead mob, "kind" for a live one that is awake.
def fates.go(dead: Bool, awake: Bool, id: U32) -> String:
  match dead awake:
    case True{} _:
      " " ++ U32.show(id) ++ "+"
    case False{} True{}:
      " " ++ U32.show(id)
    case False{} False{}:
      ""

def fates(ms: List<&2, H.Mob>) -> String:
  match ms:
    case Nil{}:
      ""
    case Con{H.Mob{H.Breed{id, _, _, _, _, _, _, _, _, _}, _, _, _, _, _, _, _, _, _, _, _, awake, hp}, rest}:
      fates.go(U32.is_eq(hp, 0), U32.is_eq(awake, 1), id) ++ fates(rest)

# When the last mob to die died, 0 if none did. A dead mob keeps that time in `wait`.
def last_kill(ms: List<&2, H.Mob>) -> U32:
  match ms:
    case Nil{}:
      0
    case Con{H.Mob{_, _, _, _, _, _, _, _, _, _, _, wait, _, hp}, rest}:
      U32.max(A.pick(U32.is_eq(hp, 0), wait, 0), last_kill(rest))

# SP spent and the time of the last kill in ms.
def spent(s: H.World) -> String:
  match s:
    case H.World{_, _, _, H.Hero{_, _, _, _, _, _, _, _, _, _, _, sp, _, _}, _, _, ms}:
      " sp " ++ U32.show((800 - sp : U32)) ++ " last " ++ U32.show(last_kill(ms))

def line(s: H.World) -> String:
  match s:
    case H.World{t, _, _, H.Hero{_, _, _, _, _, _, _, _, _, _, hp, _, _, _}, _, _, +ms}:
      " health " ++ U32.show(hp) ++ " gain " ++ U32.show(H.gain(ms)) ++ " time " ++ U32.show((t / 1000 : U32)) ++ fates(ms)

def result(t: P.Table) -> String:
  match t:
    case P.Table{H.Live{_, +s}, _, posts}:
      line(s) ++ " moves " ++ Nat.show(List.length(&2, P.Post, posts)) ++ spent(s)

def play(s: S.Scene, steps: Nat, who: U32, seed: U32) -> String:
  match s:
    case S.Scene{rows, hero, ms}:
      result(P.start(steps, rows, hero, ms, who, net(), P.usual(), seed))

def go(n: Nat, +i: U32, +steps: Nat, +who: U32, +seed: U32) -> IO(Unit):
  match n:
    case 0n:
      IO.pure(Unit, Unit{})
    case 1n+p:
      do IO<Unit>:
        IO.print("scene " ++ U32.show(i) ++ " who " ++ U32.show(who) ++ play(S.scene(i), steps, who, (i * 1000 + seed : U32)))
        go(p, (i + 1 : U32), steps, who, seed)

def number(x: Maybe<&2, U32>) -> U32:
  match x:
    case Some{v}:
      v
    case None{}:
      0

def read(x: String) -> U32:
  number(U32.read(x))

def told(args: List<String>) -> IO(Unit):
  match args:
    case Con{_, Con{a, Con{b, Con{c, Con{d, Con{e, _}}}}}}:
      go(U32.to_nat(read(b)), read(a), U32.to_nat((read(c) * 20 : U32)), read(d), read(e))
    case _:
      IO.print("usage: hunts FIRST COUNT SECONDS WHO SEED")

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    told(args)
