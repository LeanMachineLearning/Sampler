/-
Copyright (c) 2026 Gaëtan Serré. All rights reserved.
Released under Apache 2.0 license as described in the file LICENSE.
Authors: Gaëtan Serré
-/
import Variates

/-!
# Statistical tests

Goodness-of-fit tests of the samplers, which do not rely on NumPy. Each test draws `100000` values
from a fixed seed and checks that the Anderson–Darling statistic stays below `3.857`, its critical
value at level `1%` for a fully specified distribution.

## References

* T. W. Anderson and D. A. Darling, *A test of goodness of fit*, Journal of the American
  Statistical Association 49 (1954), 765-769.
* M. A. Stephens, *EDF statistics for goodness of fit and some comparisons*, Journal of the
  American Statistical Association 69 (1974), 730-737.
-/

open Variates

/-- The Anderson–Darling statistic of the sample `xs` against the distribution of cumulative
distribution function `cdf`. -/
def andersonDarling (cdf : Float → Float) (xs : Array Float) : Float := Id.run do
  let u := (xs.map cdf).qsort
  let n := u.size
  let mut s := 0
  for i in [0:n] do
    s := s + (2 * i.toFloat + 1) * (Float.log u[i]! + Float.log (1 - u[n - 1 - i]!))
  return -n.toFloat - s / n.toFloat

/-- Whether `uniform low high` passes the Anderson–Darling test on `100000` draws. -/
def uniformPasses (low high : Float) : VariatesT IO Bool := do
  let xs ← (Array.range 100000).mapM fun _ ↦ uniform low high
  return andersonDarling (fun x ↦ (x - low) / (high - low)) xs < 3.857

/-- info: [true, true, true] -/
#guard_msgs in
#eval VariatesT.runWith 0 do
  return [← uniformPasses 0 1, ← uniformPasses (-3) 7, ← uniformPasses 1e6 (1e6 + 1)]
