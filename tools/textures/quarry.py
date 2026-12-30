"""Sandstone, broken rock, sand, haul road, tyre rubber and conveyor belt for the quarry."""
import sys

import numpy as np
from common import cavity, cells, fbm, mix, rgb, rng, solid, step, write_set


def beds(n, count, seed, wobble):
    """Layers of uneven thickness: height fraction within the layer, its id, and its edge."""
    r = rng(seed)
    cut = np.sort(r.random(count))
    y = (np.arange(n)[:, None] + 0.5) / n + (fbm((n, n), seed + 1, 2.4, 1, 24, (1.0, 0.4)) - 0.5) * wobble
    y = np.mod(y, 1.0)
    i = np.searchsorted(cut, y) % count
    lo = np.where(i == 0, cut[-1] - 1, cut[i - 1])
    lo = np.where((i == 0) & (y > cut[-1]), cut[-1], lo)
    hi = np.where((i == 0) & (y > cut[-1]), cut[0] + 1, cut[i])
    f = (y - lo) / np.maximum(hi - lo, 1e-6)
    edge = np.minimum(y - lo, hi - y)
    return f, i, edge


def strata():
    """A blasted quarry face, 7 m square."""
    n, metres = 2048, 7.0
    sh = (n, n)
    r = rng(301)
    f, i, edge = beds(n, 17, 302, 0.05)
    fine_f, fine_i, fine_edge = beds(n, 90, 303, 0.035)
    out = r.uniform(0, 1, 17)[i]
    # Upright joints: blocks a metre or so wide, each set at its own depth.
    d, c = cells(sh, 90, 304, 0.03)
    block = r.uniform(0, 1, 90)[c[..., 0]]
    joint = 1 - step(0.0, 0.004, d[..., 1] - d[..., 0])
    d2, c2 = cells(sh, 900, 305, 0.012)
    chip = r.uniform(0, 1, 900)[c2[..., 0]]
    chip_edge = 1 - step(0.0, 0.0022, d2[..., 1] - d2[..., 0])
    lump = fbm(sh, 306, 2.0, 2, 60)
    grit = fbm(sh, 307, 0.8, 60)
    flute = fbm(sh, 308, 1.8, 3, 90, (4.0, 1.0))
    height = out * 0.10 + block * 0.09 + chip * 0.035 + lump * 0.12 + (flute - 0.5) * 0.10
    height += (r.uniform(0, 1, 90)[fine_i] - 0.5) * 0.028 + (grit - 0.5) * 0.02
    height -= np.exp(-edge / 0.0022) * 0.06 + joint * 0.05 + np.exp(-fine_edge / 0.0008) * 0.008 + chip_edge * 0.012
    ao = cavity(height, (3, 10, 28), 16)
    tone = r.uniform(0, 1, 17)[i]
    col = mix(solid(sh, rgb(186, 141, 98)), solid(sh, rgb(222, 184, 138)), tone * 0.7 + block * 0.3)
    col = mix(col, solid(sh, rgb(168, 112, 74)), step(0.72, 0.9, r.uniform(0, 1, 17)[i]) * 0.55)
    col = mix(col, solid(sh, rgb(236, 208, 168)), step(0.6, 0.8, fbm(sh, 309, 2.0, 3, 40)) * 0.35)
    # Rain streaks and iron stains run down from the ledges.
    stain = step(0.55, 0.8, fbm(sh, 310, 1.7, 3, 80, (7.0, 1.0)))
    col = mix(col, solid(sh, rgb(134, 92, 62)), stain * 0.32)
    col = col * (0.93 + 0.14 * r.uniform(0, 1, 90)[fine_i] + (grit - 0.5) * 0.28 + (chip - 0.5) * 0.1)[..., None]
    col = col * (0.45 + 0.55 * ao)[..., None]
    write_set("strata", col, height, 0.93 - (grit - 0.5) * 0.08, metres, ao=ao, strength=0.8)


def boulder():
    """Fresh broken sandstone, 3 m square: fine bedding, scars, sharp little edges."""
    n, metres = 1024, 3.0
    sh = (n, n)
    r = rng(321)
    f, i, edge = beds(n, 46, 322, 0.09)
    d, c = cells(sh, 70, 323, 0.03)
    scar = r.uniform(0, 1, 70)[c[..., 0]]
    lip = 1 - step(0.0, 0.006, d[..., 1] - d[..., 0])
    lump = fbm(sh, 324, 1.9, 2, 80)
    grit = fbm(sh, 325, 0.7, 60)
    height = r.uniform(0, 1, 46)[i] * 0.012 + scar * 0.022 + lump * 0.03 + (grit - 0.5) * 0.008
    height -= np.exp(-edge / 0.002) * 0.006 + lip * 0.006
    ao = cavity(height, (2, 7, 18), 60)
    col = mix(solid(sh, rgb(200, 156, 112)), solid(sh, rgb(232, 198, 154)), r.uniform(0, 1, 46)[i] * 0.55 + scar * 0.45)
    col = mix(col, solid(sh, rgb(176, 122, 82)), step(0.62, 0.8, fbm(sh, 326, 1.9, 2, 40)) * 0.35)
    col = col * (1 + (grit - 0.5) * 0.3)[..., None] * (0.55 + 0.45 * ao)[..., None]
    write_set("boulder", col, height, 0.9 - (grit - 0.5) * 0.1, metres, ao=ao, strength=0.9)


def sand():
    """Quarry floor, 5 m square: dust, grit and pebbles half buried."""
    n, metres = 2048, 5.0
    sh = (n, n)
    r = rng(341)
    lump = fbm(sh, 342, 2.2, 2, 60)
    grit = fbm(sh, 343, 0.5, 90)
    ripple = fbm(sh, 344, 1.6, 8, 160)
    d, c = cells(sh, 5200, 345, 0.002)
    size = r.uniform(0.0, 1.0, 5200)[c[..., 0]] ** 5 * 0.0085
    keep = fbm(sh, 346, 2.0, 2, 30)
    size = size * step(0.38, 0.62, keep)
    dome = np.sqrt(np.clip(1 - (d[..., 0] / np.maximum(size, 1e-5)) ** 2, 0, 1)) * (size > 0.0012)
    height = lump * 0.028 + (ripple - 0.5) * 0.014 + (grit - 0.5) * 0.006 + dome * size * metres * 0.55
    ao = cavity(height, (2, 6, 20), 90)
    col = mix(solid(sh, rgb(200, 169, 130)), solid(sh, rgb(214, 185, 146)), step(0.3, 0.7, lump))
    col = mix(col, solid(sh, rgb(182, 149, 113)), step(0.55, 0.8, fbm(sh, 347, 1.8, 3, 60)) * 0.3)
    stone = mix(solid(sh, rgb(186, 146, 108)), solid(sh, rgb(228, 202, 166)), r.random(5200)[c[..., 0]])
    col = mix(col, stone, step(0.05, 0.25, dome) * 0.85)
    col = col * (1 + (grit - 0.5) * 0.3 + (ripple - 0.5) * 0.12)[..., None] * (0.6 + 0.4 * ao)[..., None]
    write_set("sand", col, height, 0.95 - dome * 0.08, metres, ao=ao)


def haul():
    """Rolled road, 4 m square: crushed stone pressed into clay. The shader adds the ruts."""
    n, metres = 1024, 4.0
    sh = (n, n)
    r = rng(361)
    d, c = cells(sh, 7000, 362, 0.001)
    tone = r.random(7000)[c[..., 0]]
    flat = step(0.0008, 0.003, d[..., 1] - d[..., 0]) * (tone > 0.45)
    lump = fbm(sh, 363, 2.0, 2, 60)
    grit = fbm(sh, 364, 0.5, 60)
    height = flat * tone * 0.006 + lump * 0.025 + (grit - 0.5) * 0.005
    ao = cavity(height, (2, 6), 120)
    col = mix(solid(sh, rgb(132, 114, 95)), solid(sh, rgb(152, 133, 111)), step(0.3, 0.7, lump))
    col = mix(col, mix(solid(sh, rgb(128, 108, 88)), solid(sh, rgb(200, 180, 152)), tone), flat * 0.55)
    col = col * (1 + (grit - 0.5) * 0.3)[..., None] * (0.62 + 0.38 * ao)[..., None]
    write_set("haul", col, height, 0.94 - flat * 0.08, metres, ao=ao)


def rubber():
    """Worn black rubber, 1 m square. The mask lets a tint through everywhere."""
    n, metres = 512, 1.0
    sh = (n, n)
    grit = fbm(sh, 381, 0.8, 30)
    lump = fbm(sh, 382, 1.8, 2, 40)
    height = lump * 0.004 + (grit - 0.5) * 0.002
    dust = step(0.45, 0.8, fbm(sh, 383, 1.6, 2, 60))
    col = mix(solid(sh, rgb(46, 44, 43)), solid(sh, rgb(150, 124, 96)), dust * 0.5)
    col = col * (1 + (grit - 0.5) * 0.4)[..., None]
    write_set("rubber", col, height, 0.82 + dust * 0.14, metres)


if __name__ == "__main__":
    for name in sys.argv[1:] or ["strata", "boulder", "sand", "haul", "rubber"]:
        globals()[name]()
