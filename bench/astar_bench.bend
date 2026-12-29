import Base
import ../src/astar.bend as A

def mix(x: U32) -> U32:
  +x = (x * 2654435761 : U32)
  +y = ((x .^. (x >> 15n : U32) : U32) * 2246822519 : U32)
  +z = ((y .^. (y >> 13n : U32) : U32) * 3266489917 : U32)
  (z .^. (z >> 16n : U32) : U32)

def row(+seed: U32, +y: U32) -> U32:
  +k = (seed * 64 + y : U32)
  A.pick(U32.is_eq(y, 0) || U32.is_eq(y, 31), 4294967295, ((mix(k) .&. mix((k + 77777 : U32)) : U32) .|. 2147483649 : U32))

def rows(n: Nat, a: Array<U32>, +seed: U32, +y: U32) -> Array<U32>:
  match n:
    case 0n:
      a
    case 1n+p:
      a[(3072 + y : U32)] <- row(seed, y)
      rows(p, a, seed, (y + 1 : U32))

def cell(+r: U32) -> U32:
  ((1 + (r >> 8n : U32) % 30 : U32) * 32 + 1 + r % 30 : U32)

def open_at.put(r: Array<U32> & U32, i: U32, c: U32) -> Array<U32>:
  match r:
    case Tuple{a, bits}:
      a[i] <- (bits .&. ((1 << U32.to_nat((c .&. 31 : U32)) : U32) .^. 4294967295 : U32) : U32)

def open_at(a: Array<U32>, +c: U32) -> Array<U32>:
  +i = (3072 + (c >> 5n : U32) : U32)
  open_at.put(a[i], i, c)

def answer.go(ok: Bool, a: Array<U32>, +from: U32, +goal: U32) -> Array<U32> & U32:
  match ok:
    case False{}:
      (a, 1)
    case True{}:
      A.trail(1024n, U32.is_eq(from, goal), a[goal], goal, from, 0)

def answer(r: Array<U32> & Bool, from: U32, goal: U32) -> Array<U32> & U32:
  match r:
    case Tuple{a, ok}:
      answer.go(ok, a, from, goal)

def one(a: Array<U32>, +seed: U32) -> Array<U32> & U32:
  +from = cell(mix((seed + 1000003 : U32)))
  +goal = cell(mix((seed + 2000003 : U32)))
  a = open_at(open_at(rows(32n, a, seed, 0), from), goal)
  answer(A.find(a, from, goal), from, goal)

# r is the array and the answer of the search before.
def chunk(n: Nat, r: Array<U32> & U32, +seed: U32, sum: U32) -> U32:
  match n r:
    case 0n Tuple{_, h}:
      (sum * 33 + h : U32)
    case 1n+p Tuple{a, h}:
      chunk(p, one(a, seed), (seed + 1 : U32), (sum * 33 + h : U32))

# 2^d workers, each with its own array, 512 searches apiece.
def spread(d: Nat, +n: U32) -> U32:
  match d:
    case 0n:
      chunk(512n, ([0 : U32*4096n], 0), (n * 512 : U32), 0)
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
