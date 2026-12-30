"""The conveyor bridge. `seg` runs from its origin along +Z for SEG metres with its lower
chord at y = 0; the game hangs copies of it end to end. Trestles stand on their origin."""
import numpy as np

import pit_rocks
from geo import Geo, UP, WHITE, lin, rot, unit, v3
from pit_terrain import Sheet, lattice, shade
from pit_line import noise

SEG = 7.736
W, H = 1.35, 2.0
PAINT = "painted_metal"
STEEL = lin(196, 186, 170)
RED = lin(176, 66, 44)
GREY = lin(128, 122, 114)


def beam(g, a, b, t, col=STEEL, mat=PAINT):
    a, b = np.asarray(a, float), np.asarray(b, float)
    d = unit(b - a)
    side = unit(np.cross(d, UP if abs(d[1]) < 0.9 else v3(1, 0, 0)))
    g.box(mat, (a + b) / 2, (t, t, np.linalg.norm(b - a)), np.stack([side, np.cross(d, side), d], -1), col)


def frame(g, z0, z1, panels, bend=None, skip=0.0, seed=3):
    """Two side trusses with cross members, handrails, belt and rollers."""
    r = np.random.default_rng(seed)
    put = bend or (lambda q: q)
    z = np.linspace(z0, z1, panels + 1)
    for sx in (-1, 1):
        x = sx * W
        for k in range(panels):
            for y in (0.0, H):
                beam(g, put(v3(x, y, z[k])), put(v3(x, y, z[k + 1])), 0.15)
            if r.random() >= skip:
                a, b = (0.0, H) if k % 2 else (H, 0.0)
                beam(g, put(v3(x, a, z[k])), put(v3(x, b, z[k + 1])), 0.09)
            # Handrail on a walkway outside.
            for y in (H + 0.55, H + 1.0):
                beam(g, put(v3(x * 1.5, y - 0.9, z[k])), put(v3(x * 1.5, y - 0.9, z[k + 1])), 0.05, RED)
        for k in range(panels + 1):
            beam(g, put(v3(x, 0, z[k])), put(v3(x, H, z[k])), 0.1)
            beam(g, put(v3(x * 1.5, H - 1.0, z[k])), put(v3(x * 1.5, H + 0.12, z[k])), 0.05, RED)
    for k in range(panels + 1):
        for y in (0.0, H - 0.95):
            beam(g, put(v3(-W * 1.5, y, z[k])), put(v3(W * 1.5, y, z[k])), 0.1)
        if k < panels:
            beam(g, put(v3(-W, 0, z[k])), put(v3(W, 0, z[k + 1])), 0.07)
            for s in (-1, 1):
                a, b = put(v3(s * W * 1.27, H - 0.88, z[k])), put(v3(s * W * 1.27, H - 0.88, z[k + 1]))
                beam_flat(g, a, b, 0.62, 0.05, "rust_metal", GREY)


def beam_flat(g, a, b, w, t, mat, col):
    d = unit(b - a)
    side = unit(np.cross(UP, d))
    g.box(mat, (a + b) / 2, (w, t, np.linalg.norm(b - a)), np.stack([side, np.cross(d, side), d], -1), col)


def belt(g, z0, z1, n=6, half=0.95, sag=0.22, y=None):
    y = H + 0.02 if y is None else y
    z = np.linspace(z0, z1, n + 1)
    xs = [(-half, sag), (-half * 0.45, 0.0), (half * 0.45, 0.0), (half, sag)]
    for k in range(n):
        for (xa, ya), (xb, yb) in zip(xs, xs[1:]):
            p = [v3(xa, y + ya, z[k + 1]), v3(xb, y + yb, z[k + 1]), v3(xb, y + yb, z[k]), v3(xa, y + ya, z[k])]
            uv = [(q[0], q[2]) for q in p]
            g.quad("rubber", *p, uv=uv)
            g.quad("rubber", *[q - UP * 0.03 for q in p[::-1]], uv=uv[::-1])
        for x, tilt in ((-0.7, -0.42), (0, 0), (0.7, 0.42)):
            t = rot((0, 0, 1), tilt)
            g.box("rust_metal", v3(x, y - 0.12 + abs(x) * 0.18, z[k] + 0.4), (0.62, 0.12, 0.12), t, GREY)
    for s in (-1, 1):
        beam(g, v3(s * 1.05, y - 0.05, z0), v3(s * 1.05, y - 0.05, z1), 0.12)


def segment():
    g = Geo(41)
    frame(g, 0.0, SEG, 4)
    belt(g, 0.0, SEG)
    return g


def load(seed, count=26):
    g = Geo(seed)
    r = np.random.default_rng(seed)
    for k in range(count):
        s = r.uniform(0.16, 0.42)
        b = pit_rocks.boulder(seed * 50 + k, r.uniform(0.8, 1.2, 3) * s, 1, 0)
        g.add(b, (r.normal(0, 0.28), H + 0.1 + s * 0.55, r.uniform(0.1, SEG - 0.1)), rot((0, 1, 0), r.uniform(0, 6)))
    return g


def torn(seed):
    """Ragged end of a broken truss: bent chords reaching past the break along +Z."""
    g = Geo(seed)
    r = np.random.default_rng(seed)
    for sx in (-1, 1):
        for y in (0.0, H):
            q = v3(sx * W, y, 0)
            d = v3(0, 0, 1)
            for k in range(3):
                d = unit(d + r.normal(0, 0.45, 3) + v3(0, -0.12, 0))
                n = q + d * r.uniform(0.35, 0.8)
                beam(g, q, n, 0.14, STEEL if k == 0 else GREY, PAINT if k == 0 else "rust_metal")
                q = n
        q, d = v3(sx * W * 1.5, H + 0.1, 0), v3(0, 0, 1)
        for k in range(3):
            d = unit(d + r.normal(0, 0.6, 3))
            beam(g, q, q + d * 0.5, 0.05, RED)
            q = q + d * 0.5
    for k in range(4):
        a = v3(r.uniform(-W, W), r.uniform(0, H), 0)
        beam(g, a, a + unit(r.normal(0, 1, 3) + v3(0, -0.4, 1.4)) * r.uniform(0.5, 1.1), 0.07, GREY, "rust_metal")
    return g


def hanging():
    """Belt torn off and trailing from the broken end to the ground."""
    g = Geo(77)
    pts = [v3(0, H + 0.05, 0), v3(0.05, H - 0.15, 0.6), v3(0.15, H - 1.2, 1.05), v3(0.2, 0.2, 1.1), v3(0.1, -1.1, 0.8), v3(0.0, -2.1, 0.95), v3(-0.1, -2.42, 1.8), v3(-0.3, -2.45, 3.0)]
    for a, b in zip(pts, pts[1:]):
        for s0, s1 in ((-0.9, 0), (0, 0.9)):
            q = [a + v3(s0, 0, 0), a + v3(s1, 0, 0), b + v3(s1, 0, 0), b + v3(s0, 0, 0)]
            g.quad("rubber", *q)
            g.quad("rubber", *q[::-1])
    return g


def trestle(height, bend=0.0, seed=5):
    """Four splayed legs. `bend` folds it at mid height and shortens it."""
    g = Geo(seed)

    def at(sx, sz, t):
        w = 1.35 + (1 - t) * height * 0.09
        q = v3(sx * w, t * height, sz * w * 0.8)
        if bend:
            q[1] *= 1 - 0.12 * bend
            q[0] += bend * 1.1 * np.sin(np.pi * t)
            q[2] += bend * 0.5 * np.sin(np.pi * t)
        return q
    n = max(int(round(height / 2.6)), 1)
    m = n * (2 if bend else 1)
    corners = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    for c in corners:
        for k in range(m):
            beam(g, at(*c, k / m), at(*c, (k + 1) / m), 0.2)
        g.box("concrete", at(*c, 0) + v3(0, 0.05, 0), (0.9, 0.5, 0.9))
    for a, b in zip(corners, corners[1:] + corners[:1]):
        for k in range(n):
            beam(g, at(*a, k / n), at(*b, (k + 1) / n), 0.08)
            beam(g, at(*b, k / n), at(*a, (k + 1) / n), 0.08)
            beam(g, at(*a, (k + 1) / n), at(*b, (k + 1) / n), 0.12)
    return g


def head():
    """Feed hopper at the top end, on the bench."""
    g = Geo(9)
    y = 3.4
    for sx in (-1, 1):
        g.quad(PAINT, v3(sx * 1.0, y, 1.2), v3(sx * 1.0, y, -2.2), v3(sx * 2.3, y + 2.2, -3.0), v3(sx * 2.3, y + 2.2, 1.8), None, RED)
        g.quad(PAINT, v3(sx * 2.3, y + 2.2, 1.8), v3(sx * 2.3, y + 2.2, -3.0), v3(sx * 1.0, y, -2.2), v3(sx * 1.0, y, 1.2), None, RED)
        for z in (-3.0, 1.8):
            beam(g, v3(sx * 2.4, -0.6, z), v3(sx * 2.4, y + 2.3, z), 0.24)
        beam(g, v3(sx * 2.4, y + 2.2, -3.1), v3(sx * 2.4, y + 2.2, 1.9), 0.2)
        beam(g, v3(sx * 2.4, 0, -3.0), v3(sx * 2.4, y + 2.0, 1.8), 0.12)
    for z, s in ((-3.0, -1), (1.8, 1)):
        w = [v3(-1.0, y, z * 0.7), v3(1.0, y, z * 0.7), v3(2.3, y + 2.2, z), v3(-2.3, y + 2.2, z)]
        g.quad(PAINT, *w, col=RED)
        g.quad(PAINT, *w[::-1], col=RED)
        beam(g, v3(-2.4, y + 2.2, z), v3(2.4, y + 2.2, z), 0.2)
    g.box(PAINT, (2.6, 2.6, 0.6), (1.1, 0.9, 1.5), None, GREY)
    r = np.random.default_rng(4)
    for k in range(26):
        s = r.uniform(0.3, 0.6)
        g.add(pit_rocks.boulder(4000 + k, np.ones(3) * s, 1, 0), (r.uniform(-1.5, 1.5), y + 1.7 + r.uniform(0, 0.8), r.uniform(-2.2, 1.0)))
    return g


def heap():
    """The spoil heap it feeds: a cone, 9 m across the foot each way."""
    n, m = 13, 40
    rad = np.linspace(0, 9.6, n)[:, None]
    a = np.arange(m)[None, :] / m * 2 * np.pi
    x, z = rad * np.cos(a), rad * np.sin(a)
    y = 5.3 * np.maximum(1 - rad / 9.0, -0.06)
    y = y * (1 + 0.18 * noise(x / 3, z / 3, 0, 3, 3)) + 0.18 * noise(x, z, 0, 5, 2)
    near = np.clip(0.55 + 0.4 * noise(x / 2, z / 2, 0, 8, 2), 0, 1)
    return Sheet(np.stack([x, y, z], -1).reshape(-1, 3), np.stack([x, z], -1).reshape(-1, 2), lattice(n, m, wrap=True, flip=True),
                 "pit_ground", shade(x, z, near).reshape(-1, 4))


def make():
    out = {"seg": segment(), "torn_a": torn(12), "torn_b": torn(18), "hanging": hanging(), "head": head(), "heap": heap()}
    for k in range(3):
        out["load_%d" % k] = load(60 + k)
    out["trestle_a"] = trestle(13.9)
    out["trestle_b"] = trestle(9.63)
    out["trestle_b_bent"] = trestle(9.63, 1.5)
    out["trestle_c"] = trestle(5.4)
    return out
