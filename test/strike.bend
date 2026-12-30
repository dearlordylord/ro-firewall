import Base
import ../src/world.bend as W
import ../src/hunt.bend as H
import ./duel_match.bend as M

# The mob is burnt, finishes its step next to the mage, strikes, and only then flies back.
# The mage stands at (16,16); the fire is on (17,18), one cell short of touching it.
# Prints, per mob speed and clock phase, the first strike under fire: time, mob row, fire hits, mage health.
def start(speed: U32, pf: U32) -> H.World:
  H.World{0, pf, 0, H.Hero{16, 16, 0, 0, 0, H.none(), 0, H.none(), 0, 0, 6000, 800, 0, 0}, H.Mail{H.none(), 0, H.none(), 0, H.none(), 0},
    [H.Flame{W.at(17, 18), 12, 60000}],
    [H.Mob{H.Breed{1, speed, 1, 1000, 100, 1000, 1, 1000, 1, 0}, 17, 24, 0, 0, 0, 0, H.none(), 0, H.none(), 0, 0, 1, 1000}]}

def row(ms: List<&2, H.Mob>) -> U32:
  match ms:
    case Con{H.Mob{_, _, y, _, _, _, _, _, _, _, _, _, _, _}, _}:
      y
    case Nil{}:
      0

type Seen is Type:
  Seen{a: Array<U32>, line: String, hurt: U32}

def look(l: H.Live) -> Seen:
  match l:
    case H.Live{a, H.World{+t, pf, pa, h, m, fs, +ms}}:
      +hp = H.health(H.World{t, pf, pa, h, m, fs, ms})
      Seen{a, "t " ++ U32.show(t) ++ " row " ++ U32.show(row(ms)) ++ " hits " ++ U32.show(M.lost(ms)) ++ " health " ++ U32.show(hp), (6000 - hp : U32)}

# Walk the clock until the mage is hurt or the time is up.
def watch(n: Nat, s: Seen, +w: H.World, +limit: U32) -> IO(Unit):
  match n s:
    case 0n Seen{_, _, _}:
      IO.pure(Unit, Unit{})
    case 1n+p Seen{a, line, 0}:
      watch(p, look(H.until(a, w, limit)), w, (limit + 1 : U32))
    case 1n+_ Seen{_, line, _}:
      IO.print(line)

def tries(n: Nat, +speed: U32, +pf: U32) -> IO(Unit):
  match n:
    case 0n:
      IO.pure(Unit, Unit{})
    case 1n+p:
      do IO<Unit>:
        IO.write("speed " ++ U32.show(speed) ++ " fire phase " ++ U32.show(pf) ++ ": ")
        watch(9000n, Seen{M.walls(32n, [0 : U32*4096n], 0), "", 0}, start(speed, pf), 1)
        tries(p, speed, (pf + 10 : U32))

def main() -> IO(Unit):
  do IO<Unit>:
    tries(10n, 100, 0)
    tries(10n, 150, 0)
    tries(10n, 200, 0)
    tries(10n, 300, 0)
