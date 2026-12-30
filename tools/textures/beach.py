"""Sand and sea for Breaker's Beach: python tools/textures/beach.py"""
import numpy as np
from common import cavity, cells, fbm, mix, normal, rgb, rng, solid, step, write, write_set


def sand():
    """4 m of dry sand: wind ripples that come and go, footprints of nobody, shell grit."""
    n = 1024
    sh = (n, n)
    y, x = np.mgrid[0:n, 0:n] / n
    bend = (fbm(sh, 301, 1.9, 1, 14) - 0.5) * 1.1 + (fbm(sh, 302, 1.6, 4, 40) - 0.5) * 0.12
    wave = np.sin(2 * np.pi * (y * 19 + x * 3 + bend * 3.0))
    ripple = (0.5 + 0.5 * wave) ** 1.5
    where = step(0.40, 0.66, fbm(sh, 303, 2.0, 1, 9))
    lump = fbm(sh, 304, 1.8, 2, 40)
    grit = fbm(sh, 305, 0.4, 90)
    pock, _ = cells(sh, 900, 306, 0.004, 1)
    dent = (1 - step(0.004, 0.017, pock[..., 0])) * step(0.5, 0.75, fbm(sh, 307, 1.5, 2, 20))
    height = ripple * where * 0.011 + (lump - 0.5) * 0.035 + (grit - 0.5) * 0.0022 - dent * 0.008
    ao = cavity(height, (3, 9), 60)
    col = mix(solid(sh, rgb(196, 172, 134)), solid(sh, rgb(222, 202, 164)), 0.55 * lump + 0.45 * ripple * where + 0.1)
    col = col * (1 + (grit - 0.5) * 0.26)[..., None] * (0.72 + 0.28 * ao)[..., None]
    spot, i = cells(sh, 2600, 308, 0.0, 1)
    size = rng(309).uniform(0.0006, 0.0021, 2600)[i[..., 0]]
    shell = 1 - step(0.6, 1.0, spot[..., 0] / size)
    tone = rng(310).random(2600)[i[..., 0]]
    chip = mix(solid(sh, rgb(238, 228, 208)), solid(sh, rgb(112, 92, 74)), step(0.5, 0.52, tone))
    col = mix(col, chip, shell * 0.75)
    write_set("beach_sand", col, height + shell * 0.002, 0.93 + (grit - 0.5) * 0.08, 4.0, ao=ao)


def water():
    """Normal map of small chop, 1 tile about 12 m."""
    sh = (512, 512)
    h = (fbm(sh, 321, 1.5, 3, 40, (1.6, 1.0)) - 0.5) * 0.30 + (fbm(sh, 322, 1.0, 12, 90, (1.4, 1.0)) - 0.5) * 0.05
    write("water_n", normal(h, 12.0), 90, True)


if __name__ == "__main__":
    sand()
    water()
