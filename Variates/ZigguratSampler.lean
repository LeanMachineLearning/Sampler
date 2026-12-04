/-
Copyright (c) 2026 Gaëtan Serré. All rights reserved.
Released under Apache 2.0 license as described in the file LICENSE.
Authors: Gaëtan Serré
-/
module

public import Variates.Basic

/-!
# The ziggurat sampler

This file implements the ziggurat method of Marsaglia and Tsang in the form that NumPy's
`random_standard_normal` and `random_standard_exponential` share. The density is covered by 256
strips of equal area; a draw picks a strip and a point in it, and is accepted at once when the
point falls in the strip's rectangular part, which is where about 99% of the draws end.

The tables the two samplers read live in `Variates.Ziggurat`, and the samplers themselves in
`Variates.Distributions`; this file holds only the shape they share, which is generic in the tables
`k`, `w` and `f` and in the three functions that say how a 64-bit output is cut up, what the
density is, and how the base strip's tail is sampled.

## Main definitions

* `ziggurat`: the sampler, whose fast path is inlined into its caller
* `zigguratSlow`: the branches the remaining ~1% of the draws take

## Implementation notes

`zigguratSlow` is kept apart from `ziggurat` so that the fast path can be inlined into its caller: a
recursive function cannot be, and behind a call boundary every draw would have to box the generator
state and its result, which costs several times the draw itself.

## References

* G. Marsaglia and W. W. Tsang, *The Ziggurat Method for Generating Random Variables*, Journal of
  Statistical Software 5 (8), 2000. <https://doi.org/10.18637/jss.v005.i08>
* NumPy's samplers, in
  <https://github.com/numpy/numpy/blob/v2.5.5/numpy/random/src/distributions/distributions.c>
-/

@[expose] public section

namespace Variates

variable {m : Type → Type} [Monad m]

/-- The strip, the integer and the signed abscissa that the 64-bit output `r` gives, `split` saying
how its bits are laid out and `w` scaling the integer to an abscissa. -/
@[inline] def zigguratCandidate (w : Array Float) (split : UInt64 → Nat × UInt64 × Bool)
    (r : UInt64) : Nat × UInt64 × Float :=
  let (idx, ri, negate) := split r
  let x := ri.toFloat * w[idx]!
  (idx, ri, if negate then -x else x)

/-- Whether the point drawn on a strip that sticks out of the curve lies under it: its height is
the fraction `u` of the way from `f[idx]` to `f[idx - 1]`, and `fx` is the density at its
abscissa. -/
@[inline] def zigguratWedge (f : Array Float) (idx : Nat) (u fx : Float) : Bool :=
  Float.fma (f[idx - 1]! - f[idx]!) u f[idx]! < fx

/-- The rare branches of `ziggurat`, reached by about 1% of the draws: the strip either is the base
one, whose unbounded part `tail` samples from the integer drawn, or sticks out of the curve, and
then the point is tested against `density` and the whole draw is started over on rejection.

`idx`, `ri` and `x` are the strip, the integer and the abscissa `ziggurat` has already drawn and
found not to land in the rectangular part of its strip. Each redraw retries the fast path here
rather than returning to `ziggurat`, so the two together run exactly the loop of NumPy's samplers.
-/
@[specialize] partial def zigguratSlow (k : Array UInt64) (w f : Array Float)
    (split : UInt64 → Nat × UInt64 × Bool) (density : Float → Float)
    (tail : UInt64 → VariatesT m Float) (idx : Nat) (ri : UInt64) (x : Float) :
    VariatesT m Float := do
  if idx == 0 then tail ri
  else if zigguratWedge f idx (← random) (density x) then return x
  else
    let (idx, ri, x) := zigguratCandidate w split (← randUInt64)
    if ri < k[idx]! then return x
    else zigguratSlow k w f split density tail idx ri x

/-- Sample by the ziggurat method with the tables `k`, `w` and `f`: `split` cuts a 64-bit output
into the strip, the integer and the sign, `density` is the density, up to a constant, and `tail`
samples the base strip's tail. Only the fast path is here; `zigguratSlow` takes over the ~1% of
draws that miss it. -/
@[inline] def ziggurat (k : Array UInt64) (w f : Array Float)
    (split : UInt64 → Nat × UInt64 × Bool) (density : Float → Float)
    (tail : UInt64 → VariatesT m Float) : VariatesT m Float := do
  let (idx, ri, x) := zigguratCandidate w split (← randUInt64)
  if ri < k[idx]! then return x
  else zigguratSlow k w f split density tail idx ri x

end Variates
