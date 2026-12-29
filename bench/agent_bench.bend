import Base
import ../src/duel.bend as D
import ../src/agent.bend as G

# Fights the mage left unhurt, and all the fire hits.
type Tally is Data:
  Tally{safe: U32, hits: U32}

def tally(t: G.Table) -> Tally:
  match t:
    case G.Table{+s, _, _}:
      Tally{U32.shr(D.end_of(s)), D.hits_of(s)}

def add(a: Tally, b: Tally) -> Tally:
  match a b:
    case Tally{sa, ha} Tally{sb, hb}:
      Tally{(sa + sb : U32), (ha + hb : U32)}

def many(d: Nat, +i: U32, +who: U32, +net: G.Net, +guess: G.Net) -> Tally:
  match d:
    case 0n:
      tally(G.fight(i, who, net, guess))
    case 1n+p:
      +p = p
      a b = many(p, (i * 2 : U32), who, net, guess) many(p, (i * 2 + 1 : U32), who, net, guess)
      add(a, b)

def report(name: String, t: Tally) -> IO(Unit):
  match t:
    case Tally{safe, hits}:
      IO.print(name ++ ": unhurt " ++ U32.show(safe) ++ "/128, hits " ++ U32.show(hits))

def line(name: String, +net: G.Net) -> IO(Unit):
  do IO<Unit>:
    IO.print(name)
    report("  rule at 8       ", many(7n, 0, 8, net, net))
    report("  rule at 10      ", many(7n, 0, 10, net, net))
    report("  rule at 12      ", many(7n, 0, 12, net, net))
    report("  search, no ping ", many(7n, 0, 0, net, G.Net{0, 1, 0, 0}))
    report("  search          ", many(7n, 0, 0, net, net))

def main() -> IO(Unit):
  do IO<Unit>:
    line("one way 20-30 ms", G.Net{20, 10, 0, 0})
    line("one way 60-140 ms", G.Net{60, 80, 0, 0})
    line("one way 100-250 ms, 5% spikes of 400", G.Net{100, 150, 5, 400})
