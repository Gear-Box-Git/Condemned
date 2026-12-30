"""Fuel tanks: whole, then burst down to a torn, buckled ring with its lid gone."""
import numpy as np
from geo import Geo, UP, WHITE, lin, rot, unit, v3
from air_kit import BLACK, PAINT, RUST, STEEL, Tube

RAD, HIGH = 4.4, 7.6
COLS, CELL = 56, 0.4
ROWS = int(HIGH / CELL)
WHITEWASH = lin(228, 216, 198)


def whole(row, a, inner):
    r = RAD - (0.06 if inner else 0.0) + 0.05 * (np.floor(row * CELL / 1.9) % 2)
    return v3(np.sin(a) * r, row * CELL, np.cos(a) * r), (a * RAD, -row * CELL)


def tank():
    g = Geo(51)
    t = Tube(ROWS, COLS, whole, 1, 0.0)
    t.own[:] = "tank"
    t.build(g, "tank", lambda i, j: (PAINT, tuple(WHITEWASH[:3]) + (0.55 if i == 0 else (0.8 if i % 5 == 4 else 1.0),)))
    for y in (1.9, 3.8, 5.7, HIGH):
        g.lathe(PAINT, [(RAD, y - 0.05), (RAD + 0.12, y - 0.05), (RAD + 0.12, y + 0.05), (RAD, y + 0.05)], COLS, (0, 0, 0), lin(200, 188, 170), False)
    g.lathe(PAINT, [(RAD + 0.05, HIGH), (2.2, HIGH + 0.45), (0.0, HIGH + 0.6)], COLS, (0, 0, 0), lin(206, 190, 168))
    for x, z in ((1.4, 0.8), (-1.8, -1.2)):
        g.lathe(PAINT, [(0.35, HIGH + 0.4), (0.35, HIGH + 0.85), (0.0, HIGH + 0.9)], 10, (x, 0, z), STEEL, False)
    n = 18
    for k in range(n):
        a0, a1 = k / n * 2 * np.pi, (k + 1) / n * 2 * np.pi
        p, q = [v3(np.sin(a) * (RAD - 0.15), HIGH + 1.05, np.cos(a) * (RAD - 0.15)) for a in (a0, a1)]
        g.tube(PAINT, [p, q], 0.03, 4, STEEL, False)
        g.tube(PAINT, [p - UP * 0.5, q - UP * 0.5], 0.025, 4, STEEL, False)
        g.tube(PAINT, [p - UP * 1.0, p], 0.03, 4, STEEL, False)
    # A stair that winds a third of the way round.
    for k in range(30):
        a = 0.4 + k * 0.075
        y = 0.2 + k * (HIGH - 0.2) / 30
        d = rot(UP, a)
        g.box(PAINT, d @ v3(0, y, RAD + 0.5), (0.34, 0.05, 0.8), d, STEEL)
        if k % 2 == 0:
            g.tube(PAINT, [d @ v3(0, y, RAD + 0.88), d @ v3(0, y + 1.0, RAD + 0.88)], 0.02, 4, STEEL, False)
    a = 0.4 + np.arange(31) * 0.075
    for lift in (0.0, 1.0):
        g.tube(PAINT, [v3(np.sin(q) * (RAD + 0.88), 0.2 + k * (HIGH - 0.2) / 30 + lift, np.cos(q) * (RAD + 0.88)) for k, q in enumerate(a)], 0.03, 5, STEEL, False)
    g.lathe("concrete", [(RAD + 0.5, -0.1), (RAD + 0.5, 0.12), (RAD - 0.2, 0.14)], 32, (0, 0, 0), WHITE, False)
    # Hazard board: a plain red band, no maker's name.
    for s in range(6):
        d = rot(UP, -0.9 + s * 0.09)
        g.box(PAINT, d @ v3(0, 3.0, RAD + 0.09), (0.4, 1.1, 0.04), d, lin(176, 44, 30) if s in (0, 5) else lin(214, 160, 46))
    return g


def ring(seed):
    """What is left: a low torn wall, burnt, leaning out where it split."""
    r = np.random.default_rng(seed)
    ph = r.uniform(0, 6, 5)

    def high(a):
        h = 1.5 + 0.7 * np.sin(a + ph[0]) + 0.35 * np.sin(3 * a + ph[1]) + 0.25 * np.sin(7 * a + ph[2])
        return h + 0.3 * np.sin(13 * a + ph[3])

    def at(row, a, inner):
        f = row / 5.0
        out = 0.35 * np.sin(2 * a + ph[4]) + 0.8 * f * f * np.sin(5 * a + ph[1]) + 0.25 * np.sin(9 * a + ph[2]) * f
        rad = RAD + out - (0.07 if inner else 0.0)
        return v3(np.sin(a) * rad, -0.05 + f * max(high(a), 0.3), np.cos(a) * rad), (a * RAD, -f * 2.0)

    t = Tube(5, COLS, at, seed, 0.12)
    t.own[:] = "ring"
    g = Geo(seed)

    def look(i, j):
        k = r.uniform(0.35, 0.75) if i < 2 else r.uniform(0.7, 1.15)
        return RUST, (k, k * 0.86, k * 0.76, 1.0)

    t.build(g, "ring", look, (0.16, 0.13, 0.12, 1), (0.8, 0.6, 0.5, 1), RUST)
    # Collapsed stair and roof plates inside.
    for k in range(7):
        a, d = r.uniform(0, 6.28), r.uniform(0.5, 3.4)
        turn = rot(UP, r.uniform(0, 6)) @ rot((1, 0, 0), r.uniform(-0.5, 0.5))
        g.box(RUST, (np.sin(a) * d, r.uniform(0.1, 0.5), np.cos(a) * d), (r.uniform(1.0, 2.4), 0.04, r.uniform(0.8, 1.7)), turn, (0.3, 0.26, 0.24, 1))
    return g


def lid():
    """Blown-off roof, folded once."""
    g = Geo(58)
    r = np.random.default_rng(4)
    n, m = 28, 5

    def p(i, k):
        a, f = i / n * 2 * np.pi, k / m
        x, z = np.sin(a) * RAD * f, np.cos(a) * RAD * f
        y = 0.5 * (1 - f) + 0.32 * abs(x + 0.6) ** 1.3 * 0.55 + 0.12 * np.sin(6 * a) * f
        return v3(x, y, z)

    for i in range(n):
        for k in range(m):
            q = [p(i, k), p(i, k + 1), p(i + 1, k + 1), p(i + 1, k)]
            c = r.uniform(0.75, 1.0)
            g.quad(PAINT, *q, uv=[(w[0], w[2]) for w in q], col=(WHITEWASH[0] * c, WHITEWASH[1] * c, WHITEWASH[2] * c, 0.75))
            g.quad(PAINT, *[w - UP * 0.03 for w in q[::-1]], uv=[(w[0], w[2]) for w in q[::-1]], col=(0.14, 0.11, 0.1, 1))
    return g


def plate(seed, w, h):
    """A curved strake of tank wall, torn and scorched."""
    g = Geo(seed)
    r = np.random.default_rng(seed)
    n = 8
    x = np.linspace(-w / 2, w / 2, n + 1)
    lo = [v3(a, 0.06 * a * a + 0.02, -h / 2 + r.uniform(-0.15, 0.15)) for a in x]
    hi = [v3(a, 0.06 * a * a + 0.1, h / 2 + r.uniform(-0.2, 0.2)) for a in x]
    for k in range(n):
        q = [hi[k], hi[k + 1], lo[k + 1], lo[k]]
        c = r.uniform(0.5, 1.0)
        g.quad(PAINT, *q, uv=[(p[0], p[2]) for p in q], col=(WHITEWASH[0] * c, WHITEWASH[1] * c * 0.94, WHITEWASH[2] * c * 0.88, 0.7))
        g.quad(PAINT, *[p - UP * 0.03 for p in q[::-1]], uv=[(p[0], p[2]) for p in q[::-1]], col=(0.14, 0.11, 0.1, 1))
    return g


def pipes():
    """Header pipe between the tanks and the loading stand, along X, 16 m."""
    g = Geo(59)
    for z, y in ((0, 0.5), (0.45, 0.5)):
        g.tube(PAINT, [(-8, y, z), (8, y, z)], 0.13, 8, lin(176, 150, 116))
    for x in np.arange(-7, 8, 3.5):
        g.box("concrete", (x, 0.18, 0.22), (0.3, 0.4, 1.0))
        g.lathe(PAINT, [(0.0, 0.62), (0.2, 0.62), (0.2, 0.68), (0.0, 0.68)], 10, (x + 1.2, 0.2, 0), lin(176, 44, 30), False)
    return g


def make():
    return {"tank": tank(), "ring_0": ring(61), "ring_1": ring(62), "ring_2": ring(63), "lid": lid(), "plate_0": plate(64, 3.4, 1.9), "plate_1": plate(65, 2.0, 1.6), "pipes": pipes()}
