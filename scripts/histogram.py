"""Draw `assets/histogram.svg`, the 3D histogram of the README.

Usage: python3 scripts/histogram.py

Builds the `histogram` executable of `Histogram.lean`, which bins disjoint pairs of draws of
`standardNormal` on a grid, and draws the counts as isometric bars, together with the p-value of
Pearson's χ² test of the standard normal law. Needs no package beyond the standard library.
"""

import math
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
EXE = ROOT / ".lake" / "build" / "bin" / "histogram"
OUT = ROOT / "assets" / "histogram.svg"

SEED, PAIRS, K = 42, 1_000_000, 11
STEP = 0.5                  # side of a cell, as `bin` in `Histogram.lean`
R = K * STEP / 2            # the grid covers `[-R, R) ^ 2`

# Colours of the LML website: a sequential ramp on its primary #d65d5d, light to dark, and its
# text and border colours.
RAMP = ["#f6d3d3", "#eca9a9", "#e08080", "#d65d5d", "#b84646", "#8f3434"]
STYLE = """<style>
  text { font-family: "Open Sans", -apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif;
         fill: #64748b; font-size: 12px; }
  .title { fill: #2a2a2a; font-size: 17px; font-weight: 600; letter-spacing: -0.01em; }
  .sub { font-size: 12.5px; }
  .rule { stroke: #ecd6d6; stroke-width: 1; fill: none; }
  .floor { fill: #fcf3f3; }
  .axis { font-size: 12.5px; fill: #2a2a2a; font-style: italic; }
  @media (prefers-color-scheme: dark) {
    text { fill: #94a3b8; }
    .title, .axis { fill: #f1eded; }
    .rule { stroke: #3d3333; }
    .floor { fill: #241f1f; }
  }
</style>"""

# Geometry: canvas size, projected edge of a cell, and height of the vertical axis.
W, H = 760, 600
CELL = 27.0
CX, SY = math.cos(math.pi / 6) * CELL, math.sin(math.pi / 6) * CELL
ZMAX = 180.0                # pixel height of the top of the vertical axis
OX, OY = W / 2, 272         # where the back corner `(0, 0, 0)` lands


def counts():
    """The counts printed by the Lean executable, row by row, then the pairs outside the grid."""
    build = subprocess.run(["lake", "build", "histogram"], cwd=ROOT, capture_output=True,
                           text=True)
    if build.returncode != 0:
        print(build.stdout + build.stderr)
        sys.exit("error: lake build histogram failed")
    res = subprocess.run([str(EXE), str(SEED), str(PAIRS), str(K)], capture_output=True,
                         text=True, check=True)
    c = [int(line) for line in res.stdout.split()]
    return c[:-1], c[-1]


def phi(x):
    """The distribution function of the standard normal law."""
    return math.erfc(-x / math.sqrt(2)) / 2


def chi2_sf(x, dof):
    """`P(X ≥ x)` for `X` of law χ² with `dof` degrees of freedom: one minus the regularized lower
    incomplete gamma function `P(dof / 2, x / 2)`, summed through its power series."""
    a, x = dof / 2, x / 2
    term = total = 1 / a
    n = 0
    while term > 1e-17 * total:
        n += 1
        term *= x / (a + n)
        total += term
    return 1 - math.exp(a * math.log(x) - x - math.lgamma(a) + math.log(total))


def project(x, y, z=0.0, ztop=1.0):
    """The isometric projection of the point `(x, y)` of the grid at height `z` over `ztop`."""
    return (OX + (x - y) * CX, OY + (x + y) * SY - z / ztop * ZMAX)


def polygon(points, fill="", cls=""):
    d = " ".join(f"{a:.1f},{b:.1f}" for a, b in points)
    attrs = f' fill="{fill}"' if fill else f' class="{cls}"'
    return f'<polygon points="{d}"{attrs}/>'


def line(a, b, extra=""):
    return (f'<line x1="{a[0]:.1f}" y1="{a[1]:.1f}" x2="{b[0]:.1f}" y2="{b[1]:.1f}" '
            f'class="rule"{extra}/>')


def text(p, s, anchor="start", cls="", dy=0):
    c = f' class="{cls}"' if cls else ""
    return f'<text x="{p[0]:.1f}" y="{p[1] + dy:.1f}" text-anchor="{anchor}"{c}>{s}</text>'


def num(x):
    """`x` with a true minus sign."""
    return f"{x:g}".replace("-", "−")


def rgb(h):
    return [int(h[i:i + 2], 16) for i in (1, 3, 5)]


def hexa(c, k=1.0):
    """The colour `c`, darkened by the factor `k`, as a hex string."""
    return "#" + "".join(f"{max(0, min(255, round(v * k))):02x}" for v in c)


def ramp(t):
    """The colour at `t ∈ [0, 1]` along `RAMP`."""
    t = min(max(t, 0), 1) * (len(RAMP) - 1)
    i = min(int(t), len(RAMP) - 2)
    a, b = rgb(RAMP[i]), rgb(RAMP[i + 1])
    return [x + (y - x) * (t - i) for x, y in zip(a, b)]


def svg(c, outside):
    n = sum(c) + outside
    # probability of each cell of `[-R, R)`, and expected counts of the grid and of its outside
    q = [phi(-R + (i + 1) * STEP) - phi(-R + i * STEP) for i in range(K)]
    e = [n * q[i] * q[j] for i in range(K) for j in range(K)]
    eout = n * (1 - sum(q) ** 2)
    chi2 = sum((x - m) ** 2 / m for x, m in zip(c + [outside], e + [eout]))
    p = chi2_sf(chi2, K * K)
    lo, hi = min(c), max(c)
    mag = 10 ** math.floor(math.log10(hi))
    top = math.ceil(hi / mag) * mag
    ztop = 1.1 * top

    def P(x, y, z=0.0):
        return project(x, y, z, ztop)

    out = [
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}" '
        'role="img" aria-labelledby="t d">',
        '<title id="t">Histogram of consecutive draws of Variates.standardNormal</title>',
        f'<desc id="d">{n:,} pairs (z_2i, z_2i+1) from seed {SEED}, binned on an {K} by {K} '
        f'grid of [-{R:g}, {R:g}) squared, with {outside:,} pairs outside. The bins hold between '
        f'{lo:,} and {hi:,} pairs and follow the standard normal density; chi-squared {chi2:.1f} '
        f'on {K * K} degrees of freedom, p-value {p:.2f}.</desc>',
        STYLE,
        '<defs><linearGradient id="g" x1="0" x2="1">'
        + "".join(f'<stop offset="{i / (len(RAMP) - 1):.3f}" stop-color="{h}"/>'
                  for i, h in enumerate(RAMP))
        + "</linearGradient></defs>",
        # title
        text((32, 44), "Variates.standardNormal", cls="title"),
        text((32, 66), f"{n:,} disjoint pairs (z₀, z₁), (z₂, z₃), … from seed {SEED}, "
                       f"on an {K} × {K} grid of [{num(-R)}, {num(R)})²", cls="sub"),
        text((32, 86), f"{outside:,} pairs outside the grid · χ² test against N(0, 1)²: "
                       f"p = {p:.2f}", cls="sub"),
        # floor and its grid
        polygon([P(0, 0), P(K, 0), P(K, K), P(0, K)], cls="floor"),
    ]
    for t in range(K + 1):
        out += [line(P(t, 0), P(t, K)), line(P(0, t), P(K, t))]

    # vertical scale on the left corner, with faint guides on the back walls
    for z in (0, top / 2, top):
        if z:
            a, b, d = P(0, 0, z), P(K, 0, z), P(0, K, z)
            out.append(f'<polyline points="{d[0]:.1f},{d[1]:.1f} {a[0]:.1f},{a[1]:.1f} '
                        f'{b[0]:.1f},{b[1]:.1f}" class="rule" stroke-dasharray="2 4"/>')
        lab = P(0, K, z)
        out.append(text((lab[0] - 10, lab[1]), f"{z:,.0f}", "end", dy=4))
    out.append(line(P(0, K), P(0, K, ztop)))
    lab = P(0, K, ztop)
    out.append(text((lab[0] - 10, lab[1]), "pairs per bin", "end", dy=-14))

    # bars, from the back to the front so that the front ones hide the others
    gap = 0.14
    for i, j in sorted(((i, j) for i in range(K) for j in range(K)),
                       key=lambda q: (q[0] + q[1], q[0])):
        h = c[i * K + j]
        col = ramp((h - lo) / (hi - lo))
        x0, x1, y0, y1 = i + gap, i + 1 - gap, j + gap, j + 1 - gap
        a, b = -R + i * STEP, -R + j * STEP
        out += [
            f'<g><title>z₂ᵢ ∈ [{num(a)}, {num(a + STEP)}), '
            f'z₂ᵢ₊₁ ∈ [{num(b)}, {num(b + STEP)}): {h:,} pairs, '
            f'{e[i * K + j]:,.0f} expected</title>',
            polygon([P(x1, y0), P(x1, y1), P(x1, y1, h), P(x1, y0, h)], hexa(col, 0.87)),
            polygon([P(x0, y1), P(x1, y1), P(x1, y1, h), P(x0, y1, h)], hexa(col, 0.74)),
            polygon([P(x0, y0, h), P(x1, y0, h), P(x1, y1, h), P(x0, y1, h)], hexa(col)),
            "</g>",
        ]

    # ticks and names of the two horizontal axes
    for x in (-2, 0, 2):
        t = (x + R) / STEP
        out += [text(P(t, K + 0.9), num(x), "middle", dy=8),
                 text(P(K + 0.9, t), num(x), "middle", dy=8)]
    out += [text(P(K / 2, K + 2.2), "z₂ᵢ", "middle", "axis", dy=10),
             text(P(K + 2.2, K / 2), "z₂ᵢ₊₁", "middle", "axis", dy=10)]

    # legend, top right: the colour scale of the tops
    lw, lx, ly = 140, W - 32 - 140, 58
    out += [
        text((lx + lw, ly - 14), "pairs in the bin", "end"),
        f'<rect x="{lx}" y="{ly}" width="{lw}" height="8" rx="4" fill="url(#g)"/>',
        text((lx, ly + 26), f"{lo:,}"),
        text((lx + lw, ly + 26), f"{hi:,}", "end"),
        "</svg>",
    ]
    return "\n".join(out), chi2, p


def main():
    doc, chi2, p = svg(*counts())
    OUT.parent.mkdir(exist_ok=True)
    OUT.write_text(doc + "\n")
    print(f"wrote {OUT.relative_to(ROOT)}: chi-squared {chi2:.2f}, p = {p:.4f}")


if __name__ == "__main__":
    main()
