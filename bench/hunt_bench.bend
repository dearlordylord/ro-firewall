import Base
import ../src/world.bend as W
import ../src/hunt.bend as H
import ../src/scenes.bend as S

# Speed and sanity of the many-mob world: every scene, the mage casts once and steps back.
def load(rows: List<&2, U32>, a: Array<U32>, +y: U32) -> Array<U32>:
  match rows:
    case Nil{}:
      a
    case Con{r, rest}:
      a[(3072 + y : U32)] <- r
      load(rest, a, (y + 1 : U32))

def opening(hero: U32, ms: List<&2, H.Mob>, r: U32) -> H.World:
  +hero = hero
  +r = r
  H.World{0, ((r * 37 : U32) % 100 : U32), (r % 100 : U32), H.Hero{H.cx(hero), H.cy(hero), 0, 0, 0, H.none(), 0, H.none(), 0, 0, 6000, 800, 0, 0},
    H.Mail{H.none(), 0, 1500, (hero + 1 : U32), 2300, (hero - 96 : U32)}, Nil{}, ms}

type Sum is Data:
  Sum{gain: U32, hp: U32, t: U32}

def mobs(s: H.World) -> List<&2, H.Mob>:
  match s:
    case H.World{_, _, _, _, _, _, ms}:
      ms

def loop(n: Nat, l: H.Live, +hero: U32, +ms: List<&2, H.Mob>, +r: U32, sum: U32) -> U32:
  match n l:
    case 0n H.Live{_, +s}:
      (sum + H.gain(mobs(s)) + H.health(s) : U32)
    case 1n+p H.Live{a, +s}:
      loop(p, H.until(a, opening(hero, ms, r), 7000), hero, ms, (r + 7 : U32), (sum + H.gain(mobs(s)) + H.health(s) : U32))

def scene_sum(s: S.Scene, n: Nat) -> U32:
  match s:
    case S.Scene{rows, +hero, +ms}:
      loop(n, H.Live{load(rows, [0 : U32*4096n], 0), opening(hero, ms, 0)}, hero, ms, 1, 0)

def spread(d: Nat, +i: U32) -> U32:
  match d:
    case 0n:
      scene_sum(S.scene((i % S.count() : U32)), 128n)
    case 1n+p:
      +p = p
      a b = spread(p, (i * 2 : U32)) spread(p, (i * 2 + 1 : U32))
      (a + b : U32)

def show(n: Nat, +i: U32) -> IO(Unit):
  match n:
    case 0n:
      IO.pure(Unit, Unit{})
    case 1n+p:
      do IO<Unit>:
        IO.print(U32.show(i) ++ ": " ++ U32.show(scene_sum(S.scene(i), 1n)))
        show(p, (i + 1 : U32))

def main() -> IO(Unit):
  do IO<Unit>:
    a : Nat <- IO.now()
    s : U32 = spread(7n, 0)
    IO.print("sum " ++ U32.show(s))
    b : Nat <- IO.now()
    IO.print("16384 rollouts of 7 s, ms " ++ Nat.show(Nat.sub(b, a)))
    show(12n, 0)
