"""Write the root files `Variates.lean` and `VariatesTests.lean`, which import every file of their
library. `Variates` is made of modules, `VariatesTests` of plain files.

Usage: python3 scripts/mk_all.py [--check]

With `--check`, writes nothing and exits with status 1 if a root file is not up to date.
"""

import argparse
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MODULE_HEADER = "module  -- shake: keep-all --deprecated_module: ignore\n\n"
# Each library, with whether its files are modules.
LIBRARIES = {"Variates": True, "VariatesTests": False}


def root_file(lib, modules):
    """The content of the root file of `lib`."""
    mods = sorted(".".join(p.relative_to(ROOT).with_suffix("").parts)
                  for p in (ROOT / lib).rglob("*.lean"))
    if modules:
        return MODULE_HEADER + "".join(f"public import {m}\n" for m in mods)
    return "".join(f"import {m}\n" for m in mods)


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    ok = True
    for lib, modules in LIBRARIES.items():
        path = ROOT / f"{lib}.lean"
        content = root_file(lib, modules)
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
