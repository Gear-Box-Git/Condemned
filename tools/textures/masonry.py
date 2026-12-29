"""Bricks, cobbles, kerb stones, stone trim, plaster and rubble."""
import numpy as np
from scipy.ndimage import gaussian_filter
from common import (bond, cavity, cells, fbm, mix, rgb, rng, solid, step, write, write_set)


def brick():
    n = 2048
    sh = (n, n)
    metres = 4.0
    across, rows = 16, 48
    d, i, lu, lv = bond(sh, across, rows, 11, 0, 0.05, 0.035)
    r = rng(12)
    count = across * rows
    grit = fbm(sh, 13, 0.6, 40)
    lump = fbm(sh, 14, 1.6, 12, 200)
    chip = fbm(sh, 15, 1.4, 20, 260)
    # A brick's own size, set-back, tilt and wear.
    edge = 0.055 + r.uniform(0, 0.035, count)[i] + step(0.60, 0.9, chip) * 0.22
    face = step(edge, edge + 0.075, d)
    set_back = r.normal(0, 0.0012, count)[i]
    tilt = (lv - 0.5) * r.normal(0, 0.0014, count)[i] + (lu - 0.5) * r.normal(0, 0.0016, count)[i]
    spalled = (r.random(count) < 0.05)[i] * step(0.42, 0.62, lump)
    mortar_h = -0.0085 + (fbm(sh, 16, 0.8, 30) - 0.5) * 0.006 + (lump - 0.5) * 0.006
    brick_h = set_back + tilt + (grit - 0.5) * 0.0022 + (lump - 0.5) * 0.0035 - spalled * 0.007
    height = mix(mortar_h, brick_h, face)
    ao = cavity(height, (3, 10), 120)
    rough = mix(0.95, 0.80 + (grit - 0.5) * 0.25 + spalled * 0.1, face)
    write_set("brick", None, height, rough, metres, ao=ao)

    tone = r.random(count)[i]
    light = r.normal(0, 1, count)[i]
    burnt = (r.random(count) < 0.09)[i] * 1.0
    pale = (r.random(count) < 0.07)[i] * 1.0
    streak = fbm(sh, 17, 1.4, 6, 300, (3.0, 1.0))
    bloom = step(0.6, 0.85, fbm(sh, 18, 1.8, 3, 60))
    looks = {
        "brick_red": dict(a=rgb(146, 78, 62), b=rgb(172, 101, 78), dark=rgb(96, 54, 50),
                          pale=rgb(196, 134, 104), mortar=rgb(186, 172, 154), raw=rgb(190, 108, 78)),
        "brick_cream": dict(a=rgb(189, 163, 122), b=rgb(209, 186, 146), dark=rgb(140, 113, 84),
                            pale=rgb(222, 206, 174), mortar=rgb(158, 146, 128), raw=rgb(214, 180, 132)),
        "brick_dark": dict(a=rgb(104, 62, 54), b=rgb(128, 78, 64), dark=rgb(68, 50, 50),
                           pale=rgb(150, 104, 84), mortar=rgb(128, 118, 108), raw=rgb(150, 88, 68)),
    }
    for name, c in looks.items():
        col = mix(solid(sh, c["a"]), solid(sh, c["b"]), tone)
        col = mix(col, solid(sh, c["dark"]), burnt * 0.8)
        col = mix(col, solid(sh, c["pale"]), pale * 0.7)
        col = mix(col, solid(sh, c["raw"]), spalled * 0.8)
        col = col * (1 + light * 0.055 + (grit - 0.5) * 0.42 + (lump - 0.5) * 0.3)[..., None]
        # Worn arrises are paler; soot sits in the lower half of each face.
        rim = step(edge, edge + 0.05, d) * (1 - step(edge + 0.06, edge + 0.17, d))
        col = mix(col, solid(sh, c["pale"]), rim * 0.22)
        col = col * (1 - 0.18 * step(0.55, 0.8, streak))[..., None]
        mortar = solid(sh, c["mortar"]) * (0.86 + (grit - 0.5) * 0.7 + (lump - 0.5) * 0.5)[..., None]
        col = mix(mortar, col, face)
        col = mix(col, solid(sh, rgb(205, 196, 184)), bloom * 0.14)
        col = col * (0.62 + 0.38 * ao)[..., None]
        write(name + "_a", col, 88)


def paving():
    n = 2048
    sh = (n, n)
    metres = 4.0
    # u runs across the pavement, v along: setts lie across the walk in running bond.
    across, rows = 18, 34
    d, i, lu, lv = bond(sh, across, rows, 21, 0, 0.06, 0.05)
    r = rng(22)
    count = across * rows
    grit = fbm(sh, 23, 0.7, 40)
    lump = fbm(sh, 24, 1.5, 10, 160)
    chip = fbm(sh, 25, 1.4, 16, 200)
    edge = 0.05 + r.uniform(0, 0.05, count)[i] + step(0.6, 0.9, chip) * 0.16
    face = step(edge, edge + 0.05, d)
    dome = step(edge, edge + 0.36, d)
    sunk = r.normal(0, 0.0022, count)[i] - (r.random(count) < 0.03)[i] * 0.007
    tilt = (lv - 0.5) * r.normal(0, 0.003, count)[i] + (lu - 0.5) * r.normal(0, 0.003, count)[i]
    top = sunk + tilt + dome * 0.006 + (grit - 0.5) * 0.002 + (lump - 0.5) * 0.005
    sand = -0.008 + (grit - 0.5) * 0.005 + (lump - 0.5) * 0.007
    height = mix(sand, top, face)
    ao = cavity(height, (3, 10, 24), 90)
    a, b, c, e = rgb(158, 151, 139), rgb(176, 167, 150), rgb(134, 131, 127), rgb(170, 148, 128)
    tone = r.random(count)[i]
    col = mix(solid(sh, a), solid(sh, b), tone)
    col = mix(col, solid(sh, c), (r.random(count) < 0.22)[i] * 0.8)
    col = mix(col, solid(sh, e), (r.random(count) < 0.08)[i] * 0.7)
    col = col * (1 + r.normal(0, 0.07, count)[i] + (grit - 0.5) * 0.4 + (lump - 0.5) * 0.35)[..., None]
    rim = step(edge, edge + 0.04, d) * (1 - step(edge + 0.05, edge + 0.16, d))
    col = mix(col, solid(sh, rgb(200, 194, 180)), rim * 0.2)
    grass = step(0.6, 0.72, fbm(sh, 26, 1.7, 3, 60))
    joint = mix(solid(sh, rgb(112, 100, 82)), solid(sh, rgb(84, 90, 56)), grass * 0.8)
    joint = joint * (0.85 + (grit - 0.5) * 0.9)[..., None]
    col = mix(joint, col, face)
    # Old gum and drips.
    gd, gi = cells(sh, 160, 27, 0.002)
    size = rng(28).uniform(0.001, 0.0045, 160)[gi[..., 0]]
    gum = 1 - step(size * 0.8, size * 1.1, gd[..., 0])
    col = mix(col, solid(sh, rgb(84, 80, 76)), gum * face * 0.45)
    col = col * (0.6 + 0.4 * ao)[..., None]
    rough = mix(0.97, 0.74 + (grit - 0.5) * 0.3 - rim * 0.06, face)
    write_set("paving", col, height, rough, metres, ao=ao)


def kerb():
    n = 1024
    sh = (n, n)
    metres = 2.0
    y, x = np.mgrid[0:n, 0:n] / n
    grit = fbm(sh, 31, 0.7, 30)
    lump = fbm(sh, 32, 1.6, 4, 90)
    wob = (fbm(sh, 33, 1.4, 4, 60) - 0.5) * 0.01
    # Two 1 m stones along v.
    f = np.mod((y + wob) * 2, 1)
    d = np.minimum(f, 1 - f) * 1.0
    chip = step(0.55, 0.85, fbm(sh, 34, 1.4, 8, 120))
    stone = step(0.006 + chip * 0.022, 0.016 + chip * 0.04, d)
    which = np.floor(np.mod((y + wob) * 2, 2)).astype(int)
    tone = np.array([0.94, 1.05])[which]
    height = stone * 0.012 + (grit - 0.5) * 0.0025 + (lump - 0.5) * 0.008
    speck = step(0.62, 0.7, fbm(sh, 35, 0.0, 120))
    col = mix(solid(sh, rgb(156, 151, 142)), solid(sh, rgb(178, 172, 160)), lump)
    col = col * (tone * (1 + (grit - 0.5) * 0.45 - speck * 0.1))[..., None]
    col = mix(solid(sh, rgb(70, 64, 56)), col, stone)
    black = step(0.56, 0.75, fbm(sh, 36, 1.8, 2, 40))
    col = mix(col, solid(sh, rgb(92, 88, 82)), black * 0.4)
    write_set("kerb", col, height, 0.82 + (grit - 0.5) * 0.2, metres)


def stone_trim():
    n = 1024
    sh = (n, n)
    metres = 2.0
    grit = fbm(sh, 41, 0.7, 30)
    lump = fbm(sh, 42, 1.7, 3, 100)
    pits = step(0.68, 0.8, fbm(sh, 43, 0.6, 50, 200))
    streak = fbm(sh, 44, 1.3, 4, 200, (5.0, 1.0))
    height = (grit - 0.5) * 0.002 + (lump - 0.5) * 0.008 - pits * 0.0035
    col = mix(solid(sh, rgb(186, 172, 150)), solid(sh, rgb(208, 196, 174)), lump)
    col = col * (1 + (grit - 0.5) * 0.3 - pits * 0.2)[..., None]
    col = mix(col, solid(sh, rgb(118, 110, 100)), step(0.52, 0.8, streak) * 0.5)
    write_set("stone_trim", col, height, 0.86 + (grit - 0.5) * 0.15, metres)


def concrete():
    n = 1024
    sh = (n, n)
    metres = 3.0
    grit = fbm(sh, 51, 0.8, 30)
    lump = fbm(sh, 52, 1.9, 2, 80)
    d, _ = cells(sh, 900, 53)
    holes = 1 - step(0.0015, 0.004, d[..., 0] + (fbm(sh, 54, 1, 10) - 0.35) * 0.01)
    y, _x = np.mgrid[0:n, 0:n] / n
    seam = 1 - step(0.0, 0.004, np.abs(np.mod(y * 5 + 0.5, 1) - 0.5) / 5)
    height = (grit - 0.5) * 0.002 + (lump - 0.5) * 0.006 - holes * 0.004 + seam * 0.0025
    col = mix(solid(sh, rgb(146, 143, 137)), solid(sh, rgb(172, 168, 160)), lump)
    streak = step(0.55, 0.85, fbm(sh, 55, 1.4, 3, 150, (5.0, 1.0)))
    col = col * (1 + (grit - 0.5) * 0.28 - holes * 0.35 - streak * 0.22)[..., None]
    write_set("concrete", col, height, 0.88 + (grit - 0.5) * 0.15, metres)


def plaster():
    """The coat of old paint or render that flakes off brick; the shader decides where."""
    n = 1024
    sh = (n, n)
    metres = 3.0
    grit = fbm(sh, 61, 0.8, 30)
    lump = fbm(sh, 62, 1.8, 3, 90)
    d, _ = cells(sh, 260, 63, 0.012)
    craze = 1 - step(0.0, 0.0022, d[..., 1] - d[..., 0])
    craze = craze * step(0.45, 0.6, fbm(sh, 64, 1.8, 2, 30))
    streak = fbm(sh, 65, 1.3, 4, 200, (5.0, 1.0))
    height = (grit - 0.5) * 0.0015 + (lump - 0.5) * 0.004 - craze * 0.003
    v = 0.86 + (grit - 0.5) * 0.2 + (lump - 0.5) * 0.22 - craze * 0.3 - step(0.55, 0.85, streak) * 0.16
    col = np.repeat(v[..., None], 3, 2) * np.array([1.0, 0.985, 0.955])
    write_set("plaster", col, height, 0.8 + (lump - 0.5) * 0.25, metres)


def rubble():
    """Broken bricks seen from above, stamped one on another into a height map."""
    n = 2048
    sh = (n, n)
    metres = 3.0
    r = rng(71)
    px = n / metres
    height = (fbm(sh, 72, 1.8, 3) - 0.5) * 0.05 + (fbm(sh, 73, 0.8, 40) - 0.5) * 0.006
    ident = np.zeros(sh, dtype=int)
    count = 1500
    rough_edge = fbm(sh, 74, 1.6, 24, 200) - 0.5
    for k in range(1, count):
        scale = r.choice([1.0, 0.6, 0.35], p=[0.3, 0.35, 0.35])
        l, b = 0.125 * scale * r.uniform(0.8, 1.1), 0.058 * r.uniform(0.75, 1.1) * (0.6 + 0.4 * scale)
        cy, cx = r.random(2) * n
        a = r.uniform(0, np.pi)
        reach = int((l + b) * px) + 2
        ys = np.arange(int(cy) - reach, int(cy) + reach)
        xs = np.arange(int(cx) - reach, int(cx) + reach)
        yy, xx = np.meshgrid(ys, xs, indexing="ij")
        my, mx = yy % n, xx % n
        u = ((xx - cx) * np.cos(a) + (yy - cy) * np.sin(a)) / px
        v = (-(xx - cx) * np.sin(a) + (yy - cy) * np.cos(a)) / px
        nz = rough_edge[my, mx] * 0.014
        inside = np.minimum(l - np.abs(u), b - np.abs(v)) + nz
        base = np.median(height[my, mx])
        top = base + 0.035 * (0.6 + 0.4 * scale) + u * r.normal(0, 0.18) + v * r.normal(0, 0.25)
        top = top - np.clip(0.008 - inside, 0, None) * 1.2
        hit = (inside > 0) & (top > height[my, mx])
        height[my[hit], mx[hit]] = top[hit]
        ident[my[hit], mx[hit]] = k
    height -= gaussian_filter(height, 220, mode="wrap")
    ao = cavity(height, (4, 14, 40), 26)
    grit = fbm(sh, 75, 0.7, 40)
    lump = fbm(sh, 76, 1.6, 8, 200)
    tone, light = r.random(count)[ident], r.normal(0, 0.17, count)[ident]
    col = mix(solid(sh, rgb(152, 90, 72)), solid(sh, rgb(182, 122, 98)), tone)
    col = mix(col, solid(sh, rgb(186, 176, 160)), (r.random(count) < 0.2)[ident] * 0.9)
    col = mix(col, solid(sh, rgb(108, 66, 58)), (r.random(count) < 0.1)[ident] * 0.8)
    col = col * (1 + light + (grit - 0.5) * 0.45 + (lump - 0.5) * 0.3)[..., None]
    soil = solid(sh, rgb(150, 122, 98)) * (0.85 + (grit - 0.5) * 0.9)[..., None]
    col = mix(col, soil, (ident == 0) * 1.0)
    col = mix(col, solid(sh, rgb(190, 168, 146)), step(0.5, 0.75, lump) * 0.38)
    col = col * (0.42 + 0.58 * ao)[..., None]
    write_set("rubble", col, height * 0.6, 0.92 + (grit - 0.5) * 0.12, metres, ao=ao)


if __name__ == "__main__":
    brick(); paving(); kerb(); stone_trim(); concrete(); plaster(); rubble()
