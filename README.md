# Sampler

Random sampling in Lean 4 that draws exactly what [Numpy](https://numpy.org/) draws. Sampler implements numpy's `PCG64`
generator, its `SeedSequence` seeding and the samplers of [`numpy.random.Generator`](https://numpy.org/doc/stable/reference/random/generator.html#numpy.random.Generator), so that a
program seeded with `n` produces the same values as [`numpy.random.default_rng(n)`](https://numpy.org/doc/stable/reference/random/generator.html#numpy.random.default_rng), bit for bit.
It depends only on core Lean and Batteries.

Sampler follows numpy 2.5.5. Other versions of numpy may draw differently: 2.4 and 2.5 changed
`binomial`, for instance. It also needs a numpy build that fuses `a * b + c` as C's `fma` does,
such as the macOS arm64 builds, on which the CI runs. The numpy build on x86-64 architecture or using the `gcc` may not use `fma` and thus draw differently.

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

The scripts need numpy 2.5.5.

```bash
python3 scripts/check_numpy.py   # same draws as numpy on three programs
python3 scripts/bench_numpy.py   # running time against numpy
```

## Statistical tests

`lake test` also runs goodness-of-fit tests that do not rely on numpy: `uniform` must pass the
Anderson–Darling test at level 1% on 100000 draws.
