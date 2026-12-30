"""Everything built in the valley: the dam and the bay that bursts, pylon, turbine hall,
rafts, gatehouse, parapets, guard rail and the signs that drop."""
import bpy  # noqa: F401  (first: it brings bmesh)
import numpy as np

import town_props
from dam_line import LAKE, TOP
from deck_parts import CONC, PAINT, RAW, RUST, jagged, lump, rebar
from geo import Geo, UP, WHITE, lin, rot, unit, v3
from town_buildings import Side, reveal, sash, trim_opening, wall

AXIS = -24.5  # the dam's middle line
HALF = 8.0  # half its thickness at the top
ENDS = 60.0
NOTCH = 5.0  # half the bay that goes
SUNK = 15.0  # past it the crest has settled as far as this
SILL = 8.2
DECK = TOP - 0.04
MID_S = 56.0  # the lap's distance at x = 0
BLUE = lin(86, 120, 138)
GALV = lin(168, 172, 170)
WHITEWASH = lin(214, 212, 204)
PINE = [lin(196, 158, 116), lin(176, 138, 98), lin(208, 172, 130), lin(160, 126, 92)]


def tone(c, k):
    return (c[0] * k, c[1] * k, c[2] * k, c[3])


def soiled(c, a):
    return (c[0], c[1], c[2], a)


def face_z(y):
    return AXIS + HALF + (11.2 - y) * 0.11


# The dam


def dam_wall():
    """The wall, and the top of it apart: rain leaves no streaks on that."""
    g, top = Geo(3), Geo(5)
    r = np.random.default_rng(3)
    lifts = list(np.arange(-3.2, 8.2, 2.28)) + [SILL, 11.2]
    xs = list(np.arange(-ENDS, -NOTCH, 2.5)) + [-NOTCH, 0.0, NOTCH] + list(np.arange(NOTCH + 2.5, ENDS + 0.1, 2.5))
    top_dirt = {x: r.uniform(0.15, 0.6) for x in xs}
    for x0, x1 in zip(xs, xs[1:]):
        for y0, y1 in zip(lifts, lifts[1:]):
            if y0 >= SILL - 0.01 and abs((x0 + x1) / 2) < NOTCH:
                continue
            seam = y1 - 0.05
            for a, b, dark in ((y0, seam, 0.0), (seam, y1, 0.42)):
                fade = [np.clip((y + 3.0) / 14.0, 0, 1) ** 1.6 for y in (a, b)]
                foot = [0.55 * np.clip(1 - (y + 1.4) / 3.2, 0, 1) for y in (a, b)]
                cols = [soiled(WHITE, 1 - np.clip(dark + top_dirt[x] * fade[k] + foot[k], 0, 0.9)) for x, k in ((x0, 0), (x1, 0), (x1, 1), (x0, 1))]
                q = [v3(x0, a, face_z(a)), v3(x1, a, face_z(a)), v3(x1, b, face_z(b)), v3(x0, b, face_z(b))]
                g.quad(CONC, *q, uv=[(p[0], -p[1]) for p in q], col=cols)
        # Upstream: only what stands over the lake.
        low = 6.0
        high = SILL if abs((x0 + x1) / 2) < NOTCH else DECK
        z = AXIS - HALF
        q = [v3(x1, low, z), v3(x0, low, z), v3(x0, high, z), v3(x1, high, z)]
        g.quad(CONC, *q, uv=[(-p[0], -p[1]) for p in q], col=[soiled(WHITE, 0.35)] * 2 + [soiled(WHITE, 0.8)] * 2)
        if x1 <= -NOTCH or x0 >= SUNK:
            for z0, z1 in ((AXIS - HALF, AXIS), (AXIS, AXIS + HALF + 0.5)):
                q = [v3(x0, DECK, z1), v3(x1, DECK, z1), v3(x1, DECK, z0), v3(x0, DECK, z0)]
                top.quad(CONC, *q, uv=[(p[0], p[2]) for p in q], col=soiled(tone(WHITE, 0.92), 0.85))
    for x0, x1 in ((-ENDS, -NOTCH), (NOTCH, ENDS)):
        n = int(round((x1 - x0) / 5.0))
        for k in range(n):
            a, b = x0 + (x1 - x0) * k / n, x0 + (x1 - x0) * (k + 1) / n
            g.box(CONC, ((a + b) / 2, 11.45, AXIS + HALF + 0.12), (b - a - 0.03, 0.96, 0.76), None, soiled(lin(232, 228, 220), r.uniform(0.6, 0.95)), "k", 1)
    for side in (-1, 1):
        for x in (8.6, 19.6, 30.6, 41.6, 52.6):
            _buttress(g, side * x, r)
        # The broken cheek of the bay, and the sill it stands on.
        x = side * NOTCH
        rim = DECK if side < 0 else DECK - 1.1
        q = [v3(x, SILL, AXIS + HALF + 0.2), v3(x, SILL, AXIS - HALF), v3(x, rim, AXIS - HALF), v3(x, rim, AXIS + HALF + 0.2)]
        g.quad(CONC, *(q if side < 0 else q[::-1]), col=soiled(RAW, 0.7))
    q = [v3(-NOTCH, SILL, face_z(SILL)), v3(NOTCH, SILL, face_z(SILL)), v3(NOTCH, SILL, AXIS - HALF), v3(-NOTCH, SILL, AXIS - HALF)]
    g.quad(CONC, *q, col=soiled(WHITE, 0.4))
    return {"wall": g, "deck": top}


def _buttress(g, x, r):
    w = 0.75
    ys = [-3.2, 1.0, 5.0, 9.0, 11.0]
    out = [2.7, 2.1, 1.55, 1.0, 0.75]
    d = r.uniform(0.3, 0.7)
    for (ya, oa), (yb, ob) in zip(zip(ys, out), zip(ys[1:], out[1:])):
        za, zb = face_z(ya) + oa, face_z(yb) + ob
        fa, fb = [1 - d * np.clip((y + 3) / 14, 0, 1) for y in (ya, yb)]
        cols = [soiled(WHITE, fa)] * 2 + [soiled(WHITE, fb)] * 2
        g.quad(CONC, (x - w, ya, za), (x + w, ya, za), (x + w, yb, zb), (x - w, yb, zb), None, cols)
        for s in (-1, 1):
            q = [v3(x + s * w, ya, za), v3(x + s * w, ya, face_z(ya) - 0.2), v3(x + s * w, yb, face_z(yb) - 0.2), v3(x + s * w, yb, zb)]
            uv = [(p[2], -p[1]) for p in q]
            c2 = [cols[0], cols[0], cols[2], cols[2]]
            g.quad(CONC, *(q if s > 0 else q[::-1]), uv=uv if s > 0 else uv[::-1], col=c2 if s > 0 else c2[::-1])


def outlet():
    """Where the river leaves: a squat block with a dark arch."""
    g = Geo(4)
    z0, z1 = -16.5, -9.6
    for s in (-1, 1):
        g.box(CONC, (s * 4.6, -0.9, (z0 + z1) / 2), (1.5, 6.2, z1 - z0), None, soiled(WHITE, 0.62), "b")
    g.box(CONC, (0, 1.35, (z0 + z1) / 2), (10.9, 1.8, z1 - z0 + 0.3), None, soiled(lin(228, 224, 214), 0.75))
    g.box("rust_metal", (0, 0.2, z1 - 0.5), (7.8, 0.35, 0.3), None, lin(120, 84, 66))
    for k in range(9):
        g.box("rust_metal", (-3.6 + k * 0.9, -1.4, z1 - 0.55), (0.07, 3.4, 0.07), None, lin(110, 80, 64))
    g.quad("glass_dark", (-3.9, -4, z1 - 1.6), (3.9, -4, z1 - 1.6), (3.9, 0.5, z1 - 1.6), (-3.9, 0.5, z1 - 1.6), None, (0.1, 0.1, 0.1, 1))
    return g


def dam():
    return dam_wall() | {"outlet": outlet()}


# The bay that bursts


def _wobbly(r, a, b, n, amp):
    a, b = np.asarray(a, float), np.asarray(b, float)
    side = v3(-(b - a)[2], 0, (b - a)[0]) / np.linalg.norm(b - a)
    pts = [a + (b - a) * k / n + side * (r.normal(0, amp) if 0 < k < n else 0) for k in range(n + 1)]
    return pts


def deck_chunk(i, j, r):
    """A piece of the crest road, asphalt and all, about its own middle."""
    g = Geo(40 + i * 7 + j)
    xs = np.linspace(-NOTCH, NOTCH, 5)
    zs = [AXIS - HALF, AXIS - 5.6, AXIS, AXIS + 5.6, AXIS + HALF + 0.5]
    x0, x1, z0, z1 = xs[i], xs[i + 1], zs[j], zs[j + 1]
    mid = v3((x0 + x1) / 2, TOP - 0.55, (z0 + z1) / 2)
    ring = _wobbly(r, (x0, 0, z1), (x1, 0, z1), 4, 0.0 if j == 3 else 0.14)[:-1]
    ring += _wobbly(r, (x1, 0, z1), (x1, 0, z0), 6, 0.16 if i < 3 else 0.0)[:-1]
    ring += _wobbly(r, (x1, 0, z0), (x0, 0, z0), 4, 0.0 if j == 0 else 0.14)[:-1]
    ring += _wobbly(r, (x0, 0, z0), (x0, 0, z1), 6, 0.16 if i > 0 else 0.0)[:-1]
    top = [p + UP * TOP - mid for p in ring]
    low = [v3(p[0] * 0.94, -0.55 + r.uniform(-0.05, 0.25), p[2] * 0.95) for p in top]
    road = 0 < j < 3
    c = v3(0, top[0][1], 0)
    for k in range(len(top)):
        a, b = top[k], top[(k + 1) % len(top)]
        la, lb = low[k], low[(k + 1) % len(top)]

        def uv(p):
            w = p + mid
            return (w[2] - AXIS, MID_S + w[0]) if road else (w[0], w[2])

        g.tri("asphalt" if road else CONC, [c, a, b], [uv(c), uv(a), uv(b)], WHITE if road else soiled(tone(WHITE, 0.92), 0.8))
        g.quad(CONC, la, lb, b, a, None, RAW)
        g.tri(CONC, [v3(0, -0.5, 0), lb, la], [(0, 0), (1, 0), (0, 1)], soiled(WHITE, 0.6))
        if k % 2:
            m = (a + b + la + lb) / 4
            rebar(g, r, m * 0.96, unit(m * v3(1, 0, 1)), r.uniform(0.4, 1.0), 0.3)
    return g, tuple(mid)


def sluice():
    """One steel gate, 3 by 3 m, ribbed; its middle is the origin and it faces +Z."""
    g = Geo(60)
    g.box(PAINT, (0, 0, 0), (3.0, 3.0, 0.12), None, BLUE)
    for y in (-1.4, -0.5, 0.5, 1.4):
        g.box(PAINT, (0, y, 0.17), (3.0, 0.14, 0.24), None, tone(BLUE, 0.85))
    for x in (-1.42, -0.5, 0.5, 1.42):
        g.box(PAINT, (x, 0, 0.14), (0.12, 2.9, 0.18), None, tone(BLUE, 0.92))
    for x in (-0.9, 0.9):
        g.box(RUST, (x, 1.75, 0.1), (0.12, 0.9, 0.12))
    return g


def torn(seed):
    """What is left at the edge of the bay: bars and hanging lumps, reaching along +X."""
    g = Geo(seed)
    r = np.random.default_rng(seed)
    for _ in range(46):
        z = r.uniform(-HALF, HALF)
        rebar(g, r, (-0.2, DECK - r.uniform(0.15, 1.0), z), (1, r.normal(-0.25, 0.3), r.normal(0, 0.3)), r.uniform(0.5, 1.5), 0.25)
    z = -HALF + 0.4
    while z < HALF:
        s = r.uniform(0.35, 0.8)
        g.add(lump(int(seed * 10 + z * 3 + 40), s, 1), (r.uniform(-0.35, 0.05), DECK - 0.35 - s * 0.6 - r.uniform(0, 0.5), z), rot(UP, r.uniform(0, 6)))
        z += s * 1.5
    return g


def road_slab(seed, w, d):
    """Broken road: asphalt on top, stone and earth under it."""
    g = Geo(seed)
    r = np.random.default_rng(seed)
    n = 11
    top = [v3(np.cos(a) * w * r.uniform(0.78, 1.05), 0.14, -np.sin(a) * d * r.uniform(0.78, 1.05)) for a in np.arange(n) / n * 2 * np.pi]
    low = [p * v3(0.9, 0, 0.9) - UP * r.uniform(0.14, 0.24) for p in top]
    u0, v0 = r.uniform(-3, 3), r.uniform(0, 300)
    for k in range(n):
        a, b, la, lb = top[k], top[(k + 1) % n], low[k], low[(k + 1) % n]
        g.tri("asphalt", [v3(0, 0.14, 0), a, b], [(u0, v0), (u0 + a[0], v0 + a[2]), (u0 + b[0], v0 + b[2])])
        g.quad(CONC, la, lb, b, a, None, soiled(lin(196, 176, 150), 0.7))
        g.tri(CONC, [v3(0, -0.2, 0), lb, la], [(0, 0), (1, 0), (0, 1)], soiled(lin(190, 170, 146), 0.5))
    return g


def gate():
    r = np.random.default_rng(12)
    out = {"deck_%d_%d" % (i, j): deck_chunk(i, j, r) for i in range(4) for j in range(4)}
    out.update({"gate": sluice(), "torn_a": torn(5), "torn_b": torn(6)})
    pier = Geo(8)
    pier.box(CONC, (0, 0, 0), (0.55, 3.0, 5.0), None, soiled(RAW, 0.6))
    out["pier"] = pier
    for k, (w, d) in enumerate(((2.6, 2.0), (1.7, 1.4), (1.1, 0.9))):
        out["road_%d" % k] = road_slab(80 + k, w, d)
    for k, s in enumerate((1.2, 0.8, 0.5)):
        out["lump_%d" % k] = lump(90 + k, s, 3 - k)
    out["crumb"] = lump(95, 0.16, 0)
    return out


# The pylon

TALL = 30.0
ARMS = ((17.6, 4.9), (21.8, 4.1), (26.0, 3.3))


def _girth(y):
    return np.interp(y, [0, 15.5, 26.5, TALL], [2.9, 1.05, 0.8, 0.12])


def tower(bend=None, seed=9):
    """Lattice mast, foot at the origin. `bend` moves its points, for the fallen one."""
    g = Geo(seed)
    r = np.random.default_rng(seed)
    f = bend or (lambda p: np.asarray(p, dtype=float))

    def bar(a, b, t, col=GALV):
        a, b = np.asarray(a, float), np.asarray(b, float)
        n = 3 if bend and np.linalg.norm(b - a) > 2.5 else 1
        pts = [f(a + (b - a) * k / n) for k in range(n + 1)]
        g.tube(PAINT, pts, t, 4, tone(col, r.uniform(0.75, 1.08)), False)

    ys = [0, 3.8, 7.2, 10.2, 12.9, 15.5, 17.6, 19.7, 21.8, 23.9, 26.0, 28.0, TALL]
    corners = [v3(-1, 0, -1), v3(1, 0, -1), v3(1, 0, 1), v3(-1, 0, 1)]
    for a, b in zip(ys, ys[1:]):
        wa, wb = _girth(a), _girth(b)
        thick = 0.11 if a < 15 else 0.075
        for k in range(4):
            c, d = corners[k], corners[(k + 1) % 4]
            bar(c * wa + UP * a, c * wb + UP * b, thick)
            if b < TALL:
                bar(c * wb + UP * b, d * wb + UP * b, 0.05)
                bar(c * wa + UP * a, d * wb + UP * b, 0.05)
                bar(d * wa + UP * a, c * wb + UP * b, 0.05)
    for y, reach in ARMS:
        w = _girth(y)
        for s in (-1, 1):
            tip = v3(s * (w + reach), y + 0.15, 0)
            for z in (-w, w):
                bar((s * w, y, z), tip, 0.06, lin(176, 84, 62))
                bar((s * _girth(y + 1.5), y + 1.5, z * 0.9), tip, 0.05, lin(176, 84, 62))
                for q in (0.35, 0.7):
                    m = v3(s * w, y, z) * (1 - q) + tip * q
                    n = v3(s * w, y + 1.5, z) * (1 - q) + tip * q
                    bar(m, n, 0.035)
            end = f(tip)
            for k in range(5):
                g.lathe("glass_dark", [(0.02, -0.2), (0.14, -0.16), (0.1, -0.05), (0.02, 0.0)], 7, end - UP * (0.15 + 0.22 * k), lin(150, 80, 56))
    return g


def pylon():
    r = np.random.default_rng(31)
    kink = r.normal(0, 1, (12, 3))

    def crush(p):
        """Fallen toward +Z: the underside is flattened and the top half has folded."""
        p = np.array(p, dtype=float)
        y = p[1]
        hit = np.clip((y - 5.0) / 8.0, 0, 1)
        if p[2] > 0:
            p[2] *= 1 - 0.72 * hit
        k = kink[int(np.clip(y / 2.6, 0, 11))]
        p += k * v3(0.22, 0.12, 0.16) * hit * (1 if abs(p[0]) < 3 else 1.6)
        p[0] += 0.02 * max(y - 13.0, 0) ** 1.75 * 0.55
        if abs(p[0]) > 2.0:  # arms on the ground side fold back
            p[1] += 0.25 * (abs(p[0]) - 2.0)
        return p

    feet = Geo(10)
    for x in (-2.9, 2.9):
        for z in (-2.9, 2.9):
            feet.box(CONC, (x, 0.05, z), (1.1, 0.9, 1.1), None, soiled(WHITE, 0.7), "b")
    stub = Geo(11)
    for x in (-2.9, 2.9):
        for z in (-2.9, 2.9):
            a = v3(x, 0.4, z)
            d = unit(v3(r.normal(0, 0.3), 1, 0.9 + r.normal(0, 0.3)))
            stub.tube(PAINT, [a, a + UP * 0.5, a + UP * 0.7 + d * 0.8], 0.11, 4, GALV, False)
    return {"tower": tower(), "tower_bent": tower(crush), "feet": feet, "stub": stub}


# The turbine hall: 20 by 12 m, 7.6 m to the roof, facing +Z

HW, HD, HH = 10.0, 6.0, 7.6


def _hall_side(g, r, origin, right, width, bays, ruin=False):
    s = Side(g, origin, right, width)
    gap = width / bays
    holes = [(gap * (k + 0.5) - gap * 0.33, gap * (k + 0.5) + gap * 0.33, 1.3, 5.6) for k in range(bays)]
    wall(s, CONC, HH, holes, (6.4,))
    for h in holes:
        reveal(s, CONC, h, 0.35)
        s.rect("glass_dark", h[0], h[1], h[2], h[3], -0.34, (0.35, 0.36, 0.36, 1))
        y = h[2] + 0.1
        while y < h[3] - 0.1:
            if r.random() > 0.07:
                s.box(PAINT, h[0], h[1], y, y + 0.05, -0.32, -0.08, tone(lin(92, 96, 94), r.uniform(0.6, 1.1)), "k", r.normal(0, 0.006))
            y += 0.33
        s.box(PAINT, (h[0] + h[1]) / 2 - 0.05, (h[0] + h[1]) / 2 + 0.05, h[2], h[3], -0.2, -0.03, lin(86, 90, 88))
    for k in range(bays + 1):
        x = np.clip(gap * k, 0.3, width - 0.3)
        s.box(CONC, x - 0.3, x + 0.3, -0.4, 6.5, 0, 0.35, soiled(WHITE, r.uniform(0.6, 0.9)))
    s.box(CONC, -0.35, width + 0.35, 6.4, 7.0, 0, 0.5, soiled(lin(230, 226, 218), 0.75))


def cowl():
    g = Geo(22)
    g.lathe(PAINT, [(0.9, 0.0), (0.9, 0.5), (1.25, 0.7), (1.3, 1.1), (1.1, 1.5), (0.5, 1.72), (0.0, 1.75)], 18, (0, 0, 0), BLUE)
    g.lathe(RUST, [(1.0, -0.1), (1.0, 0.12), (0.85, 0.14)], 18)
    return g


def _slab(seed, w, d, cowled=False):
    """A roof panel that comes down in the road."""
    g = Geo(seed)
    r = np.random.default_rng(seed)
    ring = _wobbly(r, (-w, 0, d), (w, 0, d), 7, 0.22)[:-1] + _wobbly(r, (w, 0, d), (w, 0, -d), 6, 0.22)[:-1]
    ring += _wobbly(r, (w, 0, -d), (-w, 0, -d), 7, 0.22)[:-1] + _wobbly(r, (-w, 0, -d), (-w, 0, d), 6, 0.22)[:-1]
    n = len(ring)
    t = 0.24
    sag = lambda p: v3(p[0], -0.05 * p[0] ** 2 / max(w, 1), p[2])  # noqa: E731
    top, low = [sag(p) + UP * t for p in ring], [sag(p * 0.95) - UP * t for p in ring]
    for k in range(n):
        a, b, la, lb = top[k], top[(k + 1) % n], low[k], low[(k + 1) % n]
        c, e = v3(0, t, 0), v3(0, -t, 0)
        g.tri(CONC, [c, a, b], [(p[0], p[2]) for p in (c, a, b)], soiled(lin(226, 220, 208), 0.7))
        g.tri(CONC, [e, lb, la], [(p[0], p[2]) for p in (e, lb, la)], soiled(WHITE, 0.7))
        g.quad(CONC, la, lb, b, a, None, RAW)
        m = (a + b + la + lb) / 4
        if r.random() < 0.8:
            rebar(g, r, m * 0.97, unit(m * v3(1, 0, 1)), r.uniform(0.4, 1.3), 0.3)
    for z in (-d * 0.5, d * 0.5):
        g.box(CONC, (0, -t - 0.2, z), (w * 1.6, 0.4, 0.3), None, soiled(WHITE, 0.7))
    if cowled:
        g.add(cowl(), (w * 0.3, t, 0.2), rot((1, 0, 0.3), 0.2))
    return g


def hall():
    r = np.random.default_rng(17)
    g = Geo(20)
    _hall_side(g, r, (-HW, 0, HD), (1, 0, 0), 2 * HW, 7)
    _hall_side(g, r, (HW, 0, -HD), (-1, 0, 0), 2 * HW, 7)
    _hall_side(g, r, (HW, 0, HD), (0, 0, -1), 2 * HD, 4)
    _hall_side(g, r, (-HW, 0, -HD), (0, 0, 1), 2 * HD, 4)
    g.box(CONC, (0, HH - 0.32, 0), (2 * HW - 0.6, 0.1, 2 * HD - 0.6), None, soiled(lin(226, 220, 208), 0.7), "b")
    for x, z, w, d in ((0, HD - 0.18, 2 * HW, 0.36), (0, -HD + 0.18, 2 * HW, 0.36), (HW - 0.18, 0, 0.36, 2 * HD), (-HW + 0.18, 0, 0.36, 2 * HD)):
        g.box(CONC, (x, HH - 0.05, z), (w, 0.6, d), None, soiled(lin(232, 228, 220), 0.7))
    g.box(CONC, (6.8, HH + 0.4, -2.2), (3.2, 1.6, 2.6), None, soiled(WHITE, 0.7), "b")
    for x in (-5.4, 1.6):
        g.add(cowl(), (x, HH - 0.25, 0.4))
    # What is left: a floor, stumps of the frame and broken walls.
    ruin = Geo(21)
    ruin.box(CONC, (0, -0.05, 0), (2 * HW, 0.35, 2 * HD), None, soiled(WHITE, 0.25), "b")
    for sx in range(8):
        for z in (-HD, HD):
            x = -HW + 2 * HW * sx / 7
            h = r.uniform(0.8, 4.6) if z < 0 else r.uniform(0.5, 3.4)
            tilt = rot((r.normal(), 0, r.normal()), r.uniform(0, 0.16))
            ruin.box(CONC, tilt @ v3(0, h / 2, 0) + v3(x, 0, z), (0.6, h, 0.6), tilt, soiled(lin(170, 164, 156), 0.55), "b")
            for _ in range(3):
                rebar(ruin, r, tilt @ v3(r.uniform(-0.2, 0.2), h - 0.1, r.uniform(-0.2, 0.2)) + v3(x, 0, z), (0, 1, 0), r.uniform(0.5, 1.3), 0.3)
    for x0, x1, z, h0, h1 in ((-10, -5.5, -HD, 2.6, 0.9), (-2, 4, -HD, 0.8, 2.2), (6, 10, -HD, 1.5, 3.2), (-10, -7, HD, 1.8, 0.5), (3, 7, HD, 0.4, 1.3)):
        part = Geo(int(50 + x0))
        jagged(part, r, x0, x1, h0, h1, 0.34, soiled(lin(150, 144, 138), 0.5))
        ruin.add(part, (0, 0.1, z))
    side = Geo(48)
    jagged(side, r, -5.6, 1.0, 3.1, 0.7, 0.34, soiled(lin(150, 144, 138), 0.5))
    ruin.add(side, (-HW, 0.1, 0), rot(UP, np.pi / 2))
    casing = Geo(23)
    casing.lathe(PAINT, [(0.0, -2.6), (1.1, -2.5), (1.5, -2.2), (1.5, -0.4), (1.66, -0.38), (1.66, 0.1), (1.5, 0.12), (1.5, 1.7), (1.25, 1.9), (0.5, 2.0), (0.45, 2.9), (0.0, 2.92)], 20, (0, 0, 0), BLUE)
    for k in range(14):
        a = k / 14 * 2 * np.pi
        casing.box(RUST, (np.sin(a) * 1.6, -0.14, np.cos(a) * 1.6), (0.12, 0.62, 0.12))
    beam = Geo(24)
    for dx in (-0.16, 0.16):
        beam.box(RUST, (0, dx, 0), (6.0, 0.04, 0.26))
    beam.box(RUST, (0, 0, 0), (6.0, 0.32, 0.04))
    out = {"hall": g, "ruin": ruin, "roof_a": _slab(25, 3.1, 2.3), "roof_b": _slab(26, 2.9, 2.2, True), "roof_c": _slab(27, 2.2, 1.8),
           "casing": casing, "beam": beam, "cowl": cowl()}
    for k, s in enumerate((1.3, 0.95, 0.65)):
        out["lump_%d" % k] = lump(130 + k, s, 3)
    out["crumb"] = lump(140, 0.17, 0)
    return out


# Rafts

RAFT = (16.2, 9.4)


def raft(seed=0):
    """Plank deck on steel floats. Travel is along X; the deck's top is y = 0."""
    out = {}
    for v in range(2):
        g = Geo(70 + v)
        r = np.random.default_rng(70 + v)
        ln, w = RAFT
        x = -ln / 2
        while x < ln / 2 - 0.05:
            b = min(r.uniform(0.26, 0.36), ln / 2 - x)
            end = [r.uniform(-0.16, 0.12) for _ in range(2)]
            c = tone(PINE[r.integers(0, 4)], r.uniform(0.66, 1.08))
            lift = r.uniform(-0.012, 0.012)
            g.box("wood_boards", (x + b / 2, -0.05 + lift, (end[0] - end[1]) / 2), (b - 0.025, 0.09, w + end[0] + end[1]), None, soiled(c, r.uniform(0.55, 1.0)))
            x += b
        for z in (-w / 2 + 0.5, -w / 6, w / 6, w / 2 - 0.5):
            g.box("wood_boards", (0, -0.2, z), (ln - 0.3, 0.2, 0.2), None, tone(PINE[1], 0.6))
        for z in (-w / 2 + 0.75, 0, w / 2 - 0.75):
            for k in range(7):
                x = -ln / 2 + 1.2 + k * (ln - 2.4) / 6
                col = [lin(92, 116, 132), lin(150, 74, 52), lin(120, 122, 112)][r.integers(0, 3)]
                g.tube(PAINT, [(x - 0.55, -0.62, z), (x + 0.55, -0.62, z)], 0.38, 12, col)
        for sx in (-1, 1):
            # A worn rope fender at either end, and steel eyes for the chains.
            pts = [v3(sx * (ln / 2 + 0.1), -0.16 - 0.05 * (k % 2), -w / 2 + 0.3 + k * (w - 0.6) / 12) for k in range(13)]
            g.tube("cloth", pts, 0.1, 6, lin(150, 134, 104))
            for sz in (-1, 1):
                g.tube(RUST, [v3(sx * (ln / 2 - 0.5) + 0.2 * np.cos(a), 0.06 + 0.13 * np.sin(a), sz * (w / 2 - 0.35)) for a in np.linspace(0, np.pi, 7)], 0.035, 5, WHITE, False)
        out["raft_%d" % v] = g
    link = Geo(74)
    link.tube(RUST, [(0, 0, 0), (0, 1, 0)], 0.05, 6)
    out["chain"] = link
    pile = Geo(75)
    pile.lathe("wood_boards", [(0.24, -4.0), (0.24, 1.5), (0.2, 1.62), (0.0, 1.64)], 10, (0, 0, 0), tone(PINE[1], 0.55))
    pile.lathe(RUST, [(0.27, 0.9), (0.27, 1.15)], 10)
    out["pile"] = pile
    return out


# Beside the road


def parapet(seed):
    """4 m of dam parapet: low wall, coping, a pillar at its left end."""
    g = Geo(seed)
    r = np.random.default_rng(seed)
    for s in (1, -1):
        for k in range(4):
            a, b, z = -2 + k, -1 + k, 0.15 * s
            q = [v3(a, -0.1, z), v3(b, -0.1, z), v3(b, 0.82, z), v3(a, 0.82, z)]
            uv = [(p[0] + seed * 4, -p[1]) for p in q]
            cols = [soiled(WHITE, 0.5)] * 2 + [soiled(WHITE, r.uniform(0.5, 1)), soiled(WHITE, r.uniform(0.5, 1))]
            if s < 0:
                q, uv, cols = q[::-1], uv[::-1], cols[::-1]
            g.quad(CONC, *q, uv=uv, col=cols)
    pale = lin(236, 232, 224)
    g.box(CONC, (0, 0.87, 0), (4.0, 0.12, 0.44), None, soiled(pale, 0.85))
    g.box(CONC, (-1.98, 0.46, 0), (0.52, 1.14, 0.52), None, soiled(pale, 0.75), "b")
    g.box(CONC, (-1.98, 1.06, 0), (0.62, 0.1, 0.62), None, soiled(pale, 0.9))
    return g


def rail(seed, bent=False):
    """4 m of steel crash barrier, once painted white. The road is toward +Z."""
    g = Geo(seed)
    r = np.random.default_rng(seed)
    prof = [(0.0, 0.42), (0.09, 0.47), (0.09, 0.54), (0.01, 0.6), (0.09, 0.66), (0.09, 0.73), (0.0, 0.78)]
    n = 6
    red = lin(170, 52, 38)

    def shape(x, z, y):
        k = np.clip((x + 2) / 4, 0, 1)
        if not bent:
            return v3(x, y, z)
        return v3(x, y * (1 - 0.7 * np.sin(k * np.pi) ** 1.5), z - 0.9 * np.sin(k * np.pi) ** 2)

    for k in range(n):
        a, b = -2 + 4 * k / n, -2 + 4 * (k + 1) / n
        col = tone(red if k == 0 and seed % 2 else WHITEWASH, r.uniform(0.85, 1.05))
        for (z0, y0), (z1, y1) in zip(prof, prof[1:]):
            q = [shape(a, z0 + 0.1, y0), shape(b, z0 + 0.1, y0), shape(b, z1 + 0.1, y1), shape(a, z1 + 0.1, y1)]
            g.quad(PAINT, *q, col=col)
            g.quad(PAINT, *q[::-1], col=tone(GALV, 0.7))
    for x in (-1.9, 0.1):
        h = 0.8 if not bent else 0.45
        g.box(PAINT, (x, h / 2 - 0.15, 0), (0.12, h + 0.3, 0.12), rot((1, 0, 0), -0.7) if bent else None, tone(GALV, 0.75), "b")
    return g


def gatehouse():
    """Brick valve house, 5.6 m square, with a slate roof. Its door faces +Z, the road."""
    g = Geo(33)
    g.far = False
    r = np.random.default_rng(33)
    h, w = 6.0, 5.6
    for k, right in enumerate(((1, 0, 0), (0, 0, -1), (-1, 0, 0), (0, 0, 1))):
        rt = v3(*right)
        out = np.cross(rt, UP)
        s = Side(g, out * w / 2 - rt * w / 2, rt, w)
        holes = [(0.75, 2.15, 2.0, 4.9), (3.45, 4.85, 2.0, 4.9)]
        wall(s, "brick_red", h, holes, (5.7,))
        for q in holes:
            reveal(s, "brick_red", q, 0.2)
            trim_opening(s, q, "flat")
            sash(s, q, lin(46, 52, 52), r)
        s.box("stone_trim", -0.1, w + 0.1, 0.0, 0.5, 0, 0.1)
        s.box("stone_trim", -0.18, w + 0.18, h - 0.32, h, 0, 0.18)
    e, top = w / 2 + 0.55, h + 2.5
    c = [v3(-e, h - 0.02, e), v3(e, h - 0.02, e), v3(e, h - 0.02, -e), v3(-e, h - 0.02, -e)]
    tip = [v3(-0.5, top, 0), v3(0.5, top, 0)]
    slate = lin(122, 126, 132)
    for a, b, u, v in ((c[0], c[1], tip[1], tip[0]), (c[2], c[3], tip[0], tip[1])):
        g.quad("roof_felt", a, b, u, v, None, slate)
    for a, b, u in ((c[1], c[2], tip[1]), (c[3], c[0], tip[0])):
        g.tri("roof_felt", [a, b, u], [(0, 0), (2 * e, 0), (e, -3.4)], slate)
    g.quad("wood_boards", c[3], c[2], c[1], c[0], None, tone(PINE[1], 0.5))
    g.tube(PAINT, [tip[0], tip[1]], 0.1, 6, lin(80, 84, 88))
    for a, u in ((c[0], tip[0]), (c[1], tip[1]), (c[2], tip[1]), (c[3], tip[0])):
        g.tube(PAINT, [a, u], 0.07, 5, lin(80, 84, 88), False)
    # It stands in the lake on its own pier, joined to the crest.
    g.box(CONC, (0, -2.4, 0), (w + 1.2, 4.8, w + 1.2), None, soiled(WHITE, 0.55), "b")
    return g


def corbel():
    """A small balcony off the crest for a sign to stand on, top at y = 0, reaching along +Z."""
    g = Geo(35)
    g.box(CONC, (0, -0.2, 0.2), (1.8, 0.4, 3.2), None, soiled(lin(230, 226, 218), 0.75))
    g.quad(CONC, (-0.7, -0.4, 1.5), (0.7, -0.4, 1.5), (0.7, -2.0, -1.3), (-0.7, -2.0, -1.3)[::1], None, soiled(WHITE, 0.6))
    for s in (-1, 1):
        q = [v3(s * 0.7, -0.4, 1.5), v3(s * 0.7, -0.4, -1.3), v3(s * 0.7, -2.0, -1.3)]
        g.tri(CONC, q if s < 0 else q[::-1], [(0, 0), (2.8, 0), (2.8, 1.6)], soiled(WHITE, 0.6))
    return g


def bridge():
    """One side of the culvert under the low road, 15 m, facing +Z."""
    g = Geo(36)
    for x in np.arange(-7.5, 7.4, 2.5):
        g.box(CONC, (x + 1.25, 0.32, 0), (2.48, 1.1, 0.42), None, soiled(lin(232, 228, 220), g.r.uniform(0.6, 0.9)))
    g.box(CONC, (0, 0.93, 0), (15.2, 0.12, 0.56), None, lin(236, 232, 224))
    g.box(CONC, (0, -0.5, -0.4), (15.0, 0.6, 1.2), None, soiled(WHITE, 0.6))
    for s in (-1, 1):
        g.box(CONC, (s * 5.3, -2.4, -0.5), (1.6, 3.6, 1.4), None, soiled(WHITE, 0.45))
        g.box(CONC, (s * 7.4, 0.42, 0), (0.6, 1.4, 0.6), None, soiled(WHITE, 0.8))
    return g


def props():
    out = {"parapet_a": parapet(1), "parapet_b": parapet(2), "rail_a": rail(41), "rail_b": rail(42), "rail_bent": rail(43, True),
           "gatehouse": gatehouse(), "corbel": corbel(), "bridge": bridge()}
    for k, (s, f) in enumerate(((1.0, 1.0), (0.9, 0.8), (1.0, 0.7), (0.8, 1.1), (0.95, 0.9))):
        stone = lump(150 + k, s, 0, f)
        stone.c = [[tone(lin(188, 184, 172), 0.85)] * 3 for _ in stone.c]
        out["rock_%d" % k] = stone
    return out


town_props.ICONS.update({
    # Waves, lightning, a figure in the water: dam signs without words.
    "sign_flood": (lin(34, 82, 128), [
        [(-0.66, y), (-0.44, y + 0.12), (-0.22, y), (0.0, y + 0.12), (0.22, y), (0.44, y + 0.12), (0.66, y),
         (0.66, y - 0.13), (0.44, y - 0.01), (0.22, y - 0.13), (0.0, y - 0.01), (-0.22, y - 0.13), (-0.44, y - 0.01), (-0.66, y - 0.13)][::-1]
        for y in (0.28, 0.0, -0.28)]),
    "sign_volts": (lin(206, 158, 40), [[(0.1, 0.5), (-0.3, -0.06), (-0.04, -0.06), (-0.14, -0.5), (0.3, 0.1), (0.04, 0.1)]]),
    "sign_deep": (lin(160, 46, 34), [
        town_props._round(0.0, 0.26, 0.15), [(-0.5, 0.36), (-0.42, 0.44), (-0.1, 0.02), (0.1, 0.02), (0.42, 0.44), (0.5, 0.36), (0.16, -0.14), (-0.16, -0.14)][::-1],
        [(-0.66, -0.3), (0.66, -0.3), (0.66, -0.18), (-0.66, -0.18)][::-1]]),
})


def drops():
    out = {k: town_props.sign(k) for k in ("sign_flood", "sign_volts", "sign_deep")}
    out["sign_post"] = town_props.sign_post()
    out["drum"] = town_props.barrel(lin(70, 104, 128))
    return out


assert SILL < LAKE  # or nothing would come out
