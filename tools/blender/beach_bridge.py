"""The ship's bridge block that slides off the deck. Origin at the middle of its foot, bow
toward +X, 20 m long, 13 m across, 16 m to the wheelhouse roof."""
import copy

import numpy as np
from beach_ship import rail
from geo import Geo, UP, WHITE, lin, rot, unit, v3

W = "ship_white"
RUST = "ship_rust"
GLASS = "glass_dark"
ORANGE = lin(226, 92, 30)
DARK = (0.06, 0.055, 0.05, 1)
# x from, x to, half width, foot, head
TIERS = [(-10.0, 10.0, 6.5, 0.0, 2.9), (-10.0, 9.0, 6.2, 2.9, 5.8), (-9.0, 8.2, 5.6, 5.8, 8.7), (-5.5, 7.4, 5.0, 8.7, 11.6),
         (-1.5, 6.8, 4.6, 11.6, 14.6)]


def port(g, at, n):
    """Porthole: a dark pane in a rust-streaked ring."""
    at, n = v3(*at), v3(*n)
    s = unit(np.cross(UP, n)) if abs(n[1]) < 0.9 else v3(1, 0, 0)
    u = np.cross(n, s)
    k = 12
    ring = [np.cos(a) * s + np.sin(a) * u for a in np.arange(k) / k * 2 * np.pi]
    for i in range(k):
        a, b = ring[i], ring[(i + 1) % k]
        g.tri(GLASS, [at + n * 0.03, at + a * 0.24 + n * 0.03, at + b * 0.24 + n * 0.03], [(0, 0), (0.2, 0), (0.2, 0.2)], (0.5, 0.5, 0.5, 1))
        g.quad(RUST, at + a * 0.24 + n * 0.03, at + a * 0.33 + n * 0.05, at + b * 0.33 + n * 0.05, at + b * 0.24 + n * 0.03)
        g.quad(RUST, at + a * 0.33 + n * 0.05, at + a * 0.34, at + b * 0.34, at + b * 0.33 + n * 0.05)
    # Rust weeping down from it.
    p = at - u * 0.3 + n * 0.012
    g.quad(RUST, p - s * 0.16 - u * 1.1, p + s * 0.1 - u * 1.1, p + s * 0.2, p - s * 0.2, None, (0.9, 0.75, 0.65, 0.9))


def window(g, at, n, w, h):
    at, n = v3(*at), v3(*n)
    s = np.cross(UP, n)
    q = [at + n * 0.02 + s * x * w / 2 + UP * y * h / 2 for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    g.quad(GLASS, *q, col=(0.6, 0.6, 0.6, 1))
    for x in (-1, 1):
        g.box(W, at + s * x * (w / 2 + 0.05), tuple(np.abs(s) * 0.1 + np.abs(n) * 0.12 + UP * (h + 0.2)))
    for y in (-1, 1):
        g.box(W, at + UP * y * (h / 2 + 0.05), tuple(np.abs(s) * (w + 0.2) + np.abs(n) * 0.14 + UP * 0.1))


def panel(g, a, b, c, d, cols, rows, dish=0.05):
    """Plated wall between four corners, dished a little."""
    r = g.r
    a, b, c, d = v3(*a), v3(*b), v3(*c), v3(*d)
    n = unit(np.cross(b - a, d - a))
    pts = [[(a + (b - a) * i / cols) * (1 - j / rows) + (d + (c - d) * i / cols) * (j / rows)
            - n * (dish * (i % 2) * (0 < j < rows) + abs(r.normal(0, 0.02)) * (0 < i < cols and 0 < j < rows)) for i in range(cols + 1)] for j in range(rows + 1)]
    u, v = unit(b - a), unit(d - a)
    for j in range(rows):
        for i in range(cols):
            q = [pts[j][i], pts[j][i + 1], pts[j + 1][i + 1], pts[j + 1][i]]
            low = 0.7 if j == 0 else 0.95
            g.quad(W, *q, uv=[(p.dot(u), -p.dot(v)) for p in q], col=[(1, 1, 1, low), (1, 1, 1, low), (1, 1, 1, 1), (1, 1, 1, 1)])


def door(g, at, n):
    at, n = v3(*at), v3(*n)
    s = np.cross(UP, n)
    size = lambda w, h, t: tuple(np.abs(s) * w + UP * h + np.abs(n) * t)
    g.box(RUST, at + UP * 1.05, size(0.95, 1.95, 0.08))
    g.box("ship_deck", at + UP * 1.05 + n * 0.05, size(0.78, 1.78, 0.06), None, (0.8, 0.8, 0.8, 1))
    g.box(RUST, at + UP * 1.05 + n * 0.1 + s * 0.25, size(0.05, 0.3, 0.05), None, DARK)


def funnel(g):
    base = v3(-6.6, 8.7, 0)
    k = 20
    prof = [(0.0, 1.0), (2.6, 0.98), (3.8, 0.97), (4.6, 0.96), (6.4, 0.94)]
    mats = ["ship_red", W, "ship_red", "ship_black"]

    def ring(y, s):
        return [base + v3(np.cos(a) * 2.5 * s - y * 0.08, y, np.sin(a) * 1.7 * s) for a in np.arange(k + 1) / k * 2 * np.pi]
    for (y0, s0), (y1, s1), m in zip(prof, prof[1:], mats):
        a, b = ring(y0, s0), ring(y1, s1)
        for i in range(k):
            nr = [unit((p - base) * v3(1, 0, 1.8)) for p in (a[i + 1], a[i], b[i], b[i + 1])]
            g.quad(m, a[i + 1], a[i], b[i], b[i + 1], [(q * 0.6, -y) for q, y in ((i + 1, y0), (i, y0), (i, y1), (i + 1, y1))], WHITE, nr)
    top = ring(6.2, 0.9)
    for i in range(k):
        g.tri(RUST, [base + v3(-0.5, 6.0, 0), top[i + 1], top[i]], [(0, 0), (1, 0), (0, 1)], (0.08, 0.07, 0.07, 1))
    for z in (-0.6, 0.5):
        g.tube(RUST, [base + v3(-0.4, 5.6, z), base + v3(-0.55, 7.4, z)], 0.32, 9, (0.4, 0.36, 0.34, 1))
    g.box(W, base + v3(0, -0.1, 0), (6.2, 0.3, 4.6))


def lifeboat(g, z):
    s = np.sign(z)
    c = v3(-3.0, 5.0, z)
    k = 12
    xs = np.linspace(-2.9, 2.9, k + 1)

    def sec(x):
        w = 1.05 * (1 - abs(x / 3.0) ** 3.2)
        return [c + v3(x, y * (0.6 + 0.4 * w / 1.05), zz * w) for y, zz in ((-0.95, 0), (-0.7, 0.6), (0.0, 1.0), (0.5, 0.75), (0.85, 0), (0.5, -0.75), (0.0, -1.0), (-0.7, -0.6))]
    for a, b in zip(xs, xs[1:]):
        p, q = sec(a), sec(b)
        for i in range(8):
            j = (i + 1) % 8
            mid = c + v3((a + b) / 2, 0, 0)
            f = [p[i], q[i], q[j], p[j]]
            if np.dot(np.cross(f[1] - f[0], f[3] - f[0]), (f[0] + f[2]) / 2 - mid) < 0:
                f = f[::-1]
            g.quad("painted_metal", *f, col=ORANGE if i not in (0, 7) else lin(230, 224, 210))
    for x in (-2.2, 2.2):
        g.tube(RUST, [c + v3(x, -2.0, -s * 0.9), c + v3(x, 1.0, -s * 1.1), c + v3(x, 1.7, -s * 0.3), c + v3(x, 1.4, 0)], 0.1, 6, WHITE, False)


def standing():
    g = Geo(31)
    for i, (x0, x1, w, y0, y1) in enumerate(TIERS):
        n = int((x1 - x0) / 1.6)
        m = int(w * 2 / 1.6)
        panel(g, (x0, y0, w), (x1, y0, w), (x1, y1, w), (x0, y1, w), n, 3)
        panel(g, (x1, y0, -w), (x0, y0, -w), (x0, y1, -w), (x1, y1, -w), n, 3)
        panel(g, (x1, y0, w), (x1, y0, -w), (x1, y1, -w), (x1, y1, w), m, 3)
        panel(g, (x0, y0, -w), (x0, y0, w), (x0, y1, w), (x0, y1, -w), m, 3)
        over = 0.75 if i < 4 else 0.35
        wing = 2.0 if i == 3 else 0.0
        g.box("ship_deck" if i < 4 else W, ((x0 + x1) / 2, y1 + 0.06, 0), (x1 - x0 + over * 1.2, 0.14, 2 * (w + over)), None, (0.95, 0.95, 0.95, 0.9))
        g.box(W, ((x0 + x1) / 2, y1 - 0.06, 0), (x1 - x0 + over * 1.2 + 0.1, 0.2, 2 * (w + over) + 0.1), None, (0.95, 0.95, 0.95, 0.8), "tb")
        if wing:
            g.box("ship_deck", (5.2, y1 + 0.06, 0), (3.2, 0.14, 2 * (w + over + wing)))
            for s in (-1, 1):
                z = s * (w + over + wing)
                g.box(W, (5.2, y1 + 0.7, z), (3.2, 1.15, 0.08))
                for x in (3.6, 6.8):
                    g.box(W, (x, y1 + 0.7, s * (w + over + wing / 2)), (0.08, 1.15, wing))
                g.tube(W, [(5.2, y1, z - s * 0.2), (5.2, y1 - 2.2, s * (w + 0.1))], 0.09, 5, WHITE, False)
        # Rail round the terrace.
        if i < 4:
            nx0, nx1, nw = x0 - 0.45, x1 + 0.45, w + over - 0.12
            for s in (-1, 1):
                k = int((nx1 - nx0) / 1.7)
                rail(g, [v3(x, y1 + 0.12, s * nw) for x in np.linspace(nx0, nx1 if not wing else 3.4, k + 1)], 0.06)
            rail(g, [v3(nx0, y1 + 0.12, z) for z in np.linspace(-nw, nw, 7)], 0.06)
        if i < 4:
            for s in (-1, 1):
                for x in np.arange(x0 + 1.6, x1 - 1.0, 2.4 if i else 2.8):
                    if i == 0 and abs(x - 1.9) < 1.3 or (i == 1 and abs(x + 3) < 3.4):
                        continue
                    port(g, (x, y0 + 1.75, s * w), (0, 0, s))
            for z in np.arange(-w + 1.4, w - 0.8, 2.2):
                port(g, (x1, y0 + 1.75, z), (1, 0, 0))
                port(g, (x0, y0 + 1.75, z), (-1, 0, 0))
            for s in (-1, 1):
                door(g, (1.9 if i == 0 else x1 - 1.4, y0 + 0.05, s * w), (0, 0, s))
    # Wheelhouse windows all the way round.
    x0, x1, w, y0, y1 = TIERS[4]
    for z in np.linspace(-w + 0.8, w - 0.8, 7):
        window(g, (x1, y0 + 1.75, z), (1, 0, 0), 1.0, 1.05)
    for s in (-1, 1):
        for x in np.linspace(x0 + 1.0, x1 - 0.8, 6):
            window(g, (x, y0 + 1.75, s * w), (0, 0, s), 0.98, 1.05)
    # Ladders between the decks.
    for i in range(4):
        y0, y1 = TIERS[i][3], TIERS[i][4]
        z = TIERS[i][2] + 0.6
        a, b = v3(5.4 - i * 0.6, y0 + 0.1, z), v3(3.2 - i * 0.6, y1, z)
        for d in (-0.35, 0.35):
            g.tube(W, [a + v3(0, 0, d), b + v3(0, 0, d)], 0.05, 4, WHITE, False)
        for t in np.linspace(0.08, 0.95, 9):
            g.box(RUST, a + (b - a) * t, (0.24, 0.03, 0.7))
    # Mast, radar, aerials.
    top = 14.75
    g.tube(W, [(1.5, top, 0), (1.2, top + 5.2, 0)], [0.24, 0.1], 8)
    for z in (-1, 1):
        g.tube(W, [(-0.6, top, z * 1.2), (1.3, top + 3.6, 0)], 0.07, 5, WHITE, False)
    for y, l in ((3.2, 3.6), (4.4, 2.2)):
        g.box(W, (1.3, top + y, 0), (0.12, 0.12, l))
    g.box(W, (1.9, top + 2.3, 0), (0.5, 0.25, 0.5))
    g.box("ship_red", (1.9, top + 2.55, 0), (0.25, 0.3, 2.6), rot(UP, 0.5))
    for x, z in ((5.6, 3.6), (4.8, -3.4)):
        g.tube(RUST, [(x, top, z), (x, top + 3.0, z)], 0.025, 4)
    g.lathe(W, [(0.5, 0), (0.5, 0.5), (0.3, 0.85), (0, 0.95)], 10, (-0.4, top, 2.8))
    funnel(g)
    lifeboat(g, 8.0)
    lifeboat(g, -8.0)
    return g


def torn_foot(g):
    """Underside: rooms cut through, bulkheads and bent stiffeners."""
    r = np.random.default_rng(33)
    x0, x1, w = TIERS[0][:3]
    g.quad(RUST, v3(x0, 0.7, -w), v3(x1, 0.7, -w), v3(x1, 0.7, w), v3(x0, 0.7, w), None, (0.16, 0.13, 0.12, 1))
    for x in np.linspace(x0, x1, 8):
        g.box(RUST, (x, 0.25, 0), (0.08, 1.0, 2 * w), None, (0.5, 0.42, 0.38, 0.8), "t")
    for z in (-2.2, 2.2):
        g.box(RUST, (0, 0.3, z), (x1 - x0, 0.9, 0.08), None, (0.5, 0.42, 0.38, 0.8), "t")
    for _ in range(46):
        x, z = r.uniform(x0, x1), r.choice([-w, w, -2.2, 2.2]) if r.random() < 0.6 else r.uniform(-w, w)
        a = v3(x, 0.1, z)
        b = a - UP * r.uniform(0.3, 1.1) + v3(r.normal(0, 0.3), 0, r.normal(0, 0.3))
        g.tube(RUST, [a + UP * 0.4, a, b, b + v3(r.normal(0, 0.3), -0.1, r.normal(0, 0.3))], 0.035, 4, WHITE, False)


def bent(src):
    """The same block after the drop: its lower flank crushed flat, floors out of line."""
    g = copy.deepcopy(src)
    torn_foot(g)

    def move(p):
        x, y, z = p
        # +Z lands underneath. Everything past 4 m is pressed up against what is above it.
        if z > 3.6:
            z = 3.6 + (z - 3.6) * (0.42 + 0.10 * np.sin(x * 0.9 + y * 0.7))
        z += 0.35 * np.sin(y * 0.33 + 0.5) + 0.12 * np.sin(x * 0.8 + y * 0.5)
        x += 0.55 * np.sin(y * 0.24) + 0.18 * np.sin(y * 1.3 + z * 0.4)
        y += 0.16 * np.sin(x * 0.7 + z * 0.5)
        if y > 14.9:
            z += (y - 14.9) * 0.55
            x += (y - 14.9) * 0.3
        return v3(x, y, z)
    for tri in g.p:
        for i in range(3):
            tri[i] = move(tri[i])
    for k, tri in enumerate(g.p):
        f = np.cross(tri[1] - tri[0], tri[2] - tri[0])
        if np.linalg.norm(f) > 1e-10:
            n = unit(f)
            g.n[k] = [unit(np.asarray(m) * 0.5 + n) if np.dot(m, n) > 0 else n for m in g.n[k]]
    return g


def make():
    whole = standing()
    return {"bridge": whole, "bridge_bent": bent(whole)}
