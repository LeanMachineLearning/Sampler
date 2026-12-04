/-
Copyright (c) 2026 Gaëtan Serré. All rights reserved.
Released under Apache 2.0 license as described in the file LICENSE.
Authors: Gaëtan Serré
-/
module

public import FFI.Float
public import Variates.Basic
public import Variates.Binomial
public import Variates.Ziggurat
public import Variates.ZigguratSampler

/-!
# Samplers for NumPy's distributions

This file provides samplers for specific distributions using the PCG-64 generator. Each one draws
exactly what its NumPy counterpart draws, so that a `VariatesT` program and a NumPy `Generator`
seeded alike produce the same values.

The draws taken straight from the generator, `randUInt64`, `randUInt32` and `random`, are in
`Variates.Basic`; the ziggurat shared by the normal and the exponential is in
`Variates.ZigguratSampler` and its tables in `Variates.Ziggurat`.

## Main definitions

* `uniformBoundedInt` / `uniformInt`: sample an integer in `[low, high)` or `[low, high]`, `low`
  being `0` for `uniformInt`, as NumPy's `Generator.integers`
* `uniformBoundedNat` / `uniformNat`: the same on `Nat`
* `uniform`: sample a `Float` in `[low, high)`, as NumPy's `Generator.uniform`
* `standardNormal` / `normal` / `normalOfVariance`: sample a normal deviate, as NumPy's
  `Generator.normal`; `normalOfVariance` takes the variance instead of the standard deviation
* `standardExponential` / `exponential`: sample an exponential deviate, as NumPy's
  `Generator.exponential`
* `binomial` / `bernoulli`: sample a binomial count, as NumPy's `Generator.binomial`

## Implementation notes

`uniform`, `normal` and the wedge test of the ziggurat compute `a * b + c` with `Float.fma`, as
NumPy does when the C compiler contracts the expression into a fused multiply-add, which clang does
on arm64. A NumPy built without that contraction rounds twice and may differ in the last bit.

The samplers that check their parameters throw an `IO.userError` with NumPy's message, so they
run in `VariatesT IO`; the others run in `VariatesT m` for any monad `m`.

## References

* D. Lemire, *Fast Random Integer Generation in an Interval*, ACM Transactions on Modeling and
  Computer Simulation 29 (1), 2019. <https://arxiv.org/abs/1805.10941>
* NumPy's samplers, in
  <https://github.com/numpy/numpy/blob/v2.5.5/numpy/random/src/distributions/distributions.c>
-/

@[expose] public section

namespace Variates

variable {m : Type → Type} [Monad m]

/-- Sample a `UInt32` uniformly in `[0, bound]` by Lemire's nearly divisionless rejection method,
as NumPy's `buffered_bounded_lemire_uint32`. -/
@[inline] def randLemireUInt32 (bound : UInt32) : VariatesT m UInt32 := do
  let rngExcl := bound + 1
  let prod := (← randUInt32).toUInt64 * rngExcl.toUInt64
  if prod.toUInt32 < rngExcl then
    let threshold := (0xFFFFFFFF - bound) % rngExcl
    let mut prod := prod
    while prod.toUInt32 < threshold do
      prod := (← randUInt32).toUInt64 * rngExcl.toUInt64
    return (prod >>> 32).toUInt32
  else
    return (prod >>> 32).toUInt32

/-- Sample a `UInt64` uniformly in `[0, bound]` by Lemire's method, as NumPy's
`bounded_lemire_uint64`. -/
@[inline] def randLemireUInt64 (bound : UInt64) : VariatesT m UInt64 := do
  let rngExcl := bound + 1
  let x ← randUInt64
  if x * rngExcl < rngExcl then
    let threshold := (0xFFFFFFFFFFFFFFFF - bound) % rngExcl
    let mut x := x
    while x * rngExcl < threshold do
      x ← randUInt64
    return PCG64.mulHi x rngExcl
  else
    return PCG64.mulHi x rngExcl

/-- Sample a `UInt64` uniformly in `[0, bound]`, as NumPy's `random_bounded_uint64` with Lemire's
rejection, where `bound` is called `rng`. -/
@[inline] def randBoundedUInt64 (bound : UInt64) : VariatesT m UInt64 := do
  if bound == 0 then return 0
  else if bound == 0xFFFFFFFF then return (← randUInt32).toUInt64
  else if bound < 0xFFFFFFFF then return (← randLemireUInt32 bound.toUInt32).toUInt64
  else if bound == 0xFFFFFFFFFFFFFFFF then randUInt64
  else randLemireUInt64 bound

/-- Sample an integer uniformly in `[low, high)`, or in `[low, high]` when `endpoint` is set, as
NumPy's `Generator.integers`. -/
@[inline] def uniformBoundedInt (low high : Int) (endpoint : Bool := false) : VariatesT IO Int := do
  let high := if endpoint then high else high - 1
  if low < Int64.minValue.toInt then throw <| IO.userError "low is out of bounds for int64"
  if high > Int64.maxValue.toInt then throw <| IO.userError "high is out of bounds for int64"
  if low > high then throw <| IO.userError (if endpoint then "low > high" else "low >= high")
  let x ← randBoundedUInt64 (high - low).toNat.toUInt64
  return low + x.toNat

/-- Sample an integer uniformly in `[0, high)`, or in `[0, high]` when `endpoint` is set, as
NumPy's `Generator.integers`. -/
@[inline] def uniformInt (high : Int) (endpoint : Bool := false) : VariatesT IO Int :=
  uniformBoundedInt 0 high endpoint

/-- Sample an integer uniformly in `[low, high)`, or in `[low, high]` when `endpoint` is set. -/
@[inline] def uniformBoundedNat (low high : Nat) (endpoint : Bool := false) : VariatesT IO Nat := do
  let res ← uniformBoundedInt low high endpoint
  return res.toNat

/-- Sample an integer uniformly in `[0, high)`, or in `[0, high]` when `endpoint` is set. -/
@[inline] def uniformNat (high : Nat) (endpoint : Bool := false) : VariatesT IO Nat :=
  uniformBoundedNat 0 high endpoint

/-- Whether `x` has its sign bit set without being NaN, NumPy's test for a negative parameter. -/
@[inline] def signBitSet (x : Float) : Bool :=
  x.toBits - 0x8000000000000000 ≤ 0x7FF0000000000000

/-- Sample a `Float` uniformly in `[low, high)`, as NumPy's `Generator.uniform`. Throws when
`high - low` is not finite or is negative. -/
@[inline] def uniform (low high : Float) : VariatesT IO Float := do
  let range := high - low
  if !range.isFinite then throw <| IO.userError "high - low range exceeds valid bounds"
  if signBitSet range then throw <| IO.userError "high - low < 0"
  return Float.fma (← random) range low

/-- Sample the tail of the standard normal beyond `Ziggurat.norR`, as the `idx == 0` branch of
NumPy's `random_standard_normal`: draw from an exponential tail until the pair of draws falls under
the normal density, which is Marsaglia's method for the tail. `negate` carries the sign NumPy reads
off the integer already drawn, which the loop does not redraw. -/
partial def normalTail (negate : Bool) : VariatesT m Float := do
  let xx := -Ziggurat.norInvR * Float.log1p (-(← random))
  let yy := -Float.log1p (-(← random))
  if yy + yy > xx * xx then
    return if negate then -(Ziggurat.norR + xx) else Ziggurat.norR + xx
  normalTail negate

/-- Sample from the standard normal, as NumPy's `random_standard_normal`. The 64-bit output gives
the strip in its low byte, then the sign, then a 52-bit abscissa; the tail takes its sign from a
further bit of that same abscissa, as NumPy does. -/
@[inline] def standardNormal : VariatesT m Float :=
  ziggurat Ziggurat.ki Ziggurat.wi Ziggurat.fi
    (fun r ↦
      let idx := (r &&& 0xFF).toNat
      let r := r >>> 8
      (idx, (r >>> 1) &&& 0x000FFFFFFFFFFFFF, (r &&& 1) == 1))
    (fun x ↦ Float.exp ((-0.5) * x * x))
    (fun rabs ↦ normalTail (((rabs >>> 8) &&& 1) == 1))

/-- Sample from the standard exponential, as NumPy's `random_standard_exponential`. The 64-bit
output is first shifted by three, then gives the strip in its low byte and a 53-bit abscissa; the
tail is the exponential's own, memoryless, so one draw beyond `Ziggurat.expR` suffices. -/
@[inline] def standardExponential : VariatesT m Float :=
  ziggurat Ziggurat.ke Ziggurat.we Ziggurat.fe
    (fun r ↦
      let r := r >>> 3
      ((r &&& 0xFF).toNat, r >>> 8, false))
    (fun x ↦ Float.exp (-x))
    (fun _ ↦ do return Ziggurat.expR - Float.log1p (-(← random)))

/-- Sample from the normal distribution of mean `loc` and standard deviation `scale`, as NumPy's
`Generator.normal`. Throws when `scale` is negative, `-0.0` included. -/
@[inline] def normal (loc : Float := 0) (scale : Float := 1) : VariatesT IO Float := do
  if signBitSet scale then throw <| IO.userError "scale < 0"
  return Float.fma scale (← standardNormal) loc

/-- Sample from the normal distribution of mean `loc` and variance `var`, i.e.
`normal loc (Float.sqrt var)`. Throws when `var` is negative, `-0.0` included. -/
@[inline] def normalOfVariance (loc : Float := 0) (var : Float := 1) : VariatesT IO Float := do
  if signBitSet var then throw <| IO.userError "var < 0"
  normal loc (Float.sqrt var)

/-- Sample from the exponential distribution of mean `scale`, as NumPy's
`Generator.exponential`. Throws when `scale` is negative, `-0.0` included. -/
@[inline] def exponential (scale : Float := 1) : VariatesT IO Float := do
  if signBitSet scale then throw <| IO.userError "scale < 0"
  return scale * (← standardExponential)

/-- Sample the number of successes in `n` independent trials of probability `0 ≤ p ≤ 1`, as NumPy's
`Generator.binomial`.-/
def binomial (n : Nat) (p : Float) : VariatesT IO Nat := do
  if p < 0.0 || 1.0 < p || p.isNaN then
    throw <| IO.userError s!"expected 0 ≤ p ≤ 1, got {p}"
  let nf := n.toUInt64.toFloat
  if nf == 0 || p == 0.0 then return 0
  -- NumPy draws with the smaller of `p` and `1 - p`, and mirrors the count when it took `1 - p`.
  let r := if p ≤ 0.5 then p else 1.0 - p
  let count (y : Float) : Nat := (if p ≤ 0.5 then y else nf - y).toUInt64.toNat
  if r * nf ≤ 30.0 then return count (← (Inversion.setup nf r).draw)
  else return count (← (BTPE.setup nf r).draw)

/-- Sample `1` with probability `0 ≤ p ≤ 1` and `0` otherwise,
as NumPy's `Generator.binomial(1, p)`. -/
@[inline] def bernoulli (p : Float) : VariatesT IO Nat := binomial 1 p

end Variates
