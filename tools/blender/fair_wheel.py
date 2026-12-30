"""The big wheel. Origin at the hub, axle along Z, so it stands facing +Z. `wheel_bent` is
the same wheel after it has hit the ground: +Z is then the underside."""
import numpy as np
from geo import Geo, UP, WHITE, lin, rot, unit, v3

PAINT = "painted_metal"
CREAM = lin(222, 210, 194)
YELLOW = lin(226, 160, 44)
WARM = (1.0, 0.50, 0.14)
R = 18.0
INNER = 15.0
CORE = 6.5
HALF = 1.45
AXLE = 4.3
HUB_Y = 21.5
CABINS = 12


def bulb(g, at, size=0.1, tint=WARM, phase=None):
    """Eight faces are plenty: glow does the rest. Alpha is its place in the chase."""
    c = tuple(tint) + (float(g.r.random() if phase is None else phase),)
    p = np.asarray(at, dtype=np.float64)
    ax = [v3(1, 0, 0), v3(0, 0, 1), v3(-1, 0, 0), v3(0, 0, -1)]
    for k in range(4):
        a, b = ax[k] * size, ax[(k + 1) % 4] * size
        g.tri("bulb", [p + b, p + UP * -size, p + a], [(0, 0)] * 3, c)
        g.tri("bulb", [p + a, p + UP * size, p + b], [(0, 0)] * 3, c)


def polar(r, a, z):
    return v3(np.cos(a) * r, np.sin(a) * r, z)


def wave(p):
    """How far the fallen wheel has buckled at a point, all in its own frame."""
    r = np.hypot(p[0], p[1])
    a = np.arctan2(p[1], p[0])
    k = (r / R) ** 2
    out = p.copy()
    out[2] += k * (0.32 * np.sin(3 * a + 0.8) + 0.2 * np.sin(5 * a + 2.0) + 0.12 * np.sin(9 * a))
    # Its first landing flattened the rim a little; the fall kinked it again.
    for at, deep in ((-1.4, 0.55), (0.35, 0.4), (2.3, 0.7)):
        d = (a - at + np.pi) % (2 * np.pi) - np.pi
        out[:2] *= 1 - deep / R * k * np.exp(-(d / 0.22) ** 2)
    return out


def make_wheel(bent):
    g = Geo(3)
    r = np.random.default_rng(8)
    at = wave if bent else (lambda p: p)
    n = 24
    ang = np.arange(n) / n * 2 * np.pi

    def rod(a, b, t, seg=4, col=CREAM, cuts=1):
        pts = [at(a + (b - a) * k / cuts) for k in range(cuts + 1)]
        g.tube(PAINT, pts, t, seg, col, False)

    for z in (-HALF, HALF):
        for rad, t, seg in ((R, 0.13, 7), (INNER, 0.085, 6), (CORE, 0.06, 5)):
            m = 72 if rad == R else 48
            ring = [at(polar(rad, k / m * 2 * np.pi, z)) for k in range(m + 1)]
            g.tube(PAINT, ring, t, seg, CREAM, False)
        for k, a in enumerate(ang):
            b = ang[(k + 1) % n]
            rod(polar(INNER, a, z), polar(R, a, z), 0.055)
            rod(polar(INNER, a, z), polar(R, b, z), 0.045)
            gone = bent and k in (3, 10, 11, 17)
            if not gone:
                rod(polar(0.9, a + 0.12, z * 1.6), polar(INNER, a, z), 0.06, 5, CREAM, 3)
            else:  # snapped halfway, end hanging
                p, q = polar(0.9, a + 0.12, z * 1.6), polar(INNER, a, z)
                mid = p + (q - p) * r.uniform(0.35, 0.6)
                g.tube(PAINT, [at(p), at(mid), at(mid + (q - p) * 0.08) + v3(0.2, 0.1, 0.9)], 0.06, 5, CREAM, False)
            if k % 2 == 0:
                rod(polar(CORE, a, z), polar(INNER, a + np.pi / 12, z), 0.04, 4, CREAM, 2)
                rod(polar(CORE, a, z), polar(INNER, a - np.pi / 12, z), 0.04, 4, CREAM, 2)
    for k, a in enumerate(ang):
        for rad in (R, INNER, CORE):
            rod(polar(rad, a, -HALF), polar(rad, a, HALF), 0.05 if rad > CORE else 0.035)
        rod(polar(R, a, -HALF), polar(R, a + np.pi / n * 2, HALF), 0.04)
    # Axles the cabins hang on.
    for k in range(CABINS):
        a = k / CABINS * 2 * np.pi
        rod(polar(INNER, a, -HALF - 0.2), polar(INNER, a, HALF + 0.2), 0.09, 6, YELLOW)
    # Hub drum, flanges and axle, turned to lie along Z.
    hub = Geo(4)
    hub.lathe(PAINT, [(0.0, -2.5), (0.95, -2.5), (0.95, 2.5), (0.0, 2.5)], 20, (0, 0, 0), YELLOW, False)
    for y in (-2.4, -0.05, 2.3):
        hub.lathe(PAINT, [(0.9, y), (1.35, y), (1.35, y + 0.12), (0.9, y + 0.12)], 20, (0, 0, 0), CREAM, False)
    hub.lathe("rust_metal", [(0.0, -AXLE), (0.32, -AXLE), (0.32, AXLE), (0.0, AXLE)], 14, (0, 0, 0), WHITE, False)
    g.add(hub, (0, 0, 0), rot((1, 0, 0), np.pi / 2))
    # Bulbs: rim, core and every other spoke, both faces.
    for z in (-HALF, HALF):
        s = np.sign(z) * 0.16
        for k in range(72):
            bulb(g, at(polar(R + 0.05, (k + 0.5) / 72 * 2 * np.pi, z)) + v3(0, 0, s), 0.13, WARM, k / 6.0 % 1.0)
        for k in range(24):
            bulb(g, at(polar(CORE, (k + 0.5) / 24 * 2 * np.pi, z)) + v3(0, 0, s), 0.1, WARM, k / 4.0 % 1.0)
        for k in range(0, n, 2):
            for j in range(1, 8):
                q = 0.9 + (INNER - 0.9) * j / 8
                if bent and r.random() < 0.3:
                    continue
                bulb(g, at(polar(q, ang[k] + 0.12 * (1 - j / 8), z * (1.6 - 0.6 * j / 8))) + v3(0, 0, s), 0.1, WARM, j / 8.0)
    return g


CABIN_COLOURS = {"red": lin(188, 44, 34), "blue": lin(44, 88, 158), "yellow": lin(228, 158, 36), "teal": lin(52, 132, 124)}


def cabin(colour, crushed=False):
    """Hangs from the origin; floor at -3. An open tub under a striped umbrella."""
    g = Geo(9)
    pale = lin(230, 218, 200)
    g.tube(PAINT, [(0, 0, -HALF * 0.9), (0, 0, HALF * 0.9)], 0.07, 6, YELLOW)
    g.lathe(PAINT, [(0.0, -3.0), (0.62, -3.0), (0.95, -2.72), (1.06, -2.2), (1.08, -1.95)], 16, (0, 0, 0), colour)
    g.lathe(PAINT, [(1.08, -1.95), (1.14, -1.93), (1.14, -1.84), (1.02, -1.84)], 16, (0, 0, 0), pale, False)
    g.lathe(PAINT, [(1.02, -1.84), (0.98, -2.3), (0.86, -2.7), (0.0, -2.7)], 16, (0, 0, 0), tuple(np.array(colour[:3]) * 0.55) + (0.6,))
    g.lathe(PAINT, [(1.075, -2.3), (1.1, -2.28), (1.1, -2.16), (1.08, -2.14)], 16, (0, 0, 0), pale, False)
    # Bench and pole.
    g.lathe("wood_boards", [(0.95, -2.36), (0.95, -2.3), (0.6, -2.3), (0.6, -2.7)], 12, (0, 0, 0), WHITE, False)
    g.tube(PAINT, [(0, -2.8, 0), (0, 0.05, 0)], 0.06, 6, pale, False)
    lean = 0.35 if crushed else 0.0
    for k in range(4):
        a = k * np.pi / 2 + np.pi / 4
        top = polar(1.0, a, 0)[[0, 2, 1]] + v3(lean, -0.62, lean * 0.4)
        g.tube(PAINT, [polar(1.06, a, 0)[[0, 2, 1]] + v3(0, -1.88, 0), top], 0.035, 5, pale, False)
    # Roof: sixteen gores in two colours with a short skirt.
    off = v3(lean, 0, lean * 0.4)
    m = 16
    for k in range(m):
        a0, a1 = k / m * 2 * np.pi, (k + 1) / m * 2 * np.pi
        col = colour if k % 2 else pale

        def at(rad, a, y):
            dent = 0.25 * np.exp(-((a - 1.0) / 0.7) ** 2) * (rad / 1.25) if crushed else 0.0
            return v3(np.sin(a) * rad, y - dent, np.cos(a) * rad) + off

        rows = [(1.26, -0.88), (1.25, -0.66), (0.75, -0.36), (0.12, -0.1)]
        for (r0, y0), (r1, y1) in zip(rows, rows[1:]):
            g.quad(PAINT, at(r0, a0, y0), at(r0, a1, y0), at(r1, a1, y1), at(r1, a0, y1), None, col)
            g.quad(PAINT, at(r1, a0, y1 - 0.02), at(r1, a1, y1 - 0.02), at(r0, a1, y0 - 0.02), at(r0, a0, y0 - 0.02), None,
                   tuple(np.array(col[:3]) * 0.45) + (0.7,))
        if k % 2 == 0:
            bulb(g, at(1.28, a0, -0.92), 0.075, WARM, k / m)
    g.box(PAINT, off * 0.5 + v3(0, -0.05, 0), (0.24, 0.12, 0.24), None, YELLOW)
    return g


def stand(bent):
    """Plinth, steps and four lattice legs. After the fall the front pair has splayed."""
    g = Geo(12)
    g.box("concrete", (0, 0.35, 0), (17.5, 0.9, 14.6))
    g.box("concrete", (0, 0.86, 0), (16.9, 0.12, 14.0), None, (0.9, 0.9, 0.9, 0.8))
    for k in range(3):
        g.box("concrete", (0, 0.12 + k * 0.24, 8.4 - k * 0.42), (3.6, 0.24, 0.5))
    for x in (-7.2, 7.2):
        for z in (-6.0, 6.0):
            g.box("concrete", (x, 1.25, z), (1.7, 0.8, 1.7))
            g.box("rust_metal", (x, 1.68, z), (1.3, 0.08, 1.3))
    for sz in (-1, 1):
        for sx in (-1, 1):
            foot = v3(sx * 7.2, 1.6, sz * 6.0)
            head = v3(sx * 0.75, HUB_Y - 0.4, sz * 5.0)
            if bent:
                head += v3(1.6 * (0.6 if sx > 0 else 1.0), -0.7 - 0.5 * (sx > 0), sz * (1.5 if sz > 0 else 0.7))
            leg(g, foot, head, bent and sz > 0)
        top = v3(0, HUB_Y - 0.55, sz * 5.0)
        if bent:
            top += v3(1.3, -0.95, sz * (1.5 if sz > 0 else 0.7))
        tilt = rot((0, 0, 1), -0.5) if bent else np.eye(3)
        g.box("rust_metal", top, (2.4, 0.5, 0.9), tilt)
        for sx in (-1, 1):  # jaws of the open saddle
            if bent and sx > 0:
                continue
            g.box("rust_metal", top + tilt @ v3(sx * 0.62, 0.62, 0), (0.4, 0.9, 0.85), tilt)
        # Cross brace low down, with a run of bulbs.
        a, b = v3(-5.3, 7.4, sz * 5.72), v3(5.3, 7.4, sz * 5.72)
        if not bent:
            g.tube(PAINT, [a, b], 0.13, 6, CREAM, False)
        else:
            g.tube(PAINT, [a, v3(-1.0, 6.0, sz * 6.1), v3(1.2, 4.1, sz * 6.6)], 0.13, 6, CREAM, False)
    # Winch house and control box.
    g.box("wood_boards", (-5.6, 2.0, 0), (2.4, 2.2, 3.0), None, lin(196, 120, 92))
    g.box(PAINT, (-5.6, 3.18, 0), (2.8, 0.14, 3.4), None, lin(150, 48, 38))
    g.box("glass_dark", (-4.38, 2.3, 0.4), (0.05, 0.9, 1.3))
    for k in range(9):
        bulb(g, (-4.2, 3.05, -1.6 + k * 0.4), 0.07, WARM, k / 3.0 % 1)
    # Railing round the plinth.
    for z in (-6.9, 6.9):
        for x in np.arange(-8, 8.1, 2.0):
            if z > 0 and abs(x) < 2.5:
                continue
            g.tube(PAINT, [(x, 0.9, z), (x, 1.9, z)], 0.035, 5, CREAM, False)
        for x0, x1 in (((-8, -4), (4, 8)) if z > 0 else ((-8, 8),)):
            for y in (1.4, 1.9):
                g.tube(PAINT, [(x0, y, z), (x1, y, z)], 0.03, 5, CREAM, False)
    return g


def leg(g, foot, head, kink):
    n = 15
    d = unit(head - foot)
    side = unit(np.cross(d, v3(0, 0, 1)))
    out = np.cross(side, d)

    def node(k, sx, sy):
        t = k / n
        w = 0.62 - 0.27 * t
        p = foot + (head - foot) * t
        if kink:
            p = p + v3(0.5, 0, 0.8) * np.sin(np.pi * min(t * 1.3, 1.0))
        return p + side * sx * w + out * sy * w

    cs = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    for c in cs:
        g.tube(PAINT, [node(k, *c) for k in range(n + 1)], 0.085, 6, CREAM, False)
    for f in range(4):
        a, b = cs[f], cs[(f + 1) % 4]
        for k in range(n):
            p, q = (a, b) if (k + f) % 2 else (b, a)
            g.tube(PAINT, [node(k, *p), node(k + 1, *q)], 0.045, 4, CREAM, False)
            if k % 3 == 0:
                g.tube(PAINT, [node(k, *a), node(k, *b)], 0.045, 4, CREAM, False)
    for k in range(1, n):
        if not kink or g.r.random() < 0.4:
            bulb(g, node(k, 0, 1.2 * np.sign(foot[2]) * np.sign(out[2])), 0.1, WARM, k / 5.0 % 1)


def make():
    out = {"wheel": make_wheel(False), "wheel_bent": make_wheel(True), "stand": stand(False), "stand_bent": stand(True)}
    for name, c in CABIN_COLOURS.items():
        out["cabin_" + name] = cabin(c)
        out["cabin_%s_crushed" % name] = cabin(c, True)
    return out
