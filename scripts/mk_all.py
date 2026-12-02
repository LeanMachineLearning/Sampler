"""Write the root files `Sampler.lean` and `SamplerTests.lean`, which import every module of their
library.

Usage: python3 scripts/mk_all.py [--check]

With `--check`, writes nothing and exits with status 1 if a root file is not up to date.
"""

import argparse
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LIBRARIES = ["Sampler", "SamplerTests"]
HEADER = "module  -- shake: keep-all --deprecated_module: ignore\n"


def root_file(lib):
    """The content of the root file of `lib`."""
    mods = sorted(".".join(p.relative_to(ROOT).with_suffix("").parts)
                  for p in (ROOT / lib).rglob("*.lean"))
    return HEADER + "\n" + "".join(f"public import {m}\n" for m in mods)


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    ok = True
    for lib in LIBRARIES:
        path = ROOT / f"{lib}.lean"
        content = root_file(lib)
        if path.read_text() == content:
            continue
        if args.check:
            ok = False
            print(f"{path.name} is not up to date, run python3 scripts/mk_all.py")
        else:
            path.write_text(content)
            print(f"wrote {path.name}")
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
