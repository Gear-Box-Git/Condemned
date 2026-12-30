"""The giant dump truck, an invented one. Faces -Z, stands on its origin: 11.6 m long, 6.6 m
wide, 6.3 m high. Nodes: chassis, tub, load, wheel (origin at its hub, axle along X)."""
import numpy as np

import pit_rocks
from geo import Geo, UP, WHITE, lin, rot, unit, v3

PAINT = "painted_metal"
YELLOW = lin(232, 168, 34)
DEEP = lin(196, 132, 26)
DARK = lin(54, 52, 50)
GREY = lin(120, 116, 110)
R = 1.62


def wheel():
    g = Geo(1)
    w = 0.62
    side = rot((0, 0, 1), np.pi / 2)
    t = Geo(2)
    t.lathe("rubber", [(0.86, -w + 0.05), (1.15, -w), (1.45, -w + 0.05), (R - 0.05, -w + 0.2), (R - 0.05, w - 0.2),
                       (1.45, w - 0.05), (1.15, w), (0.86, w - 0.05)], 30)
    # Deep lugs, alternating left and right.
    for k in range(30):
        a = k / 30 * 2 * np.pi
        for s in (-1, 1):
            q = a + (0.10 if s > 0 else 0.0)
            turn = rot(UP, q) @ rot((0, 0, 1), 0.0)
            c = turn @ v3(0, s * 0.31, R - 0.03)
            t.box("rubber", c, (0.17, 0.52, 0.12), turn @ rot((0, 0, 1), s * 0.35))
    for s in (-1, 1):
        t.lathe(PAINT, [(0.88, s * (w - 0.1)), (0.74, s * (w - 0.24)), (0.42, s * (w - 0.3)), (0.36, s * (w - 0.08)), (0.0, s * (w - 0.08))][::s], 24, (0, 0, 0), YELLOW, False)
        for k in range(12):
            a = k / 12 * 2 * np.pi
            t.box(PAINT, (np.sin(a) * 0.6, s * (w - 0.24), np.cos(a) * 0.6), (0.09, 0.08, 0.09), rot(UP, a), GREY)
    g.add(t, (0, 0, 0), side)
    return g


def rail(g, pts, col=YELLOW, h=1.0):
    for a, b in zip(pts, pts[1:]):
        a, b = v3(*a), v3(*b)
        for y in (h, h * 0.55):
            g.tube(PAINT, [a + UP * y, b + UP * y], 0.035, 5, col, False)
        for t in np.linspace(0, 1, max(int(np.linalg.norm(b - a) / 0.9), 1) + 1):
            q = a + (b - a) * t
            g.tube(PAINT, [q, q + UP * h], 0.035, 5, col, False)


def chassis():
    g = Geo(3)
    for x in (-0.95, 0.95):
        g.box(PAINT, (x, 1.95, 0.4), (0.5, 0.85, 9.6), None, DARK)
    for z in (-3.6, -1.0, 1.2, 3.4, 5.0):
        g.box(PAINT, (0, 1.95, z), (1.6, 0.6, 0.45), None, DARK)
    for z in (-3.3, 2.9):
        g.tube("rust_metal", [(-2.3, R, z), (2.3, R, z)], 0.34, 12)
        g.lathe("rust_metal", [(0.0, -0.7), (0.62, -0.35), (0.72, 0), (0.62, 0.35), (0.0, 0.7)], 16, (0, R, z))
    # Front struts.
    for x in (-1.5, 1.5):
        g.tube(PAINT, [(x, 1.7, -3.3), (x, 3.3, -3.1)], 0.24, 10, GREY)
        g.tube(PAINT, [(x * 0.62, 1.7, 2.9), (x * 0.62, 2.9, 1.7)], 0.2, 10, GREY)
    # Nose: radiator, bumper, engine deck.
    g.box(PAINT, (0, 2.75, -4.3), (2.7, 2.1, 1.9), None, YELLOW)
    g.box(PAINT, (0, 2.72, -5.28), (2.3, 1.75, 0.08), None, DARK)
    for k in range(9):
        g.box(PAINT, (0, 2.0 + k * 0.18, -5.34), (2.3, 0.05, 0.08), rot((1, 0, 0), 0.5), GREY)
    g.box(PAINT, (0, 1.45, -5.15), (6.0, 0.65, 0.7), None, YELLOW)
    for k in range(10):
        g.box(PAINT, (-2.7 + k * 0.6, 1.45, -5.505), (0.28, 0.64, 0.02), None, DARK if k % 2 else YELLOW)
    for x in (-2.45, -1.8, 1.8, 2.45):
        g.lathe("glass_dark", [(0.0, 0), (0.2, 0.0)], 12, (x, 1.95, -5.2))
        g.tube(PAINT, [(x, 2.05, -4.9), (x, 2.05, -5.25)], 0.2, 12, GREY)
    # Deck over the front wheels with its rails.
    g.box(PAINT, (0, 3.86, -3.75), (6.3, 0.16, 3.3), None, YELLOW)
    g.box(PAINT, (0, 3.7, -3.75), (6.1, 0.18, 0.3), None, DARK)
    rail(g, [(3.1, 3.94, -2.2), (3.1, 3.94, -5.35), (0.3, 3.94, -5.35)])
    rail(g, [(-0.1, 3.94, -5.35), (-3.1, 3.94, -5.35)])
    # Cab on the left.
    cx, cz = -2.0, -3.7
    g.box(PAINT, (cx, 4.3, cz), (1.9, 0.75, 1.9), None, YELLOW)
    g.box("glass_dark", (cx, 5.05, cz), (1.8, 0.8, 1.8))
    for x in (-0.92, 0.92):
        for z in (-0.92, 0.0, 0.92):
            g.box(PAINT, (cx + x, 5.05, cz + z), (0.1, 0.84, 0.1), None, YELLOW)
    g.box(PAINT, (cx, 5.5, cz), (2.1, 0.12, 2.2), None, YELLOW)
    # Control cabinet and exhausts on the right.
    g.box(PAINT, (1.9, 4.55, -3.5), (1.7, 1.2, 1.7), None, DEEP)
    for k in range(6):
        g.box(PAINT, (1.9, 4.15 + k * 0.15, -4.37), (1.4, 0.05, 0.05), None, DARK)
    g.tube("rust_metal", [(0.5, 3.9, -2.6), (0.5, 5.0, -2.6), (0.5, 5.1, -2.45)], 0.13, 8)
    # Stairs across the nose, tanks behind the front wheels.
    for k in range(9):
        g.box(PAINT, (2.2 - k * 0.24, 1.9 + k * 0.23, -5.62), (0.34, 0.05, 0.5), None, GREY)
    for y0 in (0.55,):
        g.tube(PAINT, [(2.4, 1.8 + y0, -5.86), (0.2, 3.9 + y0, -5.86)], 0.035, 5, YELLOW, False)
    for x in (-2.35, 2.35):
        g.tube(PAINT, [(x, 2.0, -0.9), (x, 2.0, 0.9)], 0.72, 16, YELLOW if x < 0 else GREY)
        for z in (-0.5, 0.5):
            g.tube(PAINT, [(x, 2.0, z - 0.05), (x, 2.0, z + 0.05)], 0.75, 16, DARK)
    return g


def tub():
    """The dump body: ribbed, scarred, with a canopy over the cab."""
    g = Geo(4)
    zf, zb = -1.9, 6.0
    # Cross-section half widths and floor heights from front to back.
    rows = [(zf, 3.05, 2.35, 3.05), (1.5, 3.25, 2.5, 3.35), (zb, 3.3, 2.6, 4.35)]
    top = 5.95
    for (z0, wt0, wb0, f0), (z1, wt1, wb1, f1) in zip(rows, rows[1:]):
        for s in (-1, 1):
            out = [v3(s * wb0, f0, z0), v3(s * wb1, f1, z1), v3(s * wt1, top, z1), v3(s * wt0, top, z0)]
            inn = [q - v3(s * 0.14, 0, 0) for q in out]
            a, b = (out[::-1], inn) if s > 0 else (out, inn[::-1])
            g.quad(PAINT, *a, col=YELLOW)
            g.quad("rust_metal", *b, col=lin(196, 150, 96))
        bot = [v3(-wb0, f0, z0), v3(wb0, f0, z0), v3(wb1, f1, z1), v3(-wb1, f1, z1)]
        g.quad(PAINT, *bot, col=DEEP)
        g.quad("rust_metal", *[q + UP * 0.16 for q in bot[::-1]], col=lin(190, 150, 104))
    # Upright ribs and the top rail.
    for z in np.arange(-1.3, 5.9, 0.95):
        wt, wb, f = [np.interp(z, [r[0] for r in rows], [r[k] for r in rows]) for k in (1, 2, 3)]
        for s in (-1, 1):
            a, b = v3(s * (wb + 0.08), f, z), v3(s * (wt + 0.08), top - 0.1, z)
            d = unit(b - a)
            g.box(PAINT, (a + b) / 2, (0.24, np.linalg.norm(b - a), 0.26), np.stack([np.cross(d, v3(0, 0, 1)), d, v3(0, 0, 1)], -1), YELLOW)
        g.box(PAINT, (0, f - 0.12, z), (2 * wb, 0.24, 0.22), None, DEEP)
    for s in (-1, 1):
        for (z0, wt0, _, _), (z1, wt1, _, _) in zip(rows, rows[1:]):
            g.tube(PAINT, [(s * wt0, top, z0), (s * wt1, top, z1)], 0.17, 8, YELLOW)
    # Front wall rising into the canopy.
    g.quad(PAINT, v3(2.35, 3.05, zf), v3(-2.35, 3.05, zf), v3(-3.05, top, zf), v3(3.05, top, zf), None, YELLOW)
    g.quad("rust_metal", v3(-2.35, 3.05, zf + 0.15), v3(2.35, 3.05, zf + 0.15), v3(3.05, top, zf + 0.15), v3(-3.05, top, zf + 0.15), None, lin(196, 150, 96))
    can = [v3(-3.15, top, zf + 0.1), v3(3.15, top, zf + 0.1), v3(3.05, top + 0.36, -5.2), v3(-3.05, top + 0.36, -5.2)]
    g.quad(PAINT, *can, col=YELLOW)
    g.quad(PAINT, *[q - UP * 0.14 for q in can[::-1]], col=DEEP)
    for x in np.linspace(-2.8, 2.8, 7):
        g.box(PAINT, (x, top + 0.25, -3.5), (0.16, 0.14, 3.4), rot((1, 0, 0), 0.105), YELLOW)
    g.box(PAINT, (0, top + 0.32, -5.2), (6.3, 0.26, 0.16), None, YELLOW)
    # Hoists.
    for x in (-1.3, 1.3):
        g.tube(PAINT, [(x, 2.0, -0.6), (x, 3.0, 0.7)], 0.2, 10, GREY)
    return g


def load():
    g = Geo(5)
    r = np.random.default_rng(55)
    for k in range(34):
        s = r.uniform(0.45, 1.05)
        x, z = r.uniform(-2.2, 2.2), r.uniform(-1.0, 4.6)
        y = 4.75 + 1.1 * (1 - (x / 2.8) ** 2) * (1 - ((z - 1.6) / 4.2) ** 2) - s * 0.25
        g.add(pit_rocks.boulder(5000 + k, s * r.uniform(0.75, 1.15, 3), 1, 0.05), (x, y, z), rot((0, 1, 0), r.uniform(0, 6)))
    return g


def make():
    return {"chassis": chassis(), "tub": tub(), "load": load(), "wheel": wheel()}
