# Variates

A Lean 4 library for sampling from probability distributions. It reproduces the samplers of [NumPy](https://numpy.org/) on the same generator, from the
[PCG64](https://github.com/LeanMachineLearning/PCG64) package, so that its distributions are as correct as NumPy's: a program seeded with `n`
draws, bit for bit, what its NumPy version draws from [`numpy.random.default_rng(n)`](https://numpy.org/doc/stable/reference/random/generator.html#numpy.random.default_rng).

Variates follows NumPy 2.5.5 as built on macOS arm64, where the CI runs. There, clang fuses each
`a * b + c` of the samplers into a single `fma`, and Variates calls `Float.fma` at the same places.
A build of NumPy without this fusion rounds twice and may differ in the last bit. Other versions of
NumPy may draw differently.

<p align="center">
  <img src="assets/histogram.svg" alt="3D histogram of 1,000,000 disjoint pairs of standardNormal draws on an 11 × 11 grid of [−2.75, 2.75)²: the bars follow the bell of the standard normal density, chi-squared test p = 0.16" width="760">
</p>

Available distributions:
- `random`
- `uniformInt` / `uniformBoundedInt`
- `uniformNat` / `uniformBoundedNat`
- `uniform`
- `normal` / `standardNormal`
- `exponential` / `standardExponential`
- `binomial`
- `bernoulli`

## Installation

Add to your `lakefile.toml`:

```toml
[[require]]
name = "Variates"
git = "https://github.com/LeanMachineLearning/Variates"
rev = "main"
```

Variates uses the toolchain `leanprover/lean4:v4.37.0-rc1`.

## Example

A sampling program has type `VariatesT m α`. Run it with a seed with `VariatesT.runWith`, or with
the global generator, seeded from the system, with `IO.runVariates`.

```lean
import Variates

open Variates

def prog : VariatesT IO (List Float × Nat × Int) := do
  let xs := [← normal 0 1, ← normal 0 1, ← normal 0 1]
  let k ← binomial 10 0.3
  let i ← uniformInt 6
  return (xs, k, i)

def main : IO Unit := do
  -- ([0.304717, -1.039984, 0.750451], (4, 1))
  IO.println (← prog.runWith 42)
  -- a different draw at each run
  IO.println (← IO.runVariates (exponential 2))
```

The first line prints what its NumPy version draws:

```python
rng = numpy.random.default_rng(42)
[rng.normal(0, 1) for _ in range(3)], rng.binomial(10, 0.3), rng.integers(6)
```

## Checks

The scripts need NumPy 2.5.5.

```bash
python3 scripts/check_numpy.py   # same draws as NumPy on three programs
python3 scripts/bench_numpy.py   # running time against NumPy
```

`lake test` also runs goodness-of-fit tests that do not rely on NumPy: `uniform` must pass the
Anderson–Darling test at level 1% on 100000 draws.
