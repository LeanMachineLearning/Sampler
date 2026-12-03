"""Compare the running time of the reference program in Lean and with numpy.

Usage: python3 scripts/bench_numpy.py [--steps N] [--repeat R] [--seed S] [--max-ratio X]

The reference program sums `k * x + e * u` over `N` steps, with `k`, `x`, `e` and `u` drawn from
`binomial(20, 0.3)`, the standard normal, `exponential(2)` and `uniform(0, 1)`. It runs in Lean,
with numpy in a Python loop, which draws the same values as Lean, and with numpy vectorized. Each
time is the best of `R` runs and leaves out the start of the process. With `--max-ratio X`, exits
with status 1 when Lean takes more than `X` times as long as vectorized numpy.
"""

import argparse
import platform
import subprocess
import sys
import time

import numpy as np

import numpy_programs
from check_numpy import EXE, build


def best_of(repeat, run):
    """The smallest time in nanoseconds over `repeat` calls of `run`, and the last result."""
    times = []
    for _ in range(repeat):
        result, ns = run()
        times.append(ns)
    return min(times), result


def run_lean(seed, steps):
    res = subprocess.run([str(EXE), "reference", str(seed), str(steps)], capture_output=True,
                         text=True, check=True)
    result, ns = res.stdout.split()
    return result, int(ns)


def run_numpy(program, seed, steps):
    rng = np.random.default_rng(seed)
    start = time.perf_counter_ns()
    result = program(rng, steps)
    return numpy_programs.bits(result), time.perf_counter_ns() - start


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--steps", type=int, default=1_000_000)
    parser.add_argument("--repeat", type=int, default=3)
    parser.add_argument("--seed", type=int, default=0)
    parser.add_argument("--max-ratio", type=float)
    args = parser.parse_args()
    build()
    lean_ns, lean_result = best_of(args.repeat, lambda: run_lean(args.seed, args.steps))
    loop_ns, loop_result = best_of(
        args.repeat, lambda: run_numpy(numpy_programs.reference, args.seed, args.steps))
    vec_ns, _ = best_of(
        args.repeat, lambda: run_numpy(numpy_programs.reference_vectorized, args.seed, args.steps))
    print(f"reference program, {args.steps} steps, seed {args.seed}, best of {args.repeat} "
          f"(numpy {np.__version__}, {platform.machine()})")
    for name, ns in [("Lean", lean_ns), ("numpy, Python loop", loop_ns),
                     ("numpy, vectorized", vec_ns)]:
        print(f"  {name:<20} {ns / 1e6:>9.1f} ms {ns / args.steps:>9.1f} ns/step "
              f"{ns / vec_ns:>7.2f} × vectorized numpy")
    same = "the same result" if lean_result == loop_result else "a DIFFERENT result"
    print(f"The Python loop computes {same} as Lean.")
    if args.max_ratio is not None and lean_ns > args.max_ratio * vec_ns:
        sys.exit(f"error: Lean takes {lean_ns / vec_ns:.2f} times as long as vectorized numpy, "
                 f"more than {args.max_ratio}")


if __name__ == "__main__":
    main()
