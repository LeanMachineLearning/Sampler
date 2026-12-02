"""Check that the programs of `NumpyPrograms.lean` draw exactly what numpy draws.

Usage: python3 scripts/check_numpy.py [--rounds N] [--seeds S ...]

Builds the `numpy-programs` executable, runs each program in Lean and with numpy for each seed, and
compares the outputs line by line. Exits with status 1 if any output differs.
"""

import argparse
import platform
import subprocess
import sys
from pathlib import Path

import numpy as np

import numpy_programs

ROOT = Path(__file__).resolve().parent.parent
EXE = ROOT / ".lake" / "build" / "bin" / "numpy-programs"


def build():
    """Build the `numpy-programs` executable, and exit if the build fails."""
    res = subprocess.run(["lake", "build", "numpy-programs"], cwd=ROOT, capture_output=True,
                         text=True)
    if res.returncode != 0:
        print(res.stdout + res.stderr)
        sys.exit("error: lake build numpy-programs failed")


def run_lean(program, seed, n):
    """The lines that the Lean program prints."""
    res = subprocess.run([str(EXE), program, str(seed), str(n)], capture_output=True, text=True,
                         check=True)
    return res.stdout.split()


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--rounds", type=int, default=10000)
    parser.add_argument("--seeds", type=int, nargs="+", default=[0, 1, 2026])
    args = parser.parse_args()
    print(f"numpy {np.__version__}, {platform.machine()}")
    build()
    ok = True
    for program, numpy_program in numpy_programs.PROGRAMS.items():
        for seed in args.seeds:
            lean = run_lean(program, seed, args.rounds)
            expected = numpy_program(np.random.default_rng(seed), args.rounds)
            bad = next((i for i, (a, b) in enumerate(zip(lean, expected)) if a != b), None)
            if bad is None and len(lean) != len(expected):
                bad = min(len(lean), len(expected))
            if bad is None:
                print(f"{program}, seed {seed}: {len(lean)} identical draws")
            else:
                ok = False
                got = lean[bad] if bad < len(lean) else "nothing"
                exp = expected[bad] if bad < len(expected) else "nothing"
                print(f"{program}, seed {seed}: draw {bad} differs, Lean {got}, numpy {exp}")
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
