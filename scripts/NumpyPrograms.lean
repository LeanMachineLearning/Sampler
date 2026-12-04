/-
Copyright (c) 2026 Gaëtan Serré. All rights reserved.
Released under Apache 2.0 license as described in the file LICENSE.
Authors: Gaëtan Serré
-/
module

import Variates

/-!
# Programs compared with NumPy

`lake exe numpy-programs <program> <seed> <n>` runs a program with a generator seeded with `seed`.
`scripts/numpy_programs.py` holds the same programs written with NumPy.

* `integers`, `floats` and `binomials` print each draw on its own line, the floats as their bits.
  `scripts/check_numpy.py` compares them with NumPy's.
* `reference` prints the bits of its result and its running time in nanoseconds.
  `scripts/bench_numpy.py` compares that time with NumPy's.
-/

open Variates

/-- `n` rounds of `uniformInt 1000`, `uniformBoundedInt (-5) 5 true` and `uniformInt (2 ^ 40)`. -/
def integers (n : Nat) : VariatesT IO Unit := do
  for _ in [:n] do
    IO.println (← uniformInt 1000)
    IO.println (← uniformBoundedInt (-5) 5 true)
    IO.println (← uniformInt (2 ^ 40))

/-- `n` rounds of `random`, `uniform (-3) 7`, `normal 1 2` and `exponential 0.5`. -/
def floats (n : Nat) : VariatesT IO Unit := do
  for _ in [:n] do
    IO.println (← random).toBits
    IO.println (← uniform (-3) 7).toBits
    IO.println (← normal 1 2).toBits
    IO.println (← exponential 0.5).toBits

/-- `n` rounds of `binomial k p` on five pairs `(k, p)`. -/
def binomials (n : Nat) : VariatesT IO Unit := do
  for _ in [:n] do
    for (k, p) in [(10, 0.3), (10, 0.7), (1000, 0.3), (1000, 0.7), (1, 0.5)] do
      IO.println (← binomial k p)

/-- The sum over `n` steps of `k * x + e * u`, with `k`, `x`, `e` and `u` drawn from
`binomial 20 0.3`, `standardNormal`, `exponential 2` and `uniform 0 1`. -/
def reference (n : Nat) : VariatesT IO Float := do
  let mut acc := 0.0
  for _ in [:n] do
    let k := (← binomial 20 0.3).toFloat
    let x ← standardNormal
    let e ← exponential 2
    let u ← uniform 0 1
    acc := acc + k * x + e * u
  return acc

/-- Run the program named by the first argument, with the seed and the number of rounds that
follow. -/
public def main (args : List String) : IO UInt32 := do
  match args with
  | [program, seed, n] =>
    let (seed, n) := (seed.toNat!, n.toNat!)
    match program with
    | "integers" => (integers n).runWith seed
    | "floats" => (floats n).runWith seed
    | "binomials" => (binomials n).runWith seed
    | "reference" =>
      let t0 ← IO.monoNanosNow
      let r ← (reference n).runWith seed
      let t1 ← IO.monoNanosNow
      IO.println s!"{r.toBits} {t1 - t0}"
    | _ =>
      IO.eprintln s!"unknown program {program}"
      return 1
    return 0
  | _ =>
    IO.eprintln "usage: numpy-programs (integers | floats | binomials | reference) <seed> <n>"
    return 1
