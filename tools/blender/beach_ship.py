"""The ship on Breaker's Beach, half cut up: shell, decks, beams and the two plates that
fold out of her side. Bow toward +X, origin on the sand amidships. 110 by 30 m, deck at 12.4 m.
maps/breakers_beach/hull.gd repeats HALF, DECK and width()."""
import numpy as np
from geo import Geo, UP, WHITE, lin, rot, unit, v3

HALF = 55.0
DECK = 12.4
RED_TO = 4.6
FRAME = 2.75
# The opening in the starboard side: from, to, sill and top.
GAP = (4.0, 26.0)
GAP_MID = 15.0
SILL, HEAD = 1.3, 11.0
# Where the open hold starts and ends.
HOLD = (-17.0, 33.0)
SIDE_DECK = 2.4
RUST = "ship_rust"
DARK = (0.55, 0.5, 0.48, 1.0)
WHITE_PAINT = lin(214, 208, 194)


def width(x):
    x = np.asarray(x, dtype=np.float64)
    aft = 11.4 + 3.6 * np.sin(np.clip((x + 55) / 19, 0, 1) * np.pi / 2)
    fore = 15.0 - 5.4 * np.clip((x - 30) / 25, 0, 1) ** 1.8
    return np.minimum(aft, fore)


def flare(y):
    return 1.0 - 0.07 * np.clip(1 - y / 2.6, 0, 1.2) ** 2


def jag(y, seed):
    """Ragged torch-cut edge."""
    r = np.random.default_rng(seed)
    steps = np.repeat(r.uniform(-0.9, 0.9, 12), 1)
    return float(np.interp(y, np.linspace(-1, 13, 12), steps)) + 0.25 * np.sin(y * 5.1 + seed)


def skin(g, side, x0, x1, y0, y1, ragged=(None, None), flat=False):
    """Shell plating, dished between the frames, with both faces."""
    r = g.r
    ys = [y for y in (-0.6, 0.0, 1.3, 2.9, RED_TO, 6.2, 7.8, 9.4, 11.0, DECK) if y0 < y < y1]
    ys = [y0] + ys + [y1]
    n = max(int(round((x1 - x0) / (FRAME / 2))), 1)
    xs = np.linspace(x0, x1, n + 1)
    dent = r.normal(0, 0.05, (len(ys), n + 1))

    def at(i, k, off):
        y = ys[i]
        x = xs[k]
        if k == 0 and ragged[0] is not None:
            x += jag(y, ragged[0])
        if k == n and ragged[1] is not None:
            x += jag(y, ragged[1])
        w = 15.0 if flat else float(width(np.clip(x, -HALF, HALF)))
        dish = 0.07 * (k % 2) + dent[i, k] * (0 < i < len(ys) - 1)
        return v3(x, y, side * (w * flare(y) - dish - off))

    for i in range(len(ys) - 1):
        mat = "ship_red" if ys[i + 1] <= RED_TO + 0.01 else "ship_black"
        for k in range(n):
            a, b, c, d = at(i, k, 0), at(i, k + 1, 0), at(i + 1, k + 1, 0), at(i + 1, k, 0)
            low = 0.55 if ys[i] < 0.5 else 0.92
            streak = [(1, 1, 1, low * r.uniform(0.8, 1)) for _ in range(2)] + [(1, 1, 1, 0.97)] * 2
            uv = [(q[0], -q[1]) for q in (a, b, c, d)]
            p, q, s, t = at(i, k, 0.06), at(i, k + 1, 0.06), at(i + 1, k + 1, 0.06), at(i + 1, k, 0.06)
            uvi = [(j[0], -j[1]) for j in (p, q, s, t)]
            shade = r.uniform(0.62, 0.86)
            dim = (shade, shade * 0.95, shade * 0.9, 0.85)
            if side > 0:
                g.quad(mat, a, b, c, d, uv, streak)
                g.quad(RUST, q, p, t, s, [uvi[1], uvi[0], uvi[3], uvi[2]], dim)
            else:
                g.quad(mat, b, a, d, c, [uv[1], uv[0], uv[3], uv[2]], [streak[1], streak[0], streak[3], streak[2]])
                g.quad(RUST, p, q, s, t, uvi, dim)
        # Weld seams proud of the plates.
        if i and r.random() < 0.8:
            for k in range(0, n, 2):
                p, q = at(i, k, -0.012), at(i, min(k + 2, n), -0.012)
                g.tube(mat, [p, q], 0.022, 3, (0.8, 0.8, 0.8, 0.7), False)
    # Edges have thickness.
    for k in (0, n):
        for i in range(len(ys) - 1):
            p, q = at(i, k, 0.03), at(i + 1, k, 0.03)
            g.tube(RUST, [p, q], 0.055, 4, (0.35, 0.3, 0.28, 1), False)


def ribs(g, side, x0, x1, y0, y1, deep=0.5, flat=False):
    first = np.ceil((x0 + 0.2 + HALF) / FRAME) * FRAME - HALF
    for x in np.arange(first, x1 - 0.15, FRAME):
        ys = np.linspace(y0, y1, 5)
        for a, b in zip(ys, ys[1:]):
            w = 15.0 if flat else float(width(x))
            za, zb = side * (w * flare(a) - 0.06 - deep / 2), side * (w * flare(b) - 0.06 - deep / 2)
            t = rot((1, 0, 0), np.arctan2(zb - za, b - a))
            g.box(RUST, (x, (a + b) / 2, (za + zb) / 2), (0.07, b - a + 0.04, deep), t, DARK, "tb")
            g.box(RUST, (x, (a + b) / 2, (za + zb) / 2 - side * deep / 2), (0.26, b - a + 0.04, 0.05), t, WHITE, "tb")


def stringers(g, side, x0, x1, levels=(4.4, 8.2)):
    n = max(int((x1 - x0) / 5.5), 1)
    xs = np.linspace(x0, x1, n + 1)
    for y in levels:
        for a, b in zip(xs, xs[1:]):
            za, zb = side * (float(width(a)) - 0.4), side * (float(width(b)) - 0.4)
            t = rot(UP, -np.arctan2(zb - za, b - a))
            g.box(RUST, ((a + b) / 2, y, (za + zb) / 2), (b - a + 0.03, 0.07, 0.75), t, DARK, "lr")


def rail(g, pts, gaps=0.12):
    """Stanchions and three wires along the deck edge, some of it already gone."""
    r = g.r
    tops = []
    for p in pts:
        lean = r.normal(0, 0.05, 2)
        tops.append(p + v3(lean[0], 1.05, lean[1]))
    for i, (p, q) in enumerate(zip(pts, tops)):
        g.tube("ship_white", [p, q], 0.035, 4, WHITE, False)
    for i in range(len(pts) - 1):
        if r.random() < gaps:
            continue
        for h in (0.35, 0.7, 1.0):
            a, b = pts[i] + (tops[i] - pts[i]) * h, pts[i + 1] + (tops[i + 1] - pts[i + 1]) * h
            g.tube("ship_white", [a, (a + b) / 2 - UP * r.uniform(0, 0.05), b], 0.02 if h < 1 else 0.03, 3, WHITE, False)


def deck(g, x0, x1, inner=0.0, side=0, mat="ship_deck"):
    """Plating between x0 and x1. With side, only the strip along that rail."""
    r = g.r
    n = max(int(round((x1 - x0) / FRAME)), 1)
    xs = np.linspace(x0, x1, n + 1)
    m = 1 if side else 8
    for a, b in zip(xs, xs[1:]):
        wa, wb = float(width(a)) - 0.02, float(width(b)) - 0.02
        for j in range(m):
            if side:
                za0, za1 = sorted((side * (wa - SIDE_DECK), side * wa))
                zb0, zb1 = sorted((side * (wb - SIDE_DECK), side * wb))
            else:
                za0, za1 = -wa + 2 * wa * j / m, -wa + 2 * wa * (j + 1) / m
                zb0, zb1 = -wb + 2 * wb * j / m, -wb + 2 * wb * (j + 1) / m
            h = [r.normal(0, 0.012) for _ in range(4)]
            p = [v3(a, DECK + h[0], za1), v3(b, DECK + h[1], zb1), v3(b, DECK + h[2], zb0), v3(a, DECK + h[3], za0)]
            g.quad(mat, *p, uv=[(q[0], q[2]) for q in p], col=(1, 1, 1, r.uniform(0.85, 1)))
            q = [w - UP * 0.07 for w in p]
            g.quad(RUST, q[3], q[2], q[1], q[0], [(w[0], w[2]) for w in q[::-1]], DARK)


def beam(g, x, z0, z1, y=DECK - 0.45, deep=0.6, sag=0.0):
    """I-beam across the ship."""
    n = 6
    zs = np.linspace(z0, z1, n + 1)
    for a, b in zip(zs, zs[1:]):
        ya = y - sag * (1 - ((a - z0) / (z1 - z0) * 2 - 1) ** 2)
        yb = y - sag * (1 - ((b - z0) / (z1 - z0) * 2 - 1) ** 2)
        t = rot((1, 0, 0), -np.arctan2(yb - ya, b - a))
        mid = v3(x, (ya + yb) / 2, (a + b) / 2)
        g.box(RUST, mid, (0.06, deep, b - a + 0.02), t, DARK, "fk")
        for s in (-1, 1):
            g.box(RUST, mid + t @ v3(0, s * deep / 2, 0), (0.34, 0.06, b - a + 0.02), t, WHITE, "fk")


def bulkhead_side(g, x, side, cut=8.9, seed=1):
    """What the torches left of a cross wall: full height at the hull, ragged toward the road."""
    r = np.random.default_rng(seed)
    w = float(width(x)) - 0.1
    ys = np.linspace(-0.3, DECK - 0.1, 9)
    inner = [cut + r.uniform(-0.5, 0.7) - 1.5 * max(0, (y - 8.5) / 4) ** 2 for y in ys]
    for i in range(8):
        for off, f in ((0.05, 1), (-0.05, -1)):
            p = [v3(x + off, ys[i], side * inner[i]), v3(x + off, ys[i], side * w), v3(x + off, ys[i + 1], side * w),
                 v3(x + off, ys[i + 1], side * inner[i + 1])]
            uv = [(q[2], -q[1]) for q in p]
            if side * f > 0:
                p, uv = p[::-1], uv[::-1]
            g.quad("ship_rust" if f < 0 else "ship_red", *p, uv=uv, col=(0.85, 0.85, 0.85, 0.9))
        g.tube(RUST, [v3(x, ys[i], side * inner[i]), v3(x, ys[i + 1], side * inner[i + 1])], 0.08, 4, (0.3, 0.26, 0.25, 1), False)
    for z in np.arange(cut + 1.4, w - 0.5, 1.5):
        g.box(RUST, (x - 0.16, DECK / 2, side * z), (0.22, DECK - 0.4, 0.07), None, DARK, "tb")


def wall(side, x0, x1, ragged):
    g = Geo(int(abs(x0) + 100 + side))
    skin(g, side, x0, x1, -0.6, DECK, ragged)
    ribs(g, side, x0 + 0.6, x1 - 0.4, -0.4, DECK - 0.1)
    stringers(g, side, x0 + 1.2, x1 - 1.0)
    a, b = max(x0, HOLD[0]), min(x1, HOLD[1])
    if b > a:
        deck(g, a, b, side=side)
        rim(g, side, a, b)
    n = max(int((x1 - x0) / 1.9), 1)
    pts = [v3(x, DECK, side * (float(width(x)) - 0.12)) for x in np.linspace(x0 + 1.4, x1 - 1.2, n + 1)]
    rail(g, pts)
    return g


def rim(g, side, a, b):
    """Hatch coaming along the open hold."""
    xs = np.linspace(a, b, max(int((b - a) / 5.5), 1) + 1)
    for p, q in zip(xs, xs[1:]):
        g.box("ship_white", ((p + q) / 2, DECK + 0.3, side * (15 - SIDE_DECK)), (q - p, 1.3, 0.08), None, (0.9, 0.86, 0.8, 0.7))


def starboard_mid():
    """What stays round the opening: the top strake with the side deck on it, and the sill."""
    g = Geo(7)
    skin(g, 1, *GAP, HEAD, DECK, flat=True)
    skin(g, 1, *GAP, -0.6, SILL, flat=True)
    deck(g, *GAP, side=1)
    rim(g, 1, *GAP)
    ribs(g, 1, GAP[0], GAP[1], HEAD + 0.05, DECK - 0.1, flat=True)
    rail(g, [v3(x, DECK, 14.88) for x in np.linspace(GAP[0], GAP[1], 12)], 0.3)
    r = np.random.default_rng(8)
    # Torn stubs hanging from the strake.
    for x in np.arange(GAP[0] + 0.6, GAP[1], 1.35):
        ln = r.uniform(0.15, 0.75)
        g.box("ship_black", (x, HEAD - ln / 2 + 0.05, 14.93), (r.uniform(0.4, 1.2), ln, 0.05), rot((0, 0, 1), r.normal(0, 0.15)))
    return g


def plate(x0, x1, seed):
    """Half of the piece that folds out. Origin at the sill, on the hinge."""
    g = Geo(seed)
    skin(g, 1, x0, x1, SILL, HEAD, flat=True)
    ribs(g, 1, x0 + 0.3, x1, SILL + 0.1, HEAD - 0.1, 0.2, True)
    for y in (3.6, 5.9, 8.2):
        g.box(RUST, ((x0 + x1) / 2, y, 14.84), (x1 - x0 - 0.3, 0.12, 0.16), None, DARK)
    out = Geo(seed)
    out.add(g, (-(x0 + x1) / 2, -SILL, -15.0))
    return out


def cut_marks():
    """Black torch cuts round the plates, shown once they are charged."""
    g = Geo(9)
    r = np.random.default_rng(10)
    black = (0.02, 0.018, 0.016, 1)

    def line(a, b):
        a, b = v3(*a), v3(*b)
        n = 14
        last = a
        for k in range(1, n + 1):
            p = a + (b - a) * k / n + v3(r.normal(0, 0.05), r.normal(0, 0.05), 0)
            d = unit(p - last)
            s = np.cross(d, v3(0, 0, 1)) * r.uniform(0.05, 0.13)
            g.quad("painted_metal", last - s, p - s, p + s, last + s, None, black)
            g.quad("painted_metal", last + s, p + s, p - s, last - s, None, black)
            last = p

    for x in (GAP[0], GAP_MID, GAP[1]):
        line((x, SILL, 15.05), (x, HEAD, 15.05))
    line((GAP[0], HEAD, 15.05), (GAP[1], HEAD, 15.05))
    return g


def end_deck(x0, x1, lintel_x):
    """Deck over the road at one end, with its beams and the head of the cross wall."""
    g = Geo(int(abs(x0)))
    deck(g, x0, x1)
    for x in np.arange(x0 + 0.4, x1, FRAME):
        w = float(width(x)) - 0.4
        beam(g, x, -w, w)
    for z in (-6.0, 0.0, 6.0):
        g.box(RUST, ((x0 + x1) / 2, DECK - 0.55, z), (x1 - x0, 0.5, 0.08), None, DARK, "lr")
    w = float(width(lintel_x)) - 0.2
    g.box("ship_red", (lintel_x, DECK - 0.7, 0), (0.09, 1.5, 2 * w), None, (0.8, 0.8, 0.8, 0.8))
    return g


def foredeck_gear(g):
    def cowl(at, turn):
        c = Geo(3)
        c.lathe("ship_white", [(0.62, 0), (0.55, 0.12), (0.5, 0.3), (0.48, 1.7)], 14)
        pts = [v3(0, 1.7, 0), v3(0, 2.15, 0.04), v3(0, 2.5, 0.3), v3(0, 2.62, 0.75)]
        c.tube("ship_white", pts, [0.48, 0.55, 0.75, 0.9], 14, WHITE, False)
        c.tube("ship_rust", [v3(0, 2.6, 0.7), v3(0, 2.5, 0.35)], [0.86, 0.3], 14, (0.05, 0.04, 0.04, 1), True)
        g.add(c, at, rot(UP, turn))
    cowl((40, DECK, -3.6), 0.4)
    cowl((40.5, DECK, 4.0), 2.6)
    # Anchor winch, bollards, a hatch.
    g.box("ship_rust", (46.5, DECK + 0.25, 0), (2.4, 0.5, 4.4))
    for z in (-1.4, 1.4):
        t = rot((1, 0, 0), np.pi / 2)
        c = Geo(4)
        c.lathe("ship_rust", [(0.0, -0.6), (0.85, -0.6), (0.85, -0.5), (0.5, -0.45), (0.5, 0.45), (0.85, 0.5), (0.85, 0.6), (0, 0.6)], 14, smooth=False)
        g.add(c, (46.5, DECK + 1.15, z), t)
    for x, z in ((51.5, 6.2), (51.5, -6.2), (44, 9.8), (44, -9.8)):
        for d in (-0.4, 0.4):
            g.lathe("ship_black", [(0.22, 0), (0.22, 0.7), (0.3, 0.75), (0.3, 0.85), (0, 0.9)], 10, (x + d, DECK, z), smooth=False)
    g.box("ship_deck", (37.0, DECK + 0.35, 0), (2.6, 0.7, 2.6), None, (0.85, 0.85, 0.85, 0.8))


def beams():
    """What still spans the hold."""
    g = Geo(12)
    r = np.random.default_rng(13)
    w = 15.0 - SIDE_DECK
    for i, x in enumerate(np.arange(HOLD[0] + 5.4, HOLD[1] - 2, 7.4)):
        if i % 3 == 1:
            beam(g, x, -w - 1.9, -w + r.uniform(2.0, 4.0))
            beam(g, x, w - r.uniform(1.5, 3.4), w + 1.9)
        else:
            beam(g, x, -w - 1.9, w + 1.9, sag=0.25)
    for x, d in ((-12, 1), (3, -1), (18, 1)):
        g.tube(RUST, [(x, DECK - 0.5, -w * d), (x + 6.5, DECK - 0.9, 0), (x + 13, DECK - 0.5, w * d)], 0.13, 6, DARK, False)
    return g


def scar():
    """The hole the bridge leaves in the deck: torn stubs of wall round a dark, buckled floor."""
    g = Geo(14)
    r = np.random.default_rng(15)
    for x0, x1, z0, z1 in ((-10, 10, -6.5, -6.5), (-10, 10, 6.5, 6.5), (-10, -10, -6.5, 6.5), (10, 10, -6.5, 6.5), (0, 0, -6.5, 6.5), (-10, 10, 0, 0)):
        n = int(max(x1 - x0, z1 - z0) / 0.9)
        for k in range(n):
            t0, t1 = k / n, (k + 1) / n
            h = r.uniform(0.1, 0.9) * (1.6 if r.random() < 0.15 else 1)
            a, b = v3(x0 + (x1 - x0) * t0, DECK, z0 + (z1 - z0) * t0), v3(x0 + (x1 - x0) * t1, DECK, z0 + (z1 - z0) * t1)
            lean = v3(r.normal(0, 0.12), 0, r.normal(0, 0.12) + 0.15)
            p = [a, b, b + UP * h * r.uniform(0.5, 1.2) + lean, a + UP * h + lean]
            g.quad("ship_white", *p, col=(0.8, 0.8, 0.8, 0.6))
            g.quad(RUST, *p[::-1], col=DARK)
    g.box(RUST, (0, DECK + 0.03, 0), (19.8, 0.05, 12.8), None, (0.4, 0.36, 0.34, 0.7), "b")
    # The rail and gutter it went through.
    for k in range(9):
        g.box(RUST, (r.uniform(-9, 9), DECK + 0.05, r.uniform(8, 14)), (r.uniform(1, 4), 0.04, 0.12), rot(UP, r.uniform(1.2, 1.9)), DARK)
    return g


def far():
    """A plain hull for the horizon."""
    g = Geo(16)
    xs = np.linspace(-HALF, HALF, 15)
    for side in (-1, 1):
        for a, b in zip(xs, xs[1:]):
            wa, wb = side * float(width(a)), side * float(width(b))
            for y0, y1, m in ((-1, RED_TO, "ship_red"), (RED_TO, DECK, "ship_black")):
                p = [v3(a, y0, wa), v3(b, y0, wb), v3(b, y1, wb), v3(a, y1, wa)]
                g.quad(m, *(p if side > 0 else [p[1], p[0], p[3], p[2]]))
    for a, b in zip(xs, xs[1:]):
        wa, wb = float(width(a)), float(width(b))
        g.quad("ship_deck", v3(a, DECK, wa), v3(b, DECK, wb), v3(b, DECK, -wb), v3(a, DECK, -wa))
    for x, side in ((-HALF, -1), (HALF, 1)):
        w = float(width(x))
        p = [v3(x, -1, w), v3(x, -1, -w), v3(x, DECK, -w), v3(x, DECK, w)]
        g.quad(RUST, *(p if side > 0 else p[::-1]), col=(0.3, 0.3, 0.3, 1))
    for k, (l, h) in enumerate(((18, 3), (15, 3), (13, 3), (10, 3))):
        g.box("ship_white", (-36, DECK + 1.5 + k * 3, 0), (l, h, 17 - k * 2))
    g.lathe("ship_red", [(2, 0), (2, 6), (0, 6)], 12, (-41, DECK + 9, 0))
    return g


def make():
    fore = end_deck(HOLD[1], HALF - 1.2, HOLD[1])
    foredeck_gear(fore)
    aft = end_deck(-HALF + 1.2, HOLD[0], HOLD[0])
    port = wall(-1, -HALF, HALF, (31, 32))
    star_aft = wall(1, -HALF, GAP[0], (33, None))
    star_fore = wall(1, GAP[1], HALF, (None, 34))
    for x, s in ((HOLD[0], 41), (HOLD[1], 43), (-44.0, 45)):
        bulkhead_side(port, x, -1, seed=s)
        bulkhead_side(star_aft if x < 0 else star_fore, x, 1, seed=s + 1)
    return {"port": port, "star_aft": star_aft, "star_fore": star_fore, "star_mid": starboard_mid(),
            "plate_a": plate(GAP[0], GAP_MID, 21), "plate_b": plate(GAP_MID, GAP[1], 22), "cuts": cut_marks(),
            "deck_aft": aft, "deck_fore": fore, "beams": beams(), "scar": scar(), "far": far()}
