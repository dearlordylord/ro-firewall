import Base

# One Array<U32> of 4096 slots per worker:
#   0..1023     node of cell y*32+x: f<<16 | dir<<13 | state<<11 (g kept apart)
#   1024..2047  g of the cell
#   2048..3071  binary heap of f<<10 | cell
#   3072..3103  map window, one row of 32 wall bits per word
type St is Type:
  St{a: Array<U32>, n: U32}

def pick(c: Bool, a: U32, b: U32) -> U32:
  match c:
    case True{}:
      a
    case False{}:
      b

def gap(+a: U32, +b: U32) -> U32:
  pick((a > b : U32), (a - b : U32), (b - a : U32))

def par(i: U32) -> U32:
  ((i - 1 : U32) >> 1n : U32)

# Raise v from slot i towards slot `floor` while its parent is strictly worse.
# r carries the array and the last value read. 0: judge the parent in r, 1: settle, 2: climb.
def rise(fuel: Nat, mode: U32, r: Array<U32> & U32, +i: U32, +v: U32, +floor: U32) -> Array<U32>:
  match fuel mode r:
    case 0n _ Tuple{a, _}:
      a
    case 1n+p 0 Tuple{a, +pv}:
      stop = (i <= floor : U32) || ((pv >> 10n : U32) <= (v >> 10n : U32) : U32)
      rise(p, pick(stop, 1, 2), (a, pv), i, v, floor)
    case 1n+_ 1 Tuple{a, _}:
      a[(2048 + i : U32)] <- v
    case 1n+p _ Tuple{a, pv}:
      +q = par(i)
      a[(2048 + i : U32)] <- pv
      rise(p, 0, a[(2048 + (par(q) .&. 1023 : U32) : U32)], q, v, floor)

def up(a: Array<U32>, +i: U32, v: U32, floor: U32) -> Array<U32>:
  rise(128n, 0, a[(2048 + (par(i) .&. 1023 : U32) : U32)], i, v, floor)

# Sink the hole at i to a leaf along the better child, then raise v back to `floor`.
# 0: r has the left child, 1: r has the right child and lv the left, 2: at a leaf.
def sink(fuel: Nat, mode: U32, r: Array<U32> & U32, +i: U32, +v: U32, +n: U32, +floor: U32, +lv: U32) -> Array<U32>:
  match fuel mode r:
    case 0n _ Tuple{a, _}:
      a
    case 1n+p 0 Tuple{a, l}:
      sink(p, 1, a[(2050 + i * 2 : U32)], i, v, n, floor, l)
    case 1n+_ 2 Tuple{a, _}:
      up(a, i, v, floor)
    case 1n+p _ Tuple{a, +rv}:
      +l = (i * 2 + 1 : U32)
      +left = (l + 1 >= n : U32) || ((lv >> 10n : U32) < (rv >> 10n : U32) : U32)
      +c = pick(left, l, (l + 1 : U32))
      a[(2048 + i : U32)] <- pick(left, lv, rv)
      sink(p, pick((c * 2 + 1 >= n : U32), 2, 0), a[(2049 + c * 2 : U32)], c, v, n, floor, 0)

def down(a: Array<U32>, +i: U32, v: U32, +n: U32) -> Array<U32>:
  sink(128n, pick((i * 2 + 1 >= n : U32), 2, 0), a[(2049 + i * 2 : U32)], i, v, n, i, 0)

def push(s: St, v: U32) -> St:
  match s:
    case St{a, +n}:
      St{up(a, n, v, 0), (n + 1 : U32)}

# 0: judge the entry in r, 1: it is the one.
def seek(fuel: Nat, mode: U32, r: Array<U32> & U32, +i: U32, +cell: U32) -> Array<U32> & U32:
  match fuel mode r:
    case 0n _ Tuple{a, _}:
      (a, i)
    case 1n+_ 1 Tuple{a, _}:
      (a, i)
    case 1n+p 0 Tuple{a, +h}:
      seek(p, pick(U32.is_eq((h .&. 1023 : U32), cell), 1, 2), (a, h), i, cell)
    case 1n+p _ Tuple{a, _}:
      seek(p, 0, a[(2049 + i : U32)], (i + 1 : U32), cell)

def bump.sink(r: Array<U32> & U32, i: U32, n: U32) -> St:
  match r:
    case Tuple{a, w}:
      +n = n
      St{down(a, i, w, n), n}

def bump.up(r: Array<U32> & U32, v: U32, n: U32) -> St:
  match r:
    case Tuple{a, +i}:
      a = up(a, i, v, 0)
      bump.sink(a[(2048 + i : U32)], i, n)

# The node is already open: lower its key in place, as the server does.
def bump(s: St, cell: U32, v: U32) -> St:
  match s:
    case St{a, n}:
      bump.up(seek(2048n, 0, a[2048], 0, cell), v, n)

# 0: leave the node alone, 1: push it, 2: re-key it.
def settle(kind: U32, s: St, +cell: U32, +g: U32, +f: U32, dir: U32) -> St:
  match kind s:
    case 0 s:
      s
    case 1 St{a, n}:
      a[cell] <- ((dir << 13n : U32) .|. 2048 : U32)
      a[(1024 + cell : U32)] <- g
      push(St{a, n}, ((f << 10n : U32) .|. cell : U32))
    case _ St{a, n}:
      a[cell] <- ((dir << 13n : U32) .|. 2048 : U32)
      a[(1024 + cell : U32)] <- g
      bump(St{a, n}, cell, ((f << 10n : U32) .|. cell : U32))

def kind_of(+state: U32, better: Bool) -> U32:
  pick(U32.is_eq(state, 0), 1, pick(better, pick(U32.is_eq(state, 1), 2, 1), 0))

def relax.key(r: Array<U32> & U32, +state: U32, n: U32, +cell: U32, +g: U32, dir: U32, +goal: U32) -> St:
  match r:
    case Tuple{a, old}:
      h = (gap((cell .&. 31 : U32), (goal .&. 31 : U32)) + gap((cell >> 5n : U32), (goal >> 5n : U32)) : U32)
      settle(kind_of(state, (g < old : U32)), St{a, n}, cell, g, (g + h * 10 : U32), dir)

def relax.node(r: Array<U32> & U32, n: U32, +cell: U32, g: U32, dir: U32, goal: U32) -> St:
  match r:
    case Tuple{a, node}:
      relax.key(a[(1024 + cell : U32)], ((node >> 11n : U32) .&. 3 : U32), n, cell, g, dir, goal)

def relax(open: Bool, s: St, +cell: U32, g: U32, dir: U32, goal: U32) -> St:
  match open s:
    case False{} s:
      s
    case True{} St{a, n}:
      relax.node(a[cell], n, cell, g, dir, goal)

def free(row: U32, x: U32) -> Bool:
  U32.is_eq(((row >> U32.to_nat(x) : U32) .&. 1 : U32), 0)

# up, mid, low: the wall rows y+1, y, y-1. Order and corner rule as on the server.
def expand(s: St, +c: U32, +g: U32, +hi: U32, +mid: U32, +lo: U32, +goal: U32) -> St:
  +x = (c .&. 31 : U32)
  +n = free(hi, x)
  +s_ = free(lo, x)
  +e = free(mid, (x + 1 : U32))
  +w = free(mid, (x - 1 : U32))
  s = relax(s_ && e && free(lo, (x + 1 : U32)), s, (c - 31 : U32), (g + 14 : U32), 5, goal)
  s = relax(e, s, (c + 1 : U32), (g + 10 : U32), 6, goal)
  s = relax(n && e && free(hi, (x + 1 : U32)), s, (c + 33 : U32), (g + 14 : U32), 7, goal)
  s = relax(n, s, (c + 32 : U32), (g + 10 : U32), 0, goal)
  s = relax(n && w && free(hi, (x - 1 : U32)), s, (c + 31 : U32), (g + 14 : U32), 1, goal)
  s = relax(w, s, (c - 1 : U32), (g + 10 : U32), 2, goal)
  s = relax(s_ && w && free(lo, (x - 1 : U32)), s, (c - 33 : U32), (g + 14 : U32), 3, goal)
  relax(s_, s, (c - 32 : U32), (g + 10 : U32), 4, goal)

def pop.fix(empty: Bool, a: Array<U32>, last: U32, +n: U32) -> Array<U32>:
  match empty:
    case True{}:
      a
    case False{}:
      down(a, 0, last, n)

# What the next round will see. 0: pop and expand, 1: the goal is on top, 2: nothing is open.
def look.top(r: Array<U32> & U32, +n: U32, goal: U32) -> U32 & St:
  match r:
    case Tuple{a, top}:
      (pick(U32.is_eq(n, 0), 2, pick(U32.is_eq((top .&. 1023 : U32), goal), 1, 0)), St{a, n})

def look(s: St, goal: U32) -> U32 & St:
  match s:
    case St{a, n}:
      look.top(a[2048], n, goal)

def visit.lo(r: Array<U32> & U32, m: U32, c: U32, g: U32, hi: U32, mid: U32, goal: U32) -> St:
  match r:
    case Tuple{a, lo}:
      expand(St{a, m}, c, g, hi, mid, lo, goal)

def visit.mid(r: Array<U32> & U32, m: U32, +c: U32, g: U32, hi: U32, goal: U32) -> St:
  match r:
    case Tuple{a, mid}:
      visit.lo(a[(3071 + (c >> 5n : U32) : U32)], m, c, g, hi, mid, goal)

def visit.hi(r: Array<U32> & U32, m: U32, +c: U32, g: U32, goal: U32) -> St:
  match r:
    case Tuple{a, hi}:
      visit.mid(a[(3072 + (c >> 5n : U32) : U32)], m, c, g, hi, goal)

def visit.g(r: Array<U32> & U32, m: U32, +c: U32, goal: U32) -> St:
  match r:
    case Tuple{a, g}:
      visit.hi(a[(3073 + (c >> 5n : U32) : U32)], m, c, g, goal)

def visit.close(r: Array<U32> & U32, m: U32, +c: U32, goal: U32) -> St:
  match r:
    case Tuple{a, node}:
      a[c] <- ((node .&. 4294961151 : U32) .|. 4096 : U32)
      visit.g(a[(1024 + c : U32)], m, c, goal)

def visit.last(r: Array<U32> & U32, +m: U32, +c: U32, goal: U32) -> St:
  match r:
    case Tuple{a, last}:
      a = pop.fix(U32.is_eq(m, 0), a, last, m)
      visit.close(a[c], m, c, goal)

def visit.top(r: Array<U32> & U32, n: U32, goal: U32) -> St:
  match r:
    case Tuple{a, top}:
      +m = (n - 1 : U32)
      visit.last(a[(2048 + m : U32)], m, (top .&. 1023 : U32), goal)

def visit(s: St, goal: U32) -> St:
  match s:
    case St{a, n}:
      visit.top(a[2048], n, goal)

def search(fuel: Nat, next: U32 & St, +goal: U32) -> Array<U32> & Bool:
  match fuel next:
    case 0n Tuple{_, St{a, _}}:
      (a, False{})
    case 1n+_ Tuple{1, St{a, _}}:
      (a, True{})
    case 1n+_ Tuple{2, St{a, _}}:
      (a, False{})
    case 1n+p Tuple{_, s}:
      search(p, look(visit(s, goal), goal), goal)

# Cell index change of a step in each direction, 0 = north, counter-clockwise.
def delta(d: U32) -> U32:
  match d:
    case 0:
      32
    case 1:
      31
    case 2:
      4294967295
    case 3:
      4294967263
    case 4:
      4294967264
    case 5:
      4294967265
    case 6:
      1
    case _:
      33

def clear(n: Nat, a: Array<U32>, +i: U32) -> Array<U32>:
  match n:
    case 0n:
      a
    case 1n+p:
      a[i] <- 0
      clear(p, a, (i + 1 : U32))

# Needs the window rows in place. Leaves the parent directions in the node slots.
def find(a: Array<U32>, +from: U32, +goal: U32) -> Array<U32> & Bool:
  a = clear(1024n, a, 0)
  search(4096n, look(relax(True{}, St{a, 0}, from, 0, 0, goal), goal), goal)

# Fold the path backwards into a hash, for comparing implementations.
def trail(fuel: Nat, done: Bool, r: Array<U32> & U32, +c: U32, +from: U32, +h: U32) -> Array<U32> & U32:
  match fuel done r:
    case 0n _ Tuple{a, _}:
      (a, 7)
    case 1n+_ True{} Tuple{a, _}:
      (a, h)
    case 1n+p False{} Tuple{a, node}:
      +d = ((node >> 13n : U32) .&. 7 : U32)
      +q = (c - delta(d) : U32)
      trail(p, U32.is_eq(q, from), a[q], q, from, (h * 31 + d + 1 : U32))
