import Base
import ../src/hunt.bend as H
import ../src/agent.bend as G
import ../src/scenes.bend as S
import ../src/pilot.bend as P

# What hunting each kind of mob is worth, by the rule on an open field.
def show(ms: List<&2, H.Mob>) -> IO(Unit):
  match ms:
    case Nil{}:
      IO.pure(Unit, Unit{})
    case Con{H.Mob{H.Breed{+id, +speed, +range, +delay, +bite, +max, +burnt, +worth, +hold, _}, _, _, _, _, _, _, _, _, _, _, _, _, _}, rest}:
      do IO<Unit>:
        IO.print(U32.show(id) ++ " worth " ++ U32.show(worth) ++ " prize " ++ U32.show(P.prize_of(H.Breed{id, speed, range, delay, bite, max, burnt, worth, hold, 1}, G.Net{60, 80, 0, 0})))
        show(rest)

def mobs(s: S.Scene) -> List<&2, H.Mob>:
  match s:
    case S.Scene{_, _, ms}:
      ms

def scenes(n: Nat, +i: U32) -> IO(Unit):
  match n:
    case 0n:
      IO.pure(Unit, Unit{})
    case 1n+p:
      do IO<Unit>:
        show(mobs(S.scene(i)))
        scenes(p, (i + 1 : U32))

def main() -> IO(Unit):
  scenes(12n, 0)
