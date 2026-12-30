"""The last plane out: a stubby cargo twin, invented, no airline, open at the back. Origin on
the ground under the middle, nose toward -Z. The ramp and propellers are separate parts."""
import numpy as np
from geo import Geo, UP, lin, rot, v3
from air_kit import BLACK, GLASS, PAINT, RUST, STEEL, Tube
from air_liner import slab

NOSE, TAIL, CELL, COLS = -7.5, 10.0, 0.35, 40
R = 1.8
SKIN, BAND, BELLY = lin(224, 214, 194), lin(78, 104, 92), lin(150, 146, 136)
LINING, RIB = lin(150, 146, 118), lin(112, 108, 84)
# (z, radius, height of the axis): the belly sweeps up behind the hold.
PROFILE = [(-7.5, 0.12, 1.75), (-7.2, 0.62, 1.8), (-6.4, 1.2, 1.98), (-5.3, 1.62, 2.2), (-4.2, R, 2.35),
           (3.4, R, 2.35), (5.6, 1.42, 2.8), (8.0, 0.8, 3.35), (10.0, 0.22, 3.75)]
# Where the hold ends and the ramp is hinged; the ramp's length and how far it drops.
FLOOR, SILL, RAMP, DROP = 0.80, 3.7, 3.4, 0.72


def ring(z):
    zs = [p[0] for p in PROFILE]
    return np.interp(z, zs, [p[1] for p in PROFILE]), np.interp(z, zs, [p[2] for p in PROFILE])


def at(row, a, inner):
    z = NOSE + row * CELL
    r, y = ring(z)
    r = max(r - (0.09 if inner else 0.0), 0.02)
    # Squarer than round, so a car fits through it.
    s, c = np.sin(a), np.cos(a)
    k = 1.0 / (abs(s) ** 3.2 + abs(c) ** 3.2) ** (1 / 3.2)
    return v3(s * r * k, y + c * r * k, z), (z, a * R)


def look(i, j):
    z = NOSE + (i + 0.5) * CELL
    deg = abs((j + 0.5) / COLS * 360.0 - 360.0 * (j >= COLS / 2))
    clean = 1.0 if i % 5 else 0.8
    if -6.7 < z < -5.4 and 18 < deg < 72:
        return GLASS, (0.5, 0.5, 0.52, 1)
    if 84 < deg < 104:
        return PAINT, tuple(BAND[:3]) + (clean,)
    if deg > 128:
        return PAINT, tuple(BELLY[:3]) + (clean * 0.85,)
    return PAINT, tuple(SKIN[:3]) + (clean,)


def hull():
    t = Tube(int((TAIL - NOSE) / CELL), COLS, at, 8, 0.0)
    t.own[:, :] = "hull"
    for i in range(t.rows):
        z = NOSE + (i + 0.5) * CELL
        for j in range(COLS):
            deg = abs((j + 0.5) / COLS * 360.0 - 360.0 * (j >= COLS / 2))
            if SILL < z < SILL + 4.2 and deg > 96:
                t.own[i, j] = "open"
    g = Geo(70)
    t.build(g, "hull", look, LINING, RIB)
    # The hold: floor, side benches, frames and a lamp at the far end.
    g.box(PAINT, (0, FLOOR - 0.05, (SILL - 4.4) / 2), (2.9, 0.1, SILL + 4.4), None, lin(92, 88, 80))
    g.box(PAINT, (0, 2.3, -4.4), (3.0, 3.0, 0.08), None, lin(110, 104, 86))
    for z in np.arange(-4.0, SILL + 0.1, 1.1):
        p = [at((z - NOSE) / CELL, np.radians(d), True)[0] for d in np.linspace(-118, 118, 17)]
        g.tube(PAINT, p, 0.055, 4, RIB, False)
    for s in (-1, 1):
        g.box(PAINT, (s * 1.45, 1.25, -0.6), (0.3, 0.08, 6.0), None, lin(120, 60, 44))
    g.box(PAINT, (0, 3.92, -1.0), (0.24, 0.06, 3.6), None, (7.0, 4.6, 2.4, 1))
    # Doors, window dots, exhaust stains are left to the paint; a few real windows.
    for s in (-1, 1):
        for z in (-3.6, -1.6, 0.4, 2.4):
            g.box(GLASS, (s * (R + 0.0), 2.95, z), (0.06, 0.4, 0.4), None, (0.45, 0.45, 0.48, 1))
        # Wheel housings and wheels.
        g.box(PAINT, (s * 1.95, 0.95, 0.3), (0.62, 0.8, 3.2), None, BAND)
        for z in (-0.5, 1.1):
            wheel(g, s * 1.95, 0.46, z, 0.46, 0.4)
    wheel(g, 0.0, 0.36, -5.6, 0.36, 0.3)
    g.tube(PAINT, [(0, 0.4, -5.6), (0, 1.3, -5.5)], 0.08, 6, STEEL)
    # High wing, engines, tail.
    for s in (-1, 1):
        m = v3(s, 1, 1)
        slab(g, [v3(0.0, 4.12, -2.7) * m, v3(0.0, 4.12, 0.5) * m], [v3(7.1, 4.42, -2.0) * m, v3(7.1, 4.42, 0.1) * m], 0.5, 0.2, (SKIN, BELLY))
        g.box(PAINT, (s * 7.1, 4.42, -0.95), (0.12, 0.16, 2.1), None, BAND)
        slab(g, [v3(0.0, 3.95, 7.7) * m, v3(0.0, 3.95, 9.8) * m], [v3(3.3, 4.05, 8.4) * m, v3(3.3, 4.05, 9.7) * m], 0.24, 0.1, (SKIN, BELLY))
        pod = Geo(71)
        pod.lathe(PAINT, [(0.0, -2.0), (0.36, -1.75), (0.52, -1.1), (0.54, 0.4), (0.4, 1.4), (0.16, 2.0), (0.0, 2.05)], 14, (0, 0, 0), BAND)
        g.add(pod, v3(s * 3.2, 4.02, -2.5), rot((1, 0, 0), np.pi / 2))
        g.tube(RUST, [(s * 3.62, 3.75, -2.6), (s * 3.75, 3.7, -1.6)], 0.09, 7)
        g.box(PAINT, (s * 7.2, 4.44, -1.6), (0.1, 0.1, 0.16), None, (6.0, 0.6, 0.3, 1) if s < 0 else (0.4, 5.0, 1.0, 1))
    slab(g, [v3(0, 3.9, 6.2), v3(0, 3.9, 9.9)], [v3(0, 7.1, 8.7), v3(0, 7.1, 10.3)], 0.26, 0.12, (BAND, BAND))
    g.box(PAINT, (0, 7.16, 9.5), (0.14, 0.1, 0.2), None, (6.0, 0.5, 0.3, 1))
    return g


def wheel(g, x, y, z, r, w):
    for rr, ww, col in ((r, w, BLACK), (r * 0.5, w + 0.04, STEEL)):
        k = Geo(72)
        k.lathe(PAINT, [(0.0, -ww / 2), (rr * 0.88, -ww / 2), (rr, -ww / 4), (rr, ww / 4), (rr * 0.88, ww / 2), (0.0, ww / 2)], 16, (0, 0, 0), col)
        g.add(k, v3(x, y, z), rot((0, 0, 1), np.pi / 2))


def ramp():
    """Hinged at the origin, lying along +Z."""
    g = Geo(73)
    g.box(PAINT, (0, -0.06, RAMP / 2), (2.7, 0.1, RAMP), None, lin(104, 100, 90))
    for k in range(9):
        g.box(PAINT, (0, 0.0, 0.25 + k * RAMP / 9), (2.5, 0.05, 0.06), None, STEEL)
    for s in (-1, 1):
        g.box(PAINT, (s * 1.36, 0.03, RAMP / 2), (0.08, 0.2, RAMP), None, lin(206, 160, 40))
    return g


def prop():
    """Three blades and a spinner about the Z axis, facing -Z."""
    g = Geo(74)
    g.box(PAINT, (0, 0, -0.1), (0.3, 0.3, 0.34), rot((0, 0, 1), 0.4), STEEL)
    for k in range(3):
        a = k * 2 * np.pi / 3
        t = rot((0, 0, 1), a)
        g.box(PAINT, t @ v3(0, 0.76, 0), (0.18, 1.25, 0.05), t @ rot(UP, 0.35), (0.06, 0.06, 0.06, 1))
        g.box(PAINT, t @ v3(0, 1.42, 0), (0.17, 0.12, 0.05), t @ rot(UP, 0.35), lin(214, 168, 48))
    return g


def make():
    return {"hull": hull(), "ramp": ramp(), "prop": prop()}
