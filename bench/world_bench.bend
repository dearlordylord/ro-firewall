import Base
import ../src/astar.bend as A
import ../src/world.bend as W
import ./astar_bench.bend as B

def row(+seed: U32, +y: U32) -> U32:
  +k = (seed * 64 + y : U32)
  A.pick(U32.is_eq(y, 0) || U32.is_eq(y, 31), 4294967295,
    (((B.mix(k) .&. B.mix((k + 77777 : U32)) : U32) .&. B.mix((k + 5555 : U32)) : U32) .|. 2147483649 : U32))

def rows(n: Nat, a: Array<U32>, +seed: U32, +y: U32) -> Array<U32>:
  match n:
    case 0n:
      a
    case 1n+p:
      a[(3072 + y : U32)] <- row(seed, y)
      rows(p, a, seed, (y + 1 : U32))

# Mob k starts 5 to 9 rows above the player, up to 8 columns aside.
def mob(+seed: U32, k: U32) -> W.Mob:
  +r = B.mix((seed * 8 + k + 3000017 : U32))
  W.Mob{(8 + r % 17 : U32), (15 + (r >> 8n : U32) % 5 : U32), 0, 0, 0, 0, W.none(), 0, 0, (150 + ((r >> 16n : U32) % 6 : U32) * 10 : U32)}

def spot(m: W.Mob) -> U32:
  match m:
    case W.Mob{x, y, _, _, _, _, _, _, _, _}:
      W.at(x, y)

def lit(r: Array<U32> & U32, a_x: U32) -> Array<U32> & U32:
  match r:
    case Tuple{a, row}:
      (a, A.pick(A.free(row, a_x), 12, 0))

def go3(r: Array<U32> & U32, u: U32, v: U32, ms: List<&2, W.Mob>, c: W.Conf) -> Array<U32> & U32:
  match r:
    case Tuple{a, w}:
      W.fight(a, ms, u, v, w, c)

def go2(r: Array<U32> & U32, u: U32, ms: List<&2, W.Mob>, c: W.Conf) -> Array<U32> & U32:
  match r:
    case Tuple{a, v}:
      go3(lit(a[W.rowslot(15)], 17), u, v, ms, c)

def go1(r: Array<U32> & U32, ms: List<&2, W.Mob>, c: W.Conf) -> Array<U32> & U32:
  match r:
    case Tuple{a, u}:
      go2(lit(a[W.rowslot(14)], 17), u, ms, c)

# The player stands at (16,10); the fire covers (17,13)..(17,15).
def one(a: Array<U32>, +seed: U32) -> Array<U32> & U32:
  +m0 = mob(seed, 0)
  +m1 = mob(seed, 1)
  +m2 = mob(seed, 2)
  a = B.open_at(B.open_at(B.open_at(B.open_at(rows(32n, a, seed, 0), 336), spot(m0)), spot(m1)), spot(m2))
  go1(lit(a[W.rowslot(13)], 17), [m0, m1, m2], W.Conf{16, 10, 17, 13, (seed % 100 : U32), ((seed * 7 : U32) % 100 : U32)})

def chunk(n: Nat, r: Array<U32> & U32, +seed: U32, sum: U32) -> U32:
  match n r:
    case 0n Tuple{_, h}:
      (sum * 33 + h : U32)
    case 1n+p Tuple{a, h}:
      chunk(p, one(a, seed), (seed + 1 : U32), (sum * 33 + h : U32))

def spread(d: Nat, +n: U32) -> U32:
  match d:
    case 0n:
      chunk(128n, ([0 : U32*4096n], 0), (n * 128 : U32), 0)
    case 1n+p:
      +p = p
      a b = spread(p, (n * 2 : U32)) spread(p, (n * 2 + 1 : U32))
      (a + b : U32)

def main() -> IO(Unit):
  do IO<Unit>:
    a : Nat <- IO.now()
    s : U32 = spread(8n, 0)
    IO.print("sum " ++ U32.show(s))
    b : Nat <- IO.now()
    IO.print("ms " ++ Nat.show(Nat.sub(b, a)))
    IO.print("first " ++ U32.show(chunk(1n, ([0 : U32*4096n], 0), 0, 0)) ++ " " ++ U32.show(chunk(1n, ([0 : U32*4096n], 0), 1, 0)) ++ " " ++ U32.show(chunk(1n, ([0 : U32*4096n], 0), 2, 0)))
