"""Tents, stalls, barriers, masts and signs for the funfair."""
import numpy as np
from fair_wheel import WARM, bulb
from geo import Geo, UP, WHITE, lin, rot, unit, v3
import town_props

PAINT = "painted_metal"
RED, BLUE, AMBER = lin(188, 40, 32), lin(40, 84, 150), lin(228, 154, 44)
CREAM = lin(236, 226, 206)
WOOD = lin(186, 124, 84)
STEEL = lin(150, 150, 148)


def tent(colour, seed):
    """Round top, 5.5 m across the wall, 7.6 m to the pole. Doorway at +Z."""
    g = Geo(seed)
    m = 24
    rows = [(5.95, 2.55), (4.6, 3.25), (3.0, 4.2), (1.5, 5.35), (0.12, 6.7)]
    shade = lambda c: tuple(np.array(c[:3]) * 0.4) + (0.8,)

    def at(rad, a, y):
        return v3(np.sin(a) * rad, y, np.cos(a) * rad)

    for k in range(m):
        a0, a1 = (k - 0.5) / m * 2 * np.pi, (k + 0.5) / m * 2 * np.pi
        am = (a0 + a1) / 2
        col = colour if k % 2 else CREAM
        for (r0, y0), (r1, y1) in zip(rows, rows[1:]):
            s0, s1 = 0.12 * r0 / 6, 0.12 * r1 / 6
            for b0, b1, f0, f1 in ((a0, am, 0, 1), (am, a1, 1, 0)):
                g.quad("canvas", at(r0, b0, y0 - s0 * f0), at(r0, b1, y0 - s0 * f1), at(r1, b1, y1 - s1 * f1), at(r1, b0, y1 - s1 * f0), None, col)
        # Valance with a rounded foot.
        for i in range(4):
            t0, t1 = i / 4, (i + 1) / 4
            p, q = at(5.97, a0 + (a1 - a0) * t0, 2.56), at(5.97, a0 + (a1 - a0) * t1, 2.56)
            d0, d1 = 0.32 + 0.22 * np.sin(np.pi * t0), 0.32 + 0.22 * np.sin(np.pi * t1)
            pts = [p - UP * d0, q - UP * d1, q, p]
            g.quad("canvas", *pts, col=CREAM if k % 2 else colour)
            g.quad("canvas", *pts[::-1], col=shade(col))
        # Wall panels, gathered a little at each seam; the doorway is open and dark.
        if k == 0:
            g.quad("canvas", at(5.2, a0, 0), at(5.2, a1, 0), at(5.2, a1, 2.7), at(5.2, a0, 2.7), None, (0.02, 0.015, 0.012, 1))
            for s, a in ((-1, a0), (1, a1)):
                f = [at(5.52, a, 0.05), at(5.75, a + s * 0.09, 0.05), at(5.7, a + s * 0.03, 1.2), at(5.52, a - s * 0.07, 2.6), at(5.52, a, 2.6)]
                tri = [(0, 1, 2), (0, 2, 4), (2, 3, 4)]
                for i, j, l in tri:
                    q = [f[i], f[j], f[l]]
                    g.tri("canvas", q, [(p[0], -p[1]) for p in q], CREAM)
                    g.tri("canvas", q[::-1], [(p[0], -p[1]) for p in q[::-1]], CREAM)
        else:
            low = tuple(col[:3]) + (0.35,)
            for b0, b1, r0, r1 in ((a0, am, 5.42, 5.58), (am, a1, 5.58, 5.42)):
                g.quad("canvas", at(r0, b0, -0.05), at(r1, b1, -0.05), at(r1, b1, 0.7), at(r0, b0, 0.7), None, [low, low, col, col])
                g.quad("canvas", at(r0, b0, 0.7), at(r1, b1, 0.7), at(r1, b1, 2.6), at(r0, b0, 2.6), None, col)
        for i in range(2):
            bulb(g, at(6.02, a0 + (a1 - a0) * i / 2, 2.62), 0.11, WARM, (k * 2 + i) / 8.0 % 1)
        if k % 3 == 1:
            foot = at(8.3, a0, 0.0)
            g.tube("canvas", [at(5.95, a0, 2.56), foot], 0.022, 4, lin(150, 136, 112), False)
            g.tube("wood_boards", [foot + UP * 0.3 + unit(foot) * 0.12, foot - UP * 0.1], 0.04, 5)
    g.tube("wood_boards", [(0, 6.2, 0), (0, 7.7, 0)], 0.07, 6)
    p = [v3(0, 7.65, 0), v3(0.95, 7.4, 0.12), v3(0, 7.15, 0)]
    g.tri("canvas", p, [(0, 0), (1, 0), (0, 1)], colour)
    g.tri("canvas", p[::-1], [(0, 0), (1, 0), (0, 1)], colour)
    return g


def stall(colour, seed, kind):
    """3.6 by 2.8 m, counter and awning toward +Z, sign board with bulbs on top."""
    g = Geo(seed)
    r = g.r
    for x0, x1, z0, z1 in ((-1.8, 1.8, -1.4, -1.4), (-1.8, -1.8, -1.4, 1.2), (1.8, 1.8, -1.4, 1.2)):
        for k in range(14):
            c = np.array(WOOD[:3]) * r.uniform(0.7, 1.1)
            y = 0.1 + k * 0.19
            mid = v3((x0 + x1) / 2, y, (z0 + z1) / 2)
            size = (3.6, 0.18, 0.05) if z0 == z1 else (0.05, 0.18, 2.6)
            g.box("wood_boards", mid, size, None, tuple(c) + (0.55 if k == 0 else 1.0,))
    for k in range(5):
        c = np.array(WOOD[:3]) * r.uniform(0.7, 1.1)
        g.box("wood_boards", (0, 0.1 + k * 0.19, 1.2), (3.6, 0.18, 0.05), None, tuple(c) + (1.0,))
    for x in (-1.8, 1.8):
        for z in (-1.4, 1.2):
            g.box("wood_boards", (x, 1.35, z), (0.12, 2.7, 0.12), None, WOOD)
    g.box("wood_boards", (0, 1.06, 1.25), (3.8, 0.07, 0.55), None, lin(208, 160, 116))
    g.box("roof_felt", (0, 2.82, -0.1), (3.9, 0.1, 2.9), rot((1, 0, 0), 0.05))
    g.box(PAINT, (0, 0.05, -0.1), (3.5, 0.06, 2.5), None, (0.04, 0.03, 0.03, 1))
    # Shelves of prizes, or a shutter.
    if kind == "open":
        for y in (1.35, 1.95):
            g.box("wood_boards", (0, y, -1.15), (3.3, 0.05, 0.4), None, WOOD)
            for k in range(9):
                c = [RED, AMBER, BLUE, CREAM, lin(70, 140, 90)][r.integers(0, 5)]
                g.lathe("canvas", [(0, 0), (0.12, 0.05), (0.14, 0.18), (0.07, 0.27), (0.1, 0.34), (0, 0.42)], 7, (-1.5 + k * 0.375, y + 0.03, -1.12), c)
    else:
        for k in range(9):
            g.box(PAINT, (0, 1.2 + k * 0.16, 1.18), (3.45, 0.15, 0.04), None, lin(130, 126, 118))
    # Awning in seven stripes, sagging, with a skirt.
    m = 9
    for k in range(m):
        x0, x1 = -1.95 + 3.9 * k / m, -1.95 + 3.9 * (k + 1) / m
        col = colour if k % 2 == 0 else CREAM
        rows = [(2.72, 1.2), (2.5, 1.85), (2.2, 2.45)]
        for (y0, z0), (y1, z1) in zip(rows, rows[1:]):
            q = [v3(x0, y1, z1), v3(x1, y1, z1), v3(x1, y0, z0), v3(x0, y0, z0)]
            g.quad("canvas", *q, col=col)
            g.quad("canvas", *[p - UP * 0.02 for p in q[::-1]], col=tuple(np.array(col[:3]) * 0.5) + (1,))
        q = [v3(x0, 1.95, 2.47), v3(x1, 1.95, 2.47), v3(x1, 2.2, 2.45), v3(x0, 2.2, 2.45)]
        g.quad("canvas", *q, col=col)
        g.quad("canvas", *q[::-1], col=col)
    for x in (-1.85, 1.85):
        g.tube(PAINT, [(x, 1.5, 1.2), (x, 2.18, 2.42)], 0.02, 4, STEEL, False)
    # Sign board: bands of colour, no words.
    g.box(PAINT, (0, 3.2, 1.05), (3.7, 0.66, 0.1), None, colour)
    g.box(PAINT, (0, 3.2, 1.11), (3.2, 0.36, 0.03), None, CREAM)
    for k in range(5):
        t = rot((0, 0, 1), np.pi / 4)
        g.box(PAINT, (-1.2 + k * 0.6, 3.2, 1.135), (0.18, 0.18, 0.02), t, colour)
    for k in range(13):
        for y in (2.93, 3.47):
            bulb(g, (-1.8 + k * 0.3, y, 1.14), 0.075, WARM, k / 6.0 % 1)
    return g


def pole():
    """Leaning timber mast for the strings of bulbs, 5 m."""
    g = Geo(70)
    g.tube("wood_boards", [(0, -0.2, 0), (0.03, 2.5, 0.02), (0, 5.0, 0)], [0.1, 0.085, 0.07], 7, lin(150, 104, 74))
    for y in (0.5, 0.9, 1.3):
        g.lathe(PAINT, [(0.105, y), (0.105, y + 0.2)], 7, (0, 0, 0), CREAM if y == 0.9 else RED, False)
    g.box("rust_metal", (0, 4.92, 0), (0.3, 0.06, 0.06))
    return g


def barrier():
    """Steel crowd barrier, 2.9 m, faces +Z. Every panel wears a painted board."""
    g = Geo(71)
    for x in (-1.42, 1.42):
        g.tube(PAINT, [(x, 0, 0), (x, 1.1, 0)], 0.03, 5, STEEL, False)
        g.box(PAINT, (x, 0.03, 0), (0.06, 0.05, 0.6), None, STEEL)
    for y in (0.2, 1.1):
        g.tube(PAINT, [(-1.42, y, 0), (1.42, y, 0)], 0.026, 5, STEEL, False)
    for k in range(1, 16):
        x = -1.42 + 2.84 * k / 16
        g.box(PAINT, (x, 0.65, 0), (0.022, 0.9, 0.022), None, STEEL, "tb")
    return g


def boarded():
    """The same barrier hung with red and cream boards, for bends."""
    g = barrier()
    m = 8
    for k in range(m):
        x = -1.42 + 2.84 * (k + 0.5) / m
        c = np.array((RED if k % 2 else CREAM)[:3]) * g.r.uniform(0.8, 1.0)
        g.box("wood_boards", (x, 0.62, 0.05), (2.84 / m - 0.015, 0.62, 0.035), rot((0, 0, 1), g.r.normal(0, 0.008)), tuple(c) + (0.8,))
    return g


def striker():
    """High striker: a tower with a scale and a bell. Faces +Z."""
    g = Geo(72)
    g.box("wood_boards", (0, 0.2, 0.3), (1.8, 0.4, 2.2), None, WOOD)
    g.box("wood_boards", (0, 3.6, -0.3), (0.9, 6.6, 0.16), None, RED)
    for k in range(10):
        g.box(PAINT, (0, 0.9 + k * 0.6, -0.2), (0.7, 0.07, 0.04), None, CREAM)
        for s in (-0.4, 0.4):
            bulb(g, (s, 0.9 + k * 0.6, -0.18), 0.09, WARM, k / 10)
    g.box("rust_metal", (0, 3.6, -0.17), (0.08, 6.3, 0.06))
    g.lathe(PAINT, [(0.42, 6.75), (0.36, 7.0), (0.2, 7.2), (0, 7.28)], 14, (0, 0, -0.1), AMBER)
    g.lathe(PAINT, [(0.24, 0.4), (0.24, 0.56), (0, 0.56)], 12, (0, 0, 0.8), CREAM, False)
    for s in (-1, 1):
        beam = [(s * 1.3, 0, -1.2), (s * 0.35, 4.4, -0.36)]
        g.tube(PAINT, beam, 0.04, 5, STEEL, False)
    return g


def sweets():
    """A striped barrel that has escaped a sweet stall: rolls like a drum."""
    g = Geo(73)
    prof = [(0.27, -0.44), (0.31, -0.2), (0.32, 0.0), (0.31, 0.2), (0.27, 0.44)]
    m = 16
    for (r0, y0), (r1, y1) in zip(prof, prof[1:]):
        for k in range(m):
            a0, a1 = k / m * 2 * np.pi, (k + 1) / m * 2 * np.pi
            p = [v3(np.sin(a) * r, y, np.cos(a) * r) for a, r, y in ((a0, r0, y0), (a1, r0, y0), (a1, r1, y1), (a0, r1, y1))]
            g.quad("wood_boards", *p, col=RED if (k // 2) % 2 else CREAM)
    for y in (-0.42, 0.42):
        ring = [(0.0, y), (0.27, y)] if y < 0 else [(0.27, y), (0.0, y)]
        g.lathe("wood_boards", ring, m, (0, 0, 0), WOOD, False)
    for y in (-0.25, 0.25):
        g.lathe("rust_metal", [(0.312, y - 0.025), (0.325, y - 0.025), (0.325, y + 0.025), (0.312, y + 0.025)], m, (0, 0, 0), WHITE, False)
    return g


def _star(n=5, r0=0.66, r1=0.28):
    return [(np.sin(k * np.pi / n) * (r0 if k % 2 == 0 else r1), np.cos(k * np.pi / n) * (r0 if k % 2 == 0 else r1)) for k in range(2 * n)][::-1]


town_props.ICONS.update({
    "sign_star": (RED, [_star()]),
    "sign_horse": (BLUE, [[(-0.5, -0.55), (0.34, -0.55), (0.22, -0.1), (0.3, 0.02), (0.56, -0.12), (0.66, 0.06), (0.36, 0.42),
                           (0.24, 0.6), (0.14, 0.44), (-0.12, 0.34), (-0.36, 0.05)][::-1]]),
    "sign_cone": (lin(56, 124, 112), [[(-0.3, -0.02), (0.0, -0.62), (0.3, -0.02)], town_props._round(0.0, 0.22, 0.34)]),
})


def make():
    return {
        "tents": {"tent_red": tent(RED, 1), "tent_blue": tent(BLUE, 2), "tent_amber": tent(AMBER, 3)},
        "stalls": {"stall_red": stall(RED, 11, "open"), "stall_blue": stall(BLUE, 12, "open"), "stall_amber": stall(AMBER, 13, "shut"),
                   "striker": striker()},
        "yard": {"pole": pole(), "barrier": barrier(), "boarded": boarded()},
        "drops": {"sign_star": town_props.sign("sign_star"), "sign_horse": town_props.sign("sign_horse"),
                  "sign_cone": town_props.sign("sign_cone"), "sign_post": town_props.sign_post(), "drum": sweets()},
    }
