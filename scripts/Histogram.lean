/-
Copyright (c) 2026 Gaëtan Serré. All rights reserved.
Released under Apache 2.0 license as described in the file LICENSE.
Authors: Gaëtan Serré
-/
module

import Variates

/-!
# Counts for the histogram of the README

`lake exe histogram <seed> <n> <k>` draws `n` disjoint pairs `(z₀, z₁), (z₂, z₃), …` from
`standardNormal`, bins them on the `k × k` grid of cells of side `1 / 2` that covers
`[-k / 4, k / 4) ^ 2`, and prints the `k * k` counts, one per line, row by row, then the number of
pairs outside the grid. `scripts/histogram.py` draws `assets/histogram.svg` from them.
-/

open Variates

/-- The cell that holds `x` among the `k` cells of side `1 / 2` that cut `[-k / 4, k / 4)`, if
any. -/
def bin (k : Nat) (x : Float) : Option Nat :=
  let t := 2 * x + k.toFloat / 2
  if 0 ≤ t ∧ t < k.toFloat then some t.toUInt64.toNat else none

/-- The counts of `n` disjoint pairs of draws of `standardNormal` on the `k × k` grid, row by row,
followed by the number of pairs outside the grid. -/
def counts (n k : Nat) : VariatesT Id (Array Nat) := do
  let mut c := Array.replicate (k * k + 1) 0
  for _ in [:n] do
    let x ← standardNormal
    let y ← standardNormal
    let i := match bin k x, bin k y with
      | some i, some j => k * i + j
      | _, _ => k * k
    c := c.modify i (· + 1)
  return c

/-- Print the counts for the seed, the number of pairs and the grid size given as arguments. -/
public def main (args : List String) : IO UInt32 := do
  match args with
  | [seed, n, k] =>
    for c in ((counts n.toNat! k.toNat!).runWith seed.toNat!).run do
      IO.println c
    return 0
  | _ =>
    IO.eprintln "usage: histogram <seed> <n> <k>"
    return 1
