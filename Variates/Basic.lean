/-
Copyright (c) 2026 Gaëtan Serré. All rights reserved.
Released under Apache 2.0 license as described in the file LICENSE.
Authors: Gaëtan Serré
-/
module

public import PCG64

/-!
# The `VariatesT` monad transformer

This file provides `VariatesT`, the monad transformer of computations that draw random values, and
the three draws taken straight from its generator, the `PCG64` generator of the `PCG64` package.

## Main definitions

* `VariatesT`, `IO.runVariates`, `VariatesT.runWith`: the monad transformer of computations drawing
  from a `PCG64` generator, and how to run them
* `IO.setVariatesSeed`: reseed the global generator that `IO.runVariates` draws from
* `randUInt64` / `randUInt32` / `random`: the three outputs a `VariatesT` computation draws straight
  from the generator
-/

@[expose] public section

universe u v

namespace Variates

instance : Inhabited PCG64 where
  default := PCG64.seed 0

/-- A monad transformer to generate random objects using a `PCG64` generator. `VariatesT m α` should
be thought of as a random value in `m α`. The state is `ULift PCG64` rather than `PCG64`, so that
`m` may live in any universe. -/
abbrev VariatesT : (Type u → Type v) → Type u → Type (max u v) := StateT (ULift.{u} PCG64)

/-- Execute `VariatesT m α` using a generator seeded with `seed` as RNG. `m` lives in `Type`, as for
`IO.runVariates`. -/
def VariatesT.runWith {m : Type → Type} {α : Type} [Functor m] (seed : Nat) (cmd : VariatesT m α) :
    m α :=
  cmd.run' (ULift.up (PCG64.seed seed))

variable {m : Type → Type} [Monad m]

/-- Sample a `UInt64` from the generator. -/
@[inline] def randUInt64 : VariatesT m UInt64 := do
  let (x, g) := (← get).down.nextUInt64
  set (ULift.up g)
  return x

/-- Sample a `UInt32` from the generator, as NumPy's `next_uint32` does for `PCG64`: the two
halves of each 64-bit output are handed out in turn, see `PCG64.nextUInt32`. -/
@[inline] def randUInt32 : VariatesT m UInt32 := do
  let (x, g) := (← get).down.nextUInt32
  set (ULift.up g)
  return x

/-- Sample a `Float` in `[0, 1)` from the generator, as NumPy's `next_double`. -/
@[inline] def random : VariatesT m Float := do
  let (x, g) := (← get).down.uniform
  set (ULift.up g)
  return x

end Variates

namespace IO

open Variates

/-- A global reference to a generator, seeded from the system's random source. -/
initialize variatesRef : Ref PCG64 ←
  let seed := UInt64.toNat (ByteArray.toUInt64LE! (← IO.getRandomBytes 8))
  IO.mkRef (PCG64.seed seed)

variable {m : Type → Type} {α : Type}

/-- Execute `VariatesT m α` using the global `variatesRef` as RNG, and store the advanced generator
back. The reference is shared by all threads, so concurrent runs may draw the same values.

`m` lives in `Type`: the reference is read and written by `ST RealWorld` actions, and core Lean
cannot lift those to a monad of a higher universe. -/
def runVariates [Monad m] [MonadLiftT (ST RealWorld) m] (cmd : VariatesT m α) : m α := do
  let (res, g) ← cmd.run (ULift.up (← variatesRef.get))
  variatesRef.set g.down
  return res

/-- Reseed the global `variatesRef` with `n`, as `IO.setRandSeed` reseeds `IO.stdGenRef`. -/
def setVariatesSeed (n : Nat) : BaseIO Unit := variatesRef.set (PCG64.seed n)

end IO
