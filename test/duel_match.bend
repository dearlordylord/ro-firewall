import Base
import ../src/astar.bend as A
import ../src/world.bend as W
import ../src/duel.bend as D
import ../src/agent.bend as G
import ../src/hunt.bend as H

# On an empty map with one mob, hunt.bend must agree with duel.bend: same hits, and the mage
# is hit exactly when the duel says the mob reached it. A duel stops at that moment; the hunt goes
# on, so a fire hit in the same millisecond may be counted on top.
def walls(n: Nat, a: Array<U32>, +y: U32) -> Array<U32>:
  match n:
    case 0n:
      a
    case 1n+p:
      a[(3072 + y : U32)] <- A.pick(U32.is_eq(y, 0) || U32.is_eq(y, 31), 4294967295, 2147483649)
      walls(p, a, (y + 1 : U32))

# One hit takes one health point, so health counts hits. The duel is played around (64,64), this around (16,16).
def same_mob(m: D.Mob) -> H.Mob:
  match m:
    case D.Mob{x, y, d, _, _, _, _, speed}:
      H.Mob{H.Breed{1, speed, 1, 1000, 100, 1000, 1, 1000, 1, 0}, (x - 48 : U32), (y - 48 : U32), d, 0, 0, 0, H.none(), 0, H.none(), 0, 0, 1, 1000}

def same_world(s: D.World, m: H.Mail) -> H.World:
  match s:
    case D.World{_, _, _, pf, pa, mob, _, _, _}:
      H.World{0, pf, pa, H.Hero{16, 16, 0, 0, 0, H.none(), 0, H.none(), 0, 0, 6000, 800, 0, 0}, m, Nil{}, [same_mob(mob)]}

def cell(+d: U32, +n: U32) -> U32:
  W.at((16 + W.dx(d) * n : U32), (16 + W.dy(d) * n : U32))

def lost(ms: List<&2, H.Mob>) -> U32:
  match ms:
    case Con{m, _}:
      (1000 - H.hp_of(m) : U32)
    case Nil{}:
      9999

# 0: agree, 1: not.
def compare(l: H.Live, +hits: U32, +end: U32) -> Array<U32> & U32:
  match l:
    case H.Live{a, H.World{t, pf, pa, h, m, fs, +ms}}:
      hurt = (H.health(H.World{t, pf, pa, h, m, fs, ms}) < 6000 : U32)
      +n = lost(ms)
      ok = (U32.is_eq(n, hits) || (U32.is_eq(end, 1) && U32.is_eq(n, (hits + 1 : U32)))) && U32.is_eq(A.pick(hurt, 1, 0), A.pick(U32.is_eq(end, 1), 1, 0))
      (a, A.pick(ok, 0, 1))

def one(a: Array<U32>, +seed: U32) -> Array<U32> & U32:
  +r = G.mix((seed + 500009 : U32))
  +aim = ((r .&. 3 : U32) * 2 : U32)
  +dir = (((r >> 2n : U32) .&. 3 : U32) * 2 : U32)
  +left = (3 + ((r >> 4n : U32) .&. 1 : U32) : U32)
  +at = (1 + (r >> 5n : U32) % 900 : U32)
  +walk = (at + 400 + (r >> 16n : U32) % 700 : U32)
  +open = G.opening(seed)
  +end = D.until(G.post(open, D.Mail{at, aim, walk, dir, left}), 20000)
  compare(H.until(a, same_world(open, H.Mail{H.none(), 0, at, cell(aim, 1), walk, cell(dir, left)}), D.time_of(end)), D.hits_of(end), D.end_of(end))

def count(n: Nat, r: Array<U32> & U32, +seed: U32, bad: U32) -> U32:
  match n r:
    case 0n Tuple{_, b}:
      (bad + b : U32)
    case 1n+p Tuple{a, b}:
      count(p, one(a, seed), (seed + 1 : U32), (bad + b : U32))

def spread(d: Nat, +i: U32) -> U32:
  match d:
    case 0n:
      count(256n, (walls(32n, [0 : U32*4096n], 0), 0), (i * 256 : U32), 0)
    case 1n+p:
      +p = p
      a b = spread(p, (i * 2 : U32)) spread(p, (i * 2 + 1 : U32))
      (a + b : U32)

def main() -> IO(Unit):
  IO.print("disagreements " ++ U32.show(spread(6n, 0)) ++ " of 16384")
