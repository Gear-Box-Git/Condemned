"""The control tower: a ribbed concrete shaft with a glass cab, cut into the parts it breaks
into. Origin at the base, y up the shaft. It falls toward -Z."""
import numpy as np
from geo import Geo, UP, WHITE, lin, rot, unit, v3
from air_kit import BLACK, CONCRETE, GLASS, PAINT, RUST, STEEL, Tube, bars, lump, ragged

SHAFT = CONCRETE  # the map gives shaft parts a copy with a crack mask
TOP = 26.0
CELL = 0.4
COLS = 48
ROWS = int(TOP / CELL)
AROUND = 12.0
CUTS = {"stump": 3.0, "low": 17.6, "crush": 22.6, "high": 99.0}
DECK = 26.0
SIDES = 12
PANELS = 9
MULLION = lin(168, 66, 44)
PALE = lin(226, 208, 182)
FELT = lin(92, 88, 84)


def radius(y):
    # Straight for most of its height, flaring into the deck.
    r = 2.62 - 0.3 * min(y / 20.0, 1.0)
    return r + 1.5 * max((y - 23.4) / 2.6, 0.0) ** 1.7


def rib(a):
    """Twelve flat ribs with grooves between them."""
    k = (a / (2 * np.pi) * SIDES + 0.25) % 1.0
    return 0.0 if k < 0.5 else -0.2


def point(row, a, inner):
    y = row * CELL
    r = radius(y) + (rib(a) * (1.0 if 3.6 < y < 23.2 else 0.0) if not inner else -0.5)
    return v3(np.sin(a) * r, y, np.cos(a) * r), (a / (2 * np.pi) * AROUND, -y)


def tube():
    r = np.random.default_rng(12)
    t = Tube(ROWS, COLS, point, 5, 0.32)
    ends = [int(y / CELL) + (ragged(r, COLS, 0.5, CELL) if y < TOP else 0) for y in CUTS.values()]
    t.cut(list(CUTS), ends)
    # The part that lands between runway and apron shatters into curved panels.
    seeds = [(r.uniform(17.4, 22.8), (k + r.uniform(0.1, 0.9)) / PANELS * COLS * 2 % COLS) for k in range(PANELS)]
    for row, c in zip(*np.where(t.own == "crush")):
        d = [np.hypot(row * CELL - sy, min(abs(c - sc), COLS - abs(c - sc)) * 0.32) + r.random() * 0.3 for sy, sc in seeds]
        t.own[row, c] = "panel_%d" % int(np.argmin(d))
    # Knocked out by the second charge, on the side it falls toward and round to the cars.
    for row, c in zip(*np.where(t.own == "low")):
        off = (c - COLS * 0.60 + COLS / 2) % COLS - COLS / 2
        if np.hypot(off * 0.32 / 1.9, (row * CELL - 4.6) / 1.1) + r.random() * 0.3 < 1.0:
            t.own[row, c] = "plug"
    return t


def torn(t, part, end):
    """Places along a part's broken end for bars to stick out of."""
    spots = []
    for c in range(0, COLS, 2):
        rows = np.where(t.own[:, c] == part)[0]
        if len(rows):
            row = rows.max() + 1 if end > 0 else rows.min()
            p, _ = point(row, (c + 0.5) / COLS * 2 * np.pi, False)
            q, _ = point(row, (c + 0.5) / COLS * 2 * np.pi, True)
            spots.append(((p + q) / 2, UP * float(end)))
    return spots


def ring(rad, y, k, turn=0.0):
    a = (k + turn) / SIDES * 2 * np.pi
    return v3(np.sin(a) * rad, y, np.cos(a) * rad)


def prism(g, mat, rows, col=WHITE):
    """Flat-sided turned shape with SIDES sides from (radius, y) pairs."""
    for (r0, y0), (r1, y1) in zip(rows, rows[1:]):
        for k in range(SIDES):
            g.quad(mat, ring(r0, y0, k), ring(r0, y0, k + 1), ring(r1, y1, k + 1), ring(r1, y1, k), col=col)


def cab(down):
    """Deck, canted glass, roof. The fallen one has lost its glass and its roof has slid."""
    g = Geo(31)
    r = np.random.default_rng(9)
    prism(g, CONCRETE, [(3.6, DECK - 0.5), (5.3, DECK), (5.3, DECK + 0.45), (4.3, DECK + 0.5), (4.3, DECK + 0.4), (0.0, DECK + 0.4)], PALE)
    prism(g, CONCRETE, [(4.05, DECK + 0.4), (4.1, DECK + 1.15), (3.8, DECK + 1.15), (3.7, DECK + 0.4)], PALE)
    prism(g, RUST, [(4.02, DECK + 1.15), (4.18, DECK + 1.15), (4.18, DECK + 1.27), (3.98, DECK + 1.27)])
    top = DECK + (2.75 if down else 3.7)
    y0, y1, r0, r1 = DECK + 1.27, top, 4.05, 4.75
    slip = v3(0.5, 0.0, 0.25) if down else v3(0, 0, 0)
    for k in range(SIDES):
        a, b = ring(r0, y0, k), ring(r0, y0, k + 1)
        c, d = ring(r1, y1, k + 1) + slip, ring(r1, y1, k) + slip
        if down and k in (1, 5, 6, 9):  # snapped mullions
            m = a + (d - a) * r.uniform(0.3, 0.6)
            g.tube(PAINT, [a, m, m + unit(v3(*r.normal(size=3))) * 0.7], 0.07, 5, MULLION, False)
        else:
            bend = (a + d) / 2 + (v3(*r.normal(0, 0.16, 3)) if down else 0)
            g.tube(PAINT, [a, bend, d], 0.075, 5, MULLION, False)
        if not down:
            shade = 0.5 + 0.25 * r.random()
            if k in (4, 11):  # broken panes: only a jagged foot is left
                m, n = a + (d - a) * 0.3, b + (c - b) * 0.18
                g.quad(GLASS, a, b, n, m, col=(shade, shade, shade, 1))
            else:
                g.quad(GLASS, a, b, c, d, col=(shade, shade, shade * 1.05, 1))
            m0, m1 = (a + b) / 2, (c + d) / 2
            g.tube(PAINT, [m0, m1], 0.035, 4, MULLION, False)
        elif k % 3 == 0:
            m = a + (d - a) * 0.22
            g.quad(GLASS, a, b, b + (c - b) * 0.1, m, col=(0.6, 0.6, 0.6, 1))
    if down:  # blinds, ceiling and partitions pressed into the window line
        for k in range(SIDES * 3):
            a = (k + r.uniform(-0.4, 0.4)) / (SIDES * 3) * 2 * np.pi
            out, side = v3(np.sin(a), 0, np.cos(a)), v3(np.cos(a), 0, -np.sin(a))
            foot = out * r.uniform(3.5, 4.2) + UP * (DECK + r.uniform(0.7, 1.4))
            head = out * r.uniform(3.6, 4.6) + UP * (top - r.uniform(0.0, 0.5)) + side * r.uniform(-0.6, 0.6)
            w = side * r.uniform(0.3, 0.75)
            tone = [lin(58, 54, 50), lin(120, 112, 102), lin(40, 38, 38), lin(150, 138, 122)][r.integers(4)]
            mat = CONCRETE if k % 3 == 0 else PAINT
            fold = (foot + head) / 2 + out * r.uniform(-0.5, 0.5)
            g.quad(mat, foot - w, foot + w, fold + w, fold - w, col=tone)
            g.quad(mat, fold - w, fold + w, head + w * 0.6, head - w, col=tone)
            g.quad(mat, fold - w, foot - w, foot + w, fold + w, col=tone) if k % 2 else None
    # What is inside: a ring of desks and a core, dark enough to read as a room.
    prism(g, PAINT, [(3.6, DECK + 0.4), (3.6, DECK + 1.3), (2.7, DECK + 1.35), (2.7, DECK + 0.4)], lin(96, 88, 78))
    g.lathe(CONCRETE, [(0.8, DECK + 0.4), (0.8, top + 0.1)], 10, (0, 0, 0), lin(120, 110, 100))
    roof = Geo(32)
    prism(roof, PAINT, [(0.0, top - 0.02), (5.0, top)], lin(70, 62, 54))
    prism(roof, CONCRETE, [(5.0, top), (5.45, top + 0.1), (5.45, top + 0.6), (5.2, top + 0.66)], PALE)
    # Felt laid in sheets, patched, with a wedge stove in on the fallen one.
    for k in range(SIDES):
        a, b = ring(5.2, top + 0.66, k), ring(5.2, top + 0.66, k + 1)
        tone = np.array(FELT[:3]) * r.uniform(0.75, 1.3)
        if down and k in (3, 4, 9):
            hole = UP * -0.35
            m, n = a * v3(0.62, 1, 0.62) + UP * 0.1, b * v3(0.55, 1, 0.55) + UP * 0.1
            roof.quad(PAINT, a, b, n + hole, m + hole * 1.6, col=lin(44, 40, 38))
            for j in range(3):
                f = a + (b - a) * (0.2 + 0.3 * j)
                roof.tube(RUST, [f, f * v3(0.78, 1, 0.78) + UP * r.uniform(0.0, 0.3), f * v3(0.6, 1, 0.6) + UP * r.uniform(-0.2, 0.5)], 0.035, 4, WHITE, False)
            a, b = m, n
        for f0, f1 in ((0.0, 0.5), (0.5, 0.97)):
            c0 = UP * (top + 0.95)
            shade = tuple(tone * r.uniform(0.88, 1.12)) + (1.0,)
            roof.quad(PAINT, a + (c0 - a) * f0, b + (c0 - b) * f0, b + (c0 - b) * f1, a + (c0 - a) * f1, col=shade)
    roof.box(RUST, (1.6, top + 1.2, -1.2), (1.6, 0.9, 1.2))
    roof.box(PAINT, (-1.8, top + 1.05, 1.0), (1.0, 0.5, 1.0), None, STEEL)
    if not down:
        for x, z, h in ((-0.6, 0.4, 4.2), (0.7, 0.9, 2.8), (2.4, 1.4, 2.0)):
            roof.tube(PAINT, [(x, top + 0.8, z), (x, top + 0.8 + h, z)], 0.05, 5, STEEL)
        roof.lathe(PAINT, [(0.0, 0.0), (0.7, 0.12), (1.1, 0.4), (1.02, 0.42), (0.6, 0.18), (0.0, 0.1)], 14, (-2.6, top + 1.5, -1.6), lin(196, 190, 180))
        for k in range(SIDES):
            p, q = ring(5.1, top + 1.5, k), ring(5.1, top + 1.5, k + 1)
            roof.tube(PAINT, [p, q], 0.03, 4, STEEL, False)
            roof.tube(PAINT, [ring(5.1, top + 0.6, k), p], 0.03, 4, STEEL, False)
    else:
        roof.tube(PAINT, [(-0.6, top + 0.8, 0.4), (-0.9, top + 1.9, 0.2), (-2.4, top + 2.3, -0.3)], 0.05, 5, STEEL)
        for k in (2, 3, 4, 8):
            p, q = ring(5.1, top + 1.2, k), ring(5.1, top + 1.0, k + 1)
            roof.tube(PAINT, [p, (p + q) / 2 + v3(*r.normal(0, 0.3, 3)), q], 0.03, 4, STEEL, False)
    g.add(roof, slip * 1.6, rot((0.6, 0, 1), 0.07) if down else None)
    # Walkway rail on the deck.
    for k in range(SIDES):
        if down and k % 3 != 1:
            continue
        p, q = ring(5.2, DECK + 1.4, k), ring(5.2, DECK + 1.4, k + 1)
        g.tube(PAINT, [p, q], 0.035, 4, MULLION, False)
        g.tube(PAINT, [ring(5.2, DECK + 0.4, k), p], 0.035, 4, MULLION, False)
    return g


def make():
    t = tube()
    r = np.random.default_rng(3)

    def look(i, j):
        groove = rib((j + 0.5) / COLS * 2 * np.pi) < -0.1 and 3.6 < i * CELL < 23.2
        low = i * CELL < 1.2
        return SHAFT, (0.93, 0.86, 0.76, 0.62 if groove else (0.6 if low else 1.0))

    raw, dark = (0.78, 0.74, 0.70, 1.0), (0.30, 0.28, 0.26, 1.0)
    out = {}
    for part in ("stump", "low", "high", "plug"):
        g = Geo(40)
        t.build(g, part, look, dark, raw, CONCRETE)
        out[part] = g
    bars(out["stump"], r, torn(t, "stump", 1), 0.9)
    bars(out["low"], r, torn(t, "low", 1), 1.3)
    bars(out["high"], r, torn(t, "high", -1), 1.2)
    # Plinth, door, and a run of dead lamps up one groove.
    out["stump"].box(CONCRETE, (0, 0.12, 0), (8.4, 0.3, 8.4), None, PALE)
    s = rot(UP, 0.4 + np.pi / 2)
    out["stump"].box(CONCRETE, s @ v3(0, 1.4, 2.6), (2.2, 2.6, 0.9), s, PALE)
    out["stump"].box(PAINT, s @ v3(0, 1.2, 3.07), (1.2, 2.1, 0.08), s, lin(120, 54, 40))
    # Bars seen through the hole the second charge makes.
    cage = Geo(44)
    for k in range(9):
        a = (0.60 + (k - 4) * 0.022) * 2 * np.pi
        x = r.normal(0, 0.12, 2)
        q = [v3(np.sin(a) * 2.35, y, np.cos(a) * 2.35) for y in (3.0, 4.0, 5.2, 6.2)]
        q[1] = q[1] * v3(1.06 + x[0], 1, 1.06 + x[0])
        q[2] = q[2] * v3(1.05 + x[1], 1, 1.05 + x[1])
        cage.tube(RUST, q, 0.035, 5, lin(196, 150, 120), False)
    out["cage"] = cage
    for k in range(PANELS):
        g = Geo(60 + k)
        t.build(g, "panel_%d" % k, look, dark, raw, CONCRETE)
        if not len(g):
            continue
        c = np.mean([np.mean(p, axis=0) for p in g.p], axis=0)
        g.p = [[q - c for q in p] for p in g.p]
        edge = v3(c[0], 0, c[2])
        if np.linalg.norm(edge) > 0.5:
            bars(g, r, [(v3(*r.uniform(-0.4, 0.4, 3)), unit(UP * r.choice([-1, 1]) + r.normal(0, 0.3, 3))) for _ in range(3)], 1.6)
        out["panel_%d" % k] = (g, tuple(c))
    out["cab"] = cab(False)
    out["cab_down"] = cab(True)
    for k in range(3):
        out["lump_%d" % k] = lump((0.5, 0.4, 0.42), 80 + k, CONCRETE, PALE)
    return out
