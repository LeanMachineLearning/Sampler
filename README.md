# Sampler

Random sampling in Lean 4 that draws exactly what [Numpy](https://numpy.org/) draws. Sampler implements numpy's `PCG64`
generator, its `SeedSequence` seeding and the samplers of [`numpy.random.Generator`](https://numpy.org/doc/stable/reference/random/generator.html#numpy.random.Generator), so that a
program seeded with `n` produces the same values as [`numpy.random.default_rng(n)`](https://numpy.org/doc/stable/reference/random/generator.html#numpy.random.default_rng), bit for bit.
It depends only on core Lean and Batteries.

Bit-for-bit equality holds against numpy builds that compute `a * b + c` with a single rounding, as
C's `fma` does, which the macOS arm64 builds do. The CI runs on macOS, where all the checks against
numpy pass. The Linux builds, on x86-64 and on arm64, round twice, and `uniform` or `normal` with
`loc ≠ 0` and `scale ≠ 1` may then differ in the last bits.

Available samplers:
- `random`
- `randInt` / `randBoundedInt`
- `uniform`
- `normal` / `standardNormal`
- `exponential` / `standardExponential`
- `binomial`
- `bernoulli`

## Installation

Add to your `lakefile.toml`:

```toml
[[require]]
name = "Sampler"
git = "https://github.com/LeanMachineLearning/Sampler"
rev = "main"
```

Sampler uses the toolchain `leanprover/lean4:v4.37.0-rc1`.

## Example

A sampling program has type `RandPCG m α`. Run it with a seed with `RandPCG.runWith`, or with the
global generator, seeded from the system, with `IO.runRandPCG`.

```lean
import Sampler

open Sampler

def prog : RandPCG IO (List Float × Nat × Int) := do
  let xs := [← normal 0 1, ← normal 0 1, ← normal 0 1]
  let k ← binomial 10 0.3
  let i ← randInt 6
  return (xs, k, i)

def main : IO Unit := do
  -- ([0.304717, -1.039984, 0.750451], (4, 1))
  IO.println (← prog.runWith 42)
  -- a different draw at each run
  IO.println (← IO.runRandPCG (exponential 2))
```

The first line prints what this numpy program draws:

```python
rng = numpy.random.default_rng(42)
[rng.normal(0, 1) for _ in range(3)], rng.binomial(10, 0.3), rng.integers(6)
```

## Checks against numpy

```bash
python3 scripts/check_numpy.py   # same draws as numpy on three programs
python3 scripts/bench_numpy.py   # running time against numpy
```