"""The carousel. `ride` turns and tears free as one; `ride_broken` is how it ends up.
Origin on the ground under its middle."""
import numpy as np
from fair_wheel import WARM, bulb
from geo import Geo, UP, WHITE, lin, rot, unit, v3

PAINT = "painted_metal"
RED = lin(186, 38, 30)
CREAM = lin(234, 222, 200)
GOLD = lin(222, 160, 62)
DECK = 6.6
EAVE = 7.3
EAVE_Y = 5.2
PEAK_Y = 8.5


def horse(coat, saddle):
    """Mid-leap, nose to -Z, pole through the origin; the back is about 0.35 above it."""
    g = Geo(2)

    def limb(pts, rad, col=coat, seg=7):
        g.tube(PAINT, [v3(*p) for p in pts], rad, seg, col)

    limb([(0, 0.05, 0.78), (0, 0.12, 0.55), (0, 0.08, 0.1), (0, 0.12, -0.35), (0, 0.2, -0.62)],
         [0.12, 0.27, 0.25, 0.27, 0.16], coat, 10)
    limb([(0, 0.15, -0.45), (0, 0.48, -0.68), (0, 0.78, -0.82)], [0.21, 0.155, 0.11])
    limb([(0, 0.84, -0.74), (0, 0.78, -0.94), (0, 0.62, -1.16), (0, 0.56, -1.24)], [0.09, 0.125, 0.085, 0.06])
    for sx in (-1, 1):
        limb([(sx * 0.055, 0.86, -0.76), (sx * 0.07, 1.0, -0.74)], [0.04, 0.008], coat, 4)
        limb([(sx * 0.13, 0.0, -0.45), (sx * 0.14, -0.2, -0.8), (sx * 0.14, -0.5, -0.66), (sx * 0.14, -0.6, -0.6)],
             [0.11, 0.07, 0.045, 0.055])
        limb([(sx * 0.13, 0.05, 0.55), (sx * 0.15, -0.28, 0.72), (sx * 0.15, -0.42, 1.02), (sx * 0.15, -0.56, 1.1)],
             [0.14, 0.08, 0.05, 0.055])
    # Mane and tail in one swept strip each.
    limb([(0, 0.95, -0.68), (0, 0.72, -0.56), (0, 0.42, -0.36)], [0.05, 0.08, 0.05], saddle, 5)
    limb([(0, 0.2, 0.78), (0, 0.1, 1.05), (0, -0.25, 1.2)], [0.05, 0.09, 0.03], saddle, 5)
    g.box(PAINT, (0, 0.34, 0.05), (0.42, 0.1, 0.5), None, saddle)
    g.box(PAINT, (0, 0.42, 0.28), (0.34, 0.16, 0.08), None, GOLD)
    for z in (-0.25, 0.32):
        g.lathe(PAINT, [(0.285, -0.03), (0.285, 0.03)], 10, (0, 0, 0), GOLD)
        for k in range(1, 21):
            g.p[-k] = [rot((1, 0, 0), np.pi / 2) @ q + v3(0, 0.1, z) for q in g.p[-k]]
            g.n[-k] = [rot((1, 0, 0), np.pi / 2) @ q for q in g.n[-k]]
    return g


def canopy(g, broken):
    m = 24
    r = np.random.default_rng(5)
    rows = [(EAVE, EAVE_Y), (5.2, EAVE_Y + 0.85), (3.0, EAVE_Y + 1.9), (1.2, EAVE_Y + 2.75), (0.35, PEAK_Y - 0.15)]
    torn = {4: 3, 5: 2, 13: 3, 19: 1} if broken else {}

    def at(rad, a, y, sag=0.0):
        p = v3(np.sin(a) * rad, y, np.cos(a) * rad)
        if broken:
            k = (rad / EAVE) ** 2
            p[1] -= k * (0.55 * max(np.sin(a * 2 + 0.6), 0) + 0.3 * max(np.sin(a * 5), 0))
        p[1] -= sag
        return p

    for k in range(m):
        a0, a1 = k / m * 2 * np.pi, (k + 1) / m * 2 * np.pi
        am = (a0 + a1) / 2
        col = RED if k % 2 else CREAM
        under = tuple(np.array(col[:3]) * 0.4) + (0.75,)
        for j, ((r0, y0), (r1, y1)) in enumerate(zip(rows, rows[1:])):
            if k in torn and j < torn[k]:
                if j == torn[k] - 1:  # a rag still hangs from the last sound seam
                    p, q = at(r1, a0, y1), at(r1, a1, y1)
                    tip = at((r0 + r1) / 2, am, y0 - 1.0)
                    g.tri("canvas", [tip, q, p], [(0, 1), (1, 0), (0, 0)], under)
                    g.tri("canvas", [tip, p, q], [(0, 1), (1, 0), (0, 0)], col)
                continue
            # Canvas dips between its ribs.
            s0, s1 = 0.1 * r0 / EAVE, 0.1 * r1 / EAVE
            for b0, b1, f0, f1 in ((a0, am, 0, 1), (am, a1, 1, 0)):
                p = [at(r0, b0, y0, s0 * f0), at(r0, b1, y0, s0 * f1), at(r1, b1, y1, s1 * f1), at(r1, b0, y1, s1 * f0)]
                g.quad("canvas", *p, col=col)
                g.quad("canvas", *[q - UP * 0.03 for q in p[::-1]], col=under)
        g.tube(PAINT, [at(rad, a0, y - 0.04) for rad, y in rows], 0.045, 4, GOLD, False)
        # Rounding board and scalloped valance.
        if not (broken and k in (4, 5, 13)):
            p, q = at(EAVE, a0, EAVE_Y), at(EAVE, a1, EAVE_Y)
            g.quad(PAINT, p - UP * 0.5, q - UP * 0.5, q + UP * 0.08, p + UP * 0.08, None, GOLD if k % 2 else RED)
            g.quad(PAINT, q - UP * 0.5, p - UP * 0.5, p + UP * 0.08, q + UP * 0.08, None, (0.2, 0.12, 0.07, 1))
            steps = 6
            for i in range(steps):
                t0, t1 = i / steps, (i + 1) / steps
                d0, d1 = 0.42 * np.sin(np.pi * t0) ** 0.5, 0.42 * np.sin(np.pi * t1) ** 0.5
                a, b = p + (q - p) * t0 - UP * 0.5, p + (q - p) * t1 - UP * 0.5
                pts = [a - UP * d0, b - UP * d1, b, a]
                g.quad("canvas", *pts, col=CREAM if k % 2 else RED)
                g.quad("canvas", *pts[::-1], col=under)
            for i in range(3):
                if not broken or r.random() < 0.7:
                    s = p + (q - p) * (i + 0.5) / 3
                    out = unit(v3(s[0], 0, s[2]))
                    bulb(g, s + out * 0.1 - UP * 0.2, 0.11, WARM, (k * 3 + i) / 6.0 % 1)
        if k % 2 == 0:
            for j in range(1, 6):
                if not broken or r.random() < 0.55:
                    f = j / 6
                    rad = EAVE + (0.35 - EAVE) * f
                    y = np.interp(-rad, [-q[0] for q in rows], [q[1] for q in rows])
                    bulb(g, at(rad, a0, y + 0.1), 0.09, WARM, j / 6.0)
    g.lathe(PAINT, [(0.45, PEAK_Y - 0.25), (0.5, PEAK_Y - 0.05), (0.2, PEAK_Y + 0.1), (0.26, PEAK_Y + 0.4), (0.0, PEAK_Y + 0.75)],
            12, (0, 0, 0), GOLD)


def ride(broken):
    g = Geo(4)
    r = np.random.default_rng(3)
    # Deck: boards on top, painted panels round the edge, dark framing below.
    g.lathe("wood_boards", [(DECK, 0.92), (DECK - 0.02, 0.95), (4.5, 0.95), (2.2, 0.95), (0.0, 0.95)], 36, (0, 0, 0), lin(226, 190, 150), False)
    g.lathe("wood_boards", [(0.0, 0.42), (DECK - 0.5, 0.42), (DECK - 0.35, 0.75)], 24, (0, 0, 0), lin(92, 74, 60), False)
    m = 24
    for k in range(m):
        a0, a1 = k / m * 2 * np.pi, (k + 1) / m * 2 * np.pi
        p, q = v3(np.sin(a0), 0, np.cos(a0)) * DECK, v3(np.sin(a1), 0, np.cos(a1)) * DECK
        if broken and k in (2, 3, 9, 16, 22):
            continue
        g.quad(PAINT, p + UP * 0.4, q + UP * 0.4, q + UP * 0.92, p + UP * 0.92, None, RED if k % 2 else CREAM)
        g.quad(PAINT, q + UP * 0.4, p + UP * 0.4, p + UP * 0.92, q + UP * 0.92, None, (0.1, 0.07, 0.05, 1))
        bulb(g, (p + q) / 2 * 1.012 + UP * 0.66, 0.08, WARM, k / 4.0 % 1)
    # Spokes under the deck, for when it stands on edge.
    for k in range(12):
        a = k / 12 * 2 * np.pi
        t = rot(UP, a)
        g.box("rust_metal", t @ v3(0, 0.33, DECK * 0.48), (0.16, 0.2, DECK * 0.9), t)
    # Organ drum: eight mirrors in gilt frames.
    for k in range(8):
        t = rot(UP, k * np.pi / 4)
        g.box(PAINT, t @ v3(0, 2.9, 1.5), (1.26, 3.9, 0.1), t, CREAM if k % 2 else RED)
        g.box("glass_dark", t @ v3(0, 3.0, 1.57), (0.86, 2.2, 0.04), t, (3.2, 3.0, 2.6, 1))
        for y in (1.8, 4.2):
            g.box(PAINT, t @ v3(0, y, 1.6), (1.1, 0.14, 0.08), t, GOLD)
        for i in range(3):
            bulb(g, t @ v3(-0.4 + i * 0.4, 4.55, 1.62), 0.08, WARM, i / 3)
    g.lathe(PAINT, [(1.62, 4.8), (1.9, 5.1), (1.9, 5.3), (0.4, 5.9)], 16, (0, 0, 0), GOLD, False)
    g.tube("rust_metal", [(0, -0.5, 0), (0, PEAK_Y - 0.3, 0)], 0.22, 10)
    # Horses in two rings on brass poles.
    coats = [lin(238, 230, 214), lin(226, 212, 192), lin(196, 172, 146), lin(240, 234, 224)]
    trims = [RED, lin(42, 84, 150), lin(226, 156, 40), lin(46, 122, 110)]
    for ring, (rad, count) in enumerate(((5.35, 12), (3.4, 8))):
        for k in range(count):
            a = (k + ring * 0.5) / count * 2 * np.pi
            lost = broken and (k + ring * 3) % 4 == 1
            foot = v3(np.sin(a) * rad, 0.95, np.cos(a) * rad)
            top = v3(np.sin(a) * rad, EAVE_Y + 0.2 + (EAVE - rad) * 0.35, np.cos(a) * rad)
            if broken:
                top[1] -= 0.5
                mid = (foot + top) / 2 + r.normal(0, 0.28, 3) * v3(1, 0, 1)
                g.tube(PAINT, [foot, mid, top], 0.04, 6, GOLD, False)
            else:
                g.tube(PAINT, [foot, top], 0.04, 6, GOLD, False)
            if lost:
                continue
            up = 2.05 + 0.35 * np.sin(k * 2.4 + ring)
            t = rot(UP, a + np.pi / 2)
            if broken:
                t = rot(unit(r.normal(0, 1, 3)), r.uniform(0.1, 0.4)) @ t
                up -= r.uniform(0, 0.6)
            g.add(horse(coats[(k + ring) % 4], trims[(k * 3 + ring) % 4]), v3(foot[0], up, foot[2]), t)
    canopy(g, broken)
    return g


def plinth():
    """What it stood on: a round slab, the torn bearing and a ring of rail."""
    g = Geo(6)
    g.lathe("concrete", [(6.9, -0.1), (6.9, 0.26), (6.8, 0.32), (0.0, 0.32)], 36, (0, 0, 0), WHITE, False)
    for rad in (4.4, 4.75):
        g.lathe("rust_metal", [(rad, 0.32), (rad, 0.42), (rad + 0.08, 0.42), (rad + 0.08, 0.32)], 36, (0, 0, 0), WHITE, False)
    return g


def stub():
    g = Geo(7)
    g.lathe("rust_metal", [(0.7, 0.3), (0.7, 0.62), (0.45, 0.66), (0.4, 1.0)], 14)
    for k in range(9):
        a = k * 0.7
        g.tube("rust_metal", [v3(np.sin(a) * 0.36, 0.7, np.cos(a) * 0.36), v3(np.sin(a) * 0.45, 1.25, np.cos(a) * 0.45),
                              v3(np.sin(a + 0.2) * (0.6 + 0.1 * (k % 3)), 1.55 + 0.15 * (k % 4), np.cos(a) * 0.62)], [0.07, 0.05, 0.02], 5)
    return g


def make():
    pale, red, blue = lin(238, 230, 214), RED, lin(42, 84, 150)
    return {"ride": ride(False), "ride_broken": ride(True), "plinth": plinth(), "stub": stub(),
            "horse_a": horse(pale, red), "horse_b": horse(lin(226, 212, 192), blue)}
