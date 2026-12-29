"""Yellow crawler crane. Faces -Z. Nodes: crawler, house (turns on it), boom (its foot is
the node origin and it reaches along -Z, so tilt it), ball (origin at its centre)."""
import numpy as np
from geo import Geo, UP, WHITE, lin, rot, unit, v3

PAINT = "painted_metal"
YELLOW = lin(232, 164, 36)
DARK = lin(58, 56, 54)
BOOM = 25.0


def strut(g, a, b, t, col=YELLOW, seg=5):
    g.tube(PAINT, [a, b], t, seg, col, False)


def crawler():
    g = Geo(1)
    for sx in (-1, 1):
        x = sx * 1.75
        path = []
        for a in np.linspace(np.pi / 2, 3 * np.pi / 2, 7):
            path.append((2.35 * -1 + np.cos(a) * 0.55, 0.62 + np.sin(a) * 0.55))
        for a in np.linspace(-np.pi / 2, np.pi / 2, 7):
            path.append((2.35 + np.cos(a) * 0.55, 0.62 + np.sin(a) * 0.55))
        path.append(path[0])
        # Track shoes laid along the loop.
        ln = np.cumsum([0] + [np.hypot(q[0] - p[0], q[1] - p[1]) for p, q in zip(path, path[1:])])
        for s in np.arange(0, ln[-1], 0.29):
            z = np.interp(s, ln, [p[0] for p in path])
            y = np.interp(s, ln, [p[1] for p in path])
            z2 = np.interp((s + 0.05) % ln[-1], ln, [p[0] for p in path])
            y2 = np.interp((s + 0.05) % ln[-1], ln, [p[1] for p in path])
            t = rot((1, 0, 0), -np.arctan2(y2 - y, z2 - z))
            g.box("rust_metal", (x, y, z), (0.82, 0.09, 0.26), t, lin(120, 112, 106))
            g.box("rust_metal", v3(x, y, z) + t @ v3(0, 0.06 if y > 0.62 else -0.06, 0), (0.82, 0.06, 0.06), t, lin(120, 112, 106))
        g.box(PAINT, (x, 0.62, 0), (0.6, 0.55, 4.2), None, DARK)
        for z in np.linspace(-1.7, 1.7, 6):
            g.lathe(PAINT, [(0.0, -0.36), (0.27, -0.36), (0.27, 0.36), (0.0, 0.36)], 12, (0, 0, 0), DARK, False)
            for k in range(1, 12 * 3 * 2 + 1):
                g.p[-k] = [rot((0, 0, 1), np.pi / 2) @ q + v3(x, 0.36, z) for q in g.p[-k]]
                g.n[-k] = [rot((0, 0, 1), np.pi / 2) @ q for q in g.n[-k]]
    g.box(PAINT, (0, 0.8, 0), (3.0, 0.5, 2.0), None, YELLOW)
    g.lathe(PAINT, [(1.1, 1.0), (1.1, 1.35), (0, 1.35)], 20, (0, 0, 0), DARK, False)
    return g


def house():
    g = Geo(2)
    g.box(PAINT, (0, 1.5, 0.4), (3.0, 0.3, 5.0), None, DARK)
    g.box(PAINT, (0.25, 2.55, 1.2), (2.5, 1.8, 3.2), None, YELLOW)
    g.box(PAINT, (0.25, 3.5, 1.2), (2.3, 0.12, 3.0), None, YELLOW)
    for k in range(7):
        g.box(PAINT, (1.51, 2.1 + k * 0.17, 1.6), (0.03, 0.05, 1.7), None, DARK, "l")
        g.box(PAINT, (-1.01, 2.1 + k * 0.17, 1.8), (0.03, 0.05, 1.5), None, DARK, "r")
    g.box(PAINT, (0, 2.3, 3.15), (2.9, 1.5, 0.75), None, DARK)
    g.box(PAINT, (0, 2.3, 3.54), (2.5, 0.16, 0.04), None, YELLOW)
    # Cab, front left.
    g.box(PAINT, (-1.05, 2.0, -1.25), (1.15, 0.75, 1.7), None, YELLOW)
    g.box("glass_dark", (-1.05, 2.8, -1.25), (1.08, 0.9, 1.6))
    g.box(PAINT, (-1.05, 3.3, -1.25), (1.22, 0.12, 1.8), None, YELLOW)
    for x in (-1.6, -0.5):
        for z in (-2.06, -1.25, -0.44):
            g.box(PAINT, (x, 2.8, z), (0.08, 0.95, 0.08), None, YELLOW)
    g.tube("rust_metal", [(0.9, 3.5, 2.2), (0.9, 4.1, 2.2), (0.9, 4.25, 2.4)], 0.08, 7)
    # A-frame that holds the boom stays.
    for x in (-0.55, 0.95):
        strut(g, v3(x, 3.4, 2.4), v3(x * 0.6 + 0.08, 5.3, 1.7), 0.07)
        strut(g, v3(x, 3.4, 0.2), v3(x * 0.6 + 0.08, 5.3, 1.7), 0.07)
    strut(g, v3(-0.35, 5.3, 1.7), v3(0.75, 5.3, 1.7), 0.09)
    return g


def boom():
    g = Geo(3)
    n = 20
    zs = np.linspace(0, -BOOM, n + 1)

    def half(z):
        t = -z / BOOM
        return np.interp(t, [0, 0.16, 0.8, 1], [0.32, 0.72, 0.62, 0.24]), np.interp(t, [0, 0.16, 0.8, 1], [0.16, 0.72, 0.62, 0.2])

    def node(k, sx, sy):
        w, h = half(zs[k])
        return v3(sx * w, sy * h, zs[k])

    for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        for k in range(n):
            strut(g, node(k, sx, sy), node(k + 1, sx, sy), 0.06, seg=6)
    faces = [((-1, -1), (1, -1)), ((1, -1), (1, 1)), ((1, 1), (-1, 1)), ((-1, 1), (-1, -1))]
    for f, (a, b) in enumerate(faces):
        for k in range(n):
            p, q = (a, b) if (k + f) % 2 else (b, a)
            strut(g, node(k, *p), node(k + 1, *q), 0.032, seg=4)
            if k % 4 == 0:
                strut(g, node(k, *a), node(k, *b), 0.032, seg=4)
    g.box(PAINT, (0, 0, 0.0), (0.9, 0.3, 0.35), None, DARK)
    t = rot((0, 0, 1), np.pi / 2)
    wheel = Geo(4)
    wheel.lathe("rust_metal", [(0.0, -0.09), (0.36, -0.09), (0.3, 0.0), (0.36, 0.09), (0.0, 0.09)], 16, (0, 0, 0), WHITE, False)
    g.add(wheel, (0, -0.05, -BOOM - 0.1), t)
    for x in (-0.16, 0.16):
        g.box(PAINT, (x, 0, -BOOM), (0.05, 0.5, 0.9), None, YELLOW)
    return g


def ball():
    g = Geo(5)
    r = np.random.default_rng(6)
    prof = [(1.05 * np.cos(a), 1.05 * np.sin(a)) for a in np.linspace(-np.pi / 2, np.pi / 2, 15)]
    g.lathe("rust_metal", prof, 24, (0, 0, 0), lin(150, 138, 132))
    dents = [(unit(r.normal(0, 1, 3)), r.uniform(0.2, 0.42)) for _ in range(16)]
    for i, p in enumerate(g.p):
        for j, q in enumerate(p):
            for d, s in dents:
                a = np.linalg.norm(unit(q) - d)
                if a < s:
                    g.p[i][j] = g.p[i][j] * (1 - 0.07 * (1 - (a / s) ** 2))
    g.lathe("rust_metal", [(0.24, 0.98), (0.24, 1.2), (0.1, 1.28), (0.1, 1.7), (0.0, 1.7)], 12, (0, 0, 0), WHITE, False)
    return g


def make():
    cable = Geo(7)
    cable.tube("painted_metal", [(0, 0, 0), (0, 1, 0)], 0.03, 5, lin(40, 38, 38), False)
    return {"crawler": crawler(), "house": house(), "boom": boom(), "ball": ball(), "cable": cable}
