"""Street furniture, plants, wrecked cars and litter for Old Town."""
import bmesh
import numpy as np
from geo import Geo, UP, WHITE, lin, rot, unit, v3

PAINT = "painted_metal"
IRON = lin(56, 60, 58)


def lamp():
    """Curved post; the arm reaches along -Z, 7 m tall."""
    g = Geo(1)
    g.lathe(PAINT, [(0.24, 0.0), (0.24, 0.12), (0.17, 0.2), (0.15, 0.85), (0.18, 0.9), (0.1, 1.0)], 12, (0, 0, 0), IRON)
    pts = [v3(0, y, 0) for y in (0.95, 3.0, 5.2)]
    pts += [v3(0, 5.2 + 1.5 * np.sin(a), -1.5 * (1 - np.cos(a))) for a in np.linspace(0.25, 1.5, 8)]
    pts.append(v3(0, 6.72, -2.5))
    g.tube(PAINT, pts, [0.085, 0.075, 0.066] + [0.055] * 9, 9, IRON)
    g.box(PAINT, (0, 6.74, -2.75), (0.3, 0.12, 0.95), None, IRON)
    g.box("glass_dark", (0, 6.665, -2.8), (0.22, 0.05, 0.72), None, (2.6, 2.5, 2.2, 1))
    return g


def _branch(g, r, p, d, ln, rad, level, tips):
    pts, rs = [p], [rad]
    n = 5
    for k in range(n):
        d = unit(d + r.normal(0, 0.14, 3) + UP * 0.07)
        p = p + d * ln / n
        pts.append(p)
        rs.append(rad * (1 - 0.5 * (k + 1) / n))
    g.tube("bark", pts, rs, 9 if level == 0 else (6 if level == 1 else 4), WHITE, False)
    if level >= 2:
        tips += [(pts[3], d), (pts[5], d)]
        return
    if level == 1:
        tips.append((pts[4], d))
    for k in range(r.integers(4, 6) if level == 0 else 4):
        a = r.uniform(0, 2 * np.pi) if level else k * 1.35 + r.uniform(-0.3, 0.3)
        side = unit(np.cross(d, UP if abs(d[1]) < 0.9 else v3(1, 0, 0)))
        out = rot(d, a) @ side
        nd = unit(d * r.uniform(0.35, 0.8) + out * r.uniform(0.6, 1.0) + UP * 0.12)
        start = pts[-1] if k < 2 else pts[r.integers(3, 5)]
        _branch(g, r, start, nd, ln * r.uniform(0.55, 0.78), rs[-1] * 0.8, level + 1, tips)


def tree(seed, height, cards, size):
    g = Geo(seed)
    r = np.random.default_rng(seed)
    tips = []
    _branch(g, r, v3(0, -0.1, 0), unit(v3(r.normal(0, 0.1), 1, r.normal(0, 0.1))), height * 0.42, height * 0.032, 0, tips)
    pos = np.array([t[0] for t in tips])
    mid = pos.mean(0)
    span = np.abs(pos - mid).max(0) + size * 0.5
    leaves(g, r, tips, mid, span, cards, size)
    return g


def leaves(g, r, tips, mid, span, cards, size):
    for k in range(cards):
        p, d = tips[k % len(tips)]
        p = p + r.normal(0, size * 0.38, 3)
        out = unit((p - mid) / span)
        depth = np.clip(np.linalg.norm((p - mid) / span), 0, 1)
        up = unit(d * 0.5 + out * 0.6 + r.normal(0, 0.45, 3) + UP * 0.25)
        side = unit(np.cross(up, r.normal(0, 1, 3)))
        s = size * r.uniform(0.75, 1.25)
        q = r.integers(0, 4)
        ox, oy = (q % 2) * 0.5, (q // 2) * 0.5
        # Shade by the crown's round form, not by each card.
        nr = [unit(out * 1.0 + r.normal(0, 0.18, 3) + UP * 0.35)] * 4
        dry = r.uniform(0, 1) ** 2
        lit = float(np.clip(0.25 + depth * 0.6 + 0.25 * (p[1] - mid[1]) / span[1], 0.15, 1.0))
        c0, c1 = (dry, 0.3, lit * 0.8, 1), (dry, 1.0, lit, 1)
        a, b = p - side * s * 0.5, p + side * s * 0.5
        # Folded down the middle for body.
        fold = np.cross(side, up) * s * 0.12
        m0, m1 = p + fold, p + up * s + fold
        uv = [(ox + 0.004, oy + 0.496), (ox + 0.25, oy + 0.496), (ox + 0.25, oy + 0.004), (ox + 0.004, oy + 0.004)]
        g.quad("foliage", a, m0, m1, a + up * s, uv, [c0, c0, c1, c1], nr)
        uv = [(ox + 0.25, oy + 0.496), (ox + 0.496, oy + 0.496), (ox + 0.496, oy + 0.004), (ox + 0.25, oy + 0.004)]
        g.quad("foliage", m0, b, b + up * s, m1, uv, [c0, c0, c1, c1], nr)


def shrub(seed, size, cards):
    g = Geo(seed)
    r = np.random.default_rng(seed)
    tips = []
    for k in range(9):
        a = r.uniform(0, 2 * np.pi)
        d = unit(v3(np.cos(a) * 0.7, r.uniform(0.6, 1.2), np.sin(a) * 0.7))
        g.tube("bark", [v3(0, 0, 0), d * size * 0.5, d * size * 0.9 + UP * 0.05], [0.03, 0.02, 0.01], 4, WHITE, False)
        tips += [(d * size * 0.45, d), (d * size * 0.8, d)]
    leaves(g, r, tips, v3(0, size * 0.35, 0), v3(size, size, size), cards, size * 0.6)
    return g


def grass(seed, blades, height, spread, dry):
    g = Geo(seed)
    r = np.random.default_rng(seed)
    for _ in range(blades):
        a, q = r.uniform(0, 2 * np.pi), spread * r.random() ** 0.7
        p = v3(np.cos(a) * q, -0.02, np.sin(a) * q)
        lean = unit(v3(np.cos(a), 0, np.sin(a)) + r.normal(0, 0.5, 3) * v3(1, 0, 1))
        h = height * r.uniform(0.45, 1.15)
        b = r.uniform(0.15, 0.6) * h
        w = r.uniform(0.008, 0.016)
        side = np.cross(lean, UP) * w
        t = r.random()
        base, tip = np.array([0.055, 0.06, 0.022]), np.array([0.30, 0.25, 0.115]) if t < dry else np.array([0.16, 0.19, 0.062])
        c0, c1, c2 = tuple(base) + (1,), tuple((base + tip) / 2) + (1,), tuple(tip * r.uniform(0.8, 1.2)) + (1,)
        m = p + UP * h * 0.6 + lean * b * 0.35
        e = p + UP * h * (1 - 0.25 * b / h) + lean * b
        n = [unit(UP + lean * 0.4)] * 4
        g.quad("grass", p - side, p + side, m + side * 0.8, m - side * 0.8, [(0, 0), (1, 0), (1, 0.6), (0, 0.6)], [c0, c0, c1, c1], n)
        g.tri("grass", [m - side * 0.8, m + side * 0.8, e], [(0, 0.6), (1, 0.6), (0.5, 1)], [c1, c1, c2], n[:3])
    return g


def _slab(poly, x0, x1, bevel, taper=None, segs=2):
    """Extrude a side profile [(z, y)] across the car and round its edges."""
    bm = bmesh.new()
    rows = []
    for x in (x0, x1):
        rows.append([bm.verts.new((x * (taper(y) if taper else 1.0), y, z)) for z, y in poly])
    n = len(poly)
    sides = [bm.faces.new(rows[0]), bm.faces.new(rows[1][::-1])]
    for k in range(n):
        bm.faces.new((rows[0][k], rows[1][k], rows[1][(k + 1) % n], rows[0][(k + 1) % n])[::-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    edges = list({e for f in sides for e in f.edges})
    bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=segs, profile=0.6, affect="EDGES", clamp_overlap=True)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    for f in bm.faces:
        f.smooth = len(f.verts) == 4 and f.calc_area() < 0.6
    bm.normal_update()
    return bm


def _arch(z, r, y0=0.3):
    return [(z + np.cos(a) * r, y0 + np.sin(a) * r) for a in np.linspace(0.0, np.pi, 9)]


def _wheel(g, at, flat, steer=0.0):
    t = rot(UP, steer) @ rot((0, 0, 1), np.pi / 2)
    w = Geo(1)
    w.lathe(PAINT, [(0.18, -0.11), (0.29, -0.12), (0.335, -0.08), (0.335, 0.08), (0.29, 0.12), (0.18, 0.11)], 18, (0, 0, 0), (0.03, 0.029, 0.028, 1))
    w.lathe("rust_metal", [(0.0, -0.05), (0.18, -0.08), (0.18, -0.11)], 14, (0, 0, 0), lin(170, 160, 150))
    w.lathe("rust_metal", [(0.18, 0.11), (0.18, 0.08), (0.0, 0.05)], 14, (0, 0, 0), lin(170, 160, 150))
    g.add(w, (at[0], at[1] - (0.05 if flat else 0), at[2]), t)


def wreck(kind, colour, seed):
    """An invented saloon or pickup, stripped and rusting. Faces -Z."""
    g = Geo(seed)
    r = np.random.default_rng(seed)
    dark = (0.03, 0.03, 0.032, 1)
    fz, bz = -1.36, 1.38
    body = [(-2.18, 0.42), (-2.2, 0.66), (-2.1, 0.80), (-0.95, 0.93), (-0.75, 0.95)]
    if kind == "saloon":
        body += [(1.25, 0.98), (2.0, 0.95), (2.17, 0.88), (2.2, 0.45), (2.12, 0.34)]
    else:
        body += [(0.55, 0.98), (2.3, 0.98), (2.32, 0.5), (2.3, 0.42)]
        bz = 1.45
    body += _arch(bz, 0.40) + _arch(fz, 0.40) + [(-2.1, 0.32)]
    bm = _slab(body[::-1], -0.88, 0.88, 0.06)
    g.add_bmesh(bm, PAINT, colour)
    bm.free()
    g.box(PAINT, (0, 0.42, 0), (1.3, 0.36, 3.9), None, dark)

    def tum(y):
        return 1.0 - 0.24 * np.clip((y - 0.95) / 0.48, 0, 1)

    cab = [(-0.80, 0.93), (-0.12, 1.40), (0.05, 1.43), (0.75, 1.42), (0.92, 1.38), (1.55, 0.95)] if kind == "saloon" else \
          [(-0.80, 0.93), (-0.15, 1.46), (0.0, 1.49), (0.42, 1.48), (0.52, 1.42), (0.60, 0.95)]
    bm = _slab(cab[::-1], -0.79, 0.79, 0.045, tum)
    g.add_bmesh(bm, PAINT, colour)
    bm.free()
    glass = (0.35, 0.35, 0.36, 1)

    def pane(a, b, c, d, col=glass):
        g.quad("glass_dark", a, b, c, d, None, col)

    top = 1.33 if kind == "saloon" else 1.39
    zt = -0.22
    for sx in (-1, 1):
        def side(z, y):
            return v3(sx * (0.79 * tum(y) + 0.006), y, z)
        panels = [((-0.56, 0.99), (0.12, 0.99), (0.12, top), (zt + 0.08, top)),
                  ((0.2, 0.99), (0.95 if kind == "saloon" else 0.48, 0.99), (0.80 if kind == "saloon" else 0.44, top), (0.2, top))]
        if kind == "saloon":
            panels.append(((1.02, 0.99), (1.36, 0.99), (0.95, 1.29), (0.88, 1.31)))
        for p in panels:
            q = [side(*k) for k in p]
            pane(*(q[::-1] if sx > 0 else q))
        # Door seams.
        for z in ((-0.68, 0.16, 1.0) if kind == "saloon" else (-0.68, 0.5)):
            g.box(PAINT, (sx * 0.881, 0.66, z), (0.004, 0.5, 0.014), None, dark)
        g.box(PAINT, (sx * 0.885, 0.84, 0.05), (0.01, 0.03, 0.13), None, dark)
        g.box(PAINT, (sx * 0.885, 0.40, 0.0), (0.012, 0.07, 1.9), None, dark)
    w0, w1 = 0.69, 0.56
    pane(v3(w0, 0.985, -0.735), v3(-w0, 0.985, -0.735), v3(-w1, top, -0.23), v3(w1, top, -0.23))
    if kind == "saloon":
        pane(v3(-w0, 1.0, 1.50), v3(w0, 1.0, 1.50), v3(w1, 1.33, 1.01), v3(-w1, 1.33, 1.01))
    else:
        pane(v3(-w0, 1.02, 0.60), v3(w0, 1.02, 0.60), v3(w1, 1.38, 0.54), v3(-w1, 1.38, 0.54))
        g.box(PAINT, (0, 0.985, 1.45), (1.5, 0.01, 1.6), None, dark)
        g.box("rubble", (0.1, 0.97, 1.5), (1.2, 0.18, 1.1), None)
        g.box(PAINT, (0, 1.0, 2.29), (1.6, 0.06, 0.06), None, colour)
        for sx in (-1, 1):
            g.box(PAINT, (sx * 0.82, 1.02, 1.45), (0.07, 0.08, 1.7), None, colour)
    # Bonnet and boot lines, bumpers, lamps, grille.
    g.box(PAINT, (0, 0.882, -1.42), (1.42, 0.008, 1.1), rot((1, 0, 0), -0.107), tuple(np.array(colour[:3]) * 0.86) + (1.0,))
    for z, y in ((-2.24, 0.48), (2.24 if kind == "saloon" else 2.36, 0.5)):
        g.box("rust_metal", (0, y, z), (1.74, 0.14, 0.1), None, lin(190, 186, 180))
    g.box(PAINT, (0, 0.67, -2.19), (1.0, 0.16, 0.05), None, dark)
    for sx in (-1, 1):
        g.box("glass_dark", (sx * 0.66, 0.68, -2.185), (0.24, 0.15, 0.06), None, (2.2, 2.1, 1.9, 1))
        g.box("glass_dark", (sx * 0.68, 0.74, 2.18 if kind == "saloon" else 2.31), (0.26, 0.13, 0.05), None, (1.6, 0.3, 0.24, 1))
    for sx in (-1, 1):
        for z in (fz, bz):
            if r.random() < 0.8:
                _wheel(g, (sx * 0.78, 0.335, z), r.random() < 0.6, r.normal(0, 0.12) if z == fz else 0)
            else:
                g.box("rust_metal", (sx * 0.7, 0.16, z), (0.3, 0.32, 0.3))
    return g


def barrel(colour):
    g = Geo(5)
    prof = [(0.0, 0.0), (0.285, 0.0), (0.295, 0.02), (0.285, 0.04), (0.285, 0.28), (0.302, 0.3), (0.285, 0.32), (0.285, 0.57),
            (0.302, 0.59), (0.285, 0.61), (0.285, 0.85), (0.297, 0.87), (0.285, 0.885), (0.27, 0.885), (0.27, 0.86), (0.0, 0.86)]
    g.lathe(PAINT, prof, 18, (0, -0.44, 0), colour, False)
    g.lathe("rust_metal", [(0.04, 0.42), (0.04, 0.45), (0.0, 0.45)], 8, (0.14, 0, 0.05))
    return g


def dumpster():
    g = Geo(6)
    c, d = lin(74, 98, 84), lin(52, 60, 56)
    for sx in (-1, 1):
        g.box(PAINT, (sx * 1.0, 0.75, 0), (0.05, 1.1, 1.2), None, c)
    g.box(PAINT, (0, 0.7, 0.62), (2.05, 1.0, 0.05), rot((1, 0, 0), 0.08), c)
    g.box(PAINT, (0, 0.8, -0.62), (2.05, 1.2, 0.05), None, c)
    g.box("rubble", (0, 0.95, 0), (1.9, 0.3, 1.15))
    for x in np.linspace(-0.85, 0.85, 5):
        g.box(PAINT, (x, 0.7, 0.67), (0.06, 0.95, 0.05), rot((1, 0, 0), 0.08), c)
    g.box(PAINT, (0, 1.2, 0.68), (2.12, 0.09, 0.09), None, d)
    g.box(PAINT, (0.52, 1.62, -0.86), (1.0, 0.05, 1.1), rot((1, 0, 0), 1.25), d)
    g.box(PAINT, (-0.5, 1.42, 0.0), (1.0, 0.05, 1.3), rot((1, 0, 0), 0.06), d)
    for sx in (-1, 1):
        g.box(PAINT, (sx * 0.8, 0.1, 0.4), (0.1, 0.2, 0.2), None, d)
        g.box(PAINT, (sx * 0.8, 0.1, -0.4), (0.1, 0.2, 0.2), None, d)
    return g


def fence():
    """Hoarding, 4 m."""
    g = Geo(7)
    r = g.r
    for x in (-1.95, 0, 1.95):
        g.box("wood_boards", (x, 1.0, -0.07), (0.1, 2.1, 0.1), None, lin(180, 162, 140))
    for y in (0.4, 1.6):
        g.box("wood_boards", (0, y, -0.03), (4.0, 0.1, 0.05), None, lin(180, 162, 140))
    x = -1.95
    while x < 1.85:
        w = r.uniform(0.15, 0.2)
        if r.random() > 0.08:
            h = r.uniform(1.75, 2.05)
            g.box("wood_boards", (x + w / 2, h / 2 + 0.05, 0.015), (w - 0.012, h, 0.025), rot((0, 0, 1), r.normal(0, 0.012)),
                  lin(*(np.array([204, 192, 176]) * r.uniform(0.75, 1.15))))
        x += w
    return g


def tyre():
    g = Geo(8)
    prof = [(0.2, 0.02), (0.3, 0.0), (0.345, 0.04), (0.345, 0.17), (0.3, 0.21), (0.2, 0.19), (0.2, 0.02)]
    g.lathe(PAINT, prof, 16, (0, 0, 0), (0.032, 0.031, 0.03, 1))
    return g


def pallet():
    g = Geo(9)
    for x in (-0.5, 0, 0.5):
        g.box("wood_boards", (x, 0.07, 0), (0.1, 0.1, 1.0), None, lin(170, 146, 116))
    for z in np.linspace(-0.45, 0.45, 6):
        g.box("wood_boards", (g.r.normal(0, 0.01), 0.13, z), (1.2, 0.022, 0.11), rot(UP, g.r.normal(0, 0.02)), lin(184, 160, 128))
    return g


def crate():
    g = Geo(10)
    c = lin(176, 148, 112)
    g.box("wood_boards", (0, 0.4, 0), (0.92, 0.74, 0.72), None, lin(130, 106, 82))
    for y in np.linspace(0.08, 0.72, 5):
        for sz in (-1, 1):
            g.box("wood_boards", (0, y, sz * 0.37), (0.98, 0.13, 0.025), None, c)
        for sx in (-1, 1):
            g.box("wood_boards", (sx * 0.475, y, 0), (0.025, 0.13, 0.74), None, c)
    for sx in (-1, 1):
        for sz in (-1, 1):
            g.box("wood_boards", (sx * 0.47, 0.4, sz * 0.39), (0.09, 0.8, 0.03), None, c)
    return g


def manhole():
    g = Geo(11)
    c = lin(120, 116, 112)
    g.lathe("rust_metal", [(0.36, 0.0), (0.36, 0.012), (0.32, 0.014), (0.32, 0.006), (0.0, 0.007)], 24, (0, 0, 0), c)
    for a in range(-3, 4):
        w = 2 * np.sqrt(max(0.3 ** 2 - (a * 0.085) ** 2, 0.001))
        g.box("rust_metal", (0, 0.009, a * 0.085), (w, 0.008, 0.035), None, c, "b")
    return g


def drain():
    g = Geo(12)
    g.box("rust_metal", (0, 0.0, 0), (0.42, 0.012, 0.62), None, (0.05, 0.05, 0.05, 1), "b")
    for z in np.linspace(-0.27, 0.27, 9):
        g.box("rust_metal", (0, 0.008, z), (0.38, 0.014, 0.032), None, lin(130, 124, 118), "b")
    for x in (-0.2, 0.2):
        g.box("rust_metal", (x, 0.008, 0), (0.035, 0.016, 0.62), None, lin(130, 124, 118), "b")
    return g


def hydrant():
    g = Geo(13)
    c = lin(150, 74, 58)
    g.lathe(PAINT, [(0.17, 0), (0.17, 0.05), (0.11, 0.07), (0.11, 0.5), (0.15, 0.52), (0.15, 0.57), (0.12, 0.6), (0.08, 0.7), (0.03, 0.73), (0.03, 0.79), (0, 0.79)], 12, (0, 0, 0), c)
    for t in (rot((0, 0, 1), np.pi / 2), rot((0, 0, 1), -np.pi / 2), rot((1, 0, 0), np.pi / 2)):
        q = Geo(1)
        q.lathe(PAINT, [(0.06, 0.08), (0.06, 0.16), (0.075, 0.17), (0.075, 0.21), (0, 0.21)], 8, (0, 0, 0), c)
        g.add(q, (0, 0.38, 0), t)
    return g


def make_all():
    return {
        "lamp": {"lamp": lamp()},
        "drops": drops(),
        "plants": {
            "tree_a": tree(21, 7.0, 330, 1.15), "tree_b": tree(24, 5.6, 270, 1.05), "shrub": shrub(23, 0.95, 46),
            "grass_a": grass(31, 24, 0.42, 0.26, 0.6), "grass_b": grass(32, 15, 0.62, 0.18, 0.85),
        },
        "wrecks": {
            "saloon": wreck("saloon", lin(150, 156, 154), 41), "saloon_b": wreck("saloon", lin(136, 122, 104), 43),
            "pickup": wreck("pickup", lin(158, 146, 122), 42),
        },
        "street": {
            "barrel": barrel(lin(86, 100, 104)), "dumpster": dumpster(), "fence": fence(), "tyre": tyre(),
            "pallet": pallet(), "crate": crate(), "manhole": manhole(), "drain": drain(), "hydrant": hydrant(), "barrier": barrier(),
        },
    }


def _plate(g, outline, z, colour):
    """A flat cut-out from an (x, y) outline, facing away from the board."""
    bm = bmesh.new()
    front = [bm.verts.new((x, y, z)) for x, y in outline]
    f = bm.faces.new(front)
    bmesh.ops.triangulate(bm, faces=[f])
    bm.normal_update()
    if sum(q.normal.z for q in bm.faces) * z < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    bm.normal_update()
    g.add_bmesh(bm, PAINT, colour)
    bm.free()


def _round(cx, cy, r, n=18, a0=0.0, a1=2 * np.pi):
    return [(cx + np.cos(a) * r, cy + np.sin(a) * r) for a in np.linspace(a0, a1, n, endpoint=a1 - a0 < 6.2)]


ICONS = {
    # Key, boot and cup: what the shop sold, no names needed.
    "sign_key": (lin(46, 76, 128), [
        _round(-0.52, 0.0, 0.3), [(-0.26, -0.06), (0.8, -0.06), (0.8, 0.06), (-0.26, 0.06)],
        [(0.46, -0.32), (0.58, -0.32), (0.58, 0.0), (0.46, 0.0)], [(0.66, -0.26), (0.8, -0.26), (0.8, 0.0), (0.66, 0.0)]]),
    "sign_boot": (lin(142, 50, 38), [
        [(-0.36, 0.48), (-0.40, -0.14), (-0.42, -0.40), (0.60, -0.40), (0.62, -0.22), (0.44, -0.10), (0.12, -0.02), (0.06, 0.48)],
        [(-0.44, -0.50), (0.64, -0.50), (0.64, -0.43), (-0.44, -0.43)]]),
    "sign_cup": (lin(40, 92, 66), [
        [(-0.55, 0.22), (-0.44, -0.2), (-0.26, -0.36), (0.18, -0.36), (0.36, -0.2), (0.47, 0.22)],
        _round(0.44, 0.0, 0.26, 10, -1.4, 1.5) + _round(0.44, 0.0, 0.16, 10, -1.4, 1.5)[::-1],
        [(-0.62, -0.5), (0.54, -0.5), (0.46, -0.41), (-0.54, -0.41)]]),
}


def sign(name):
    """A framed board, 2.4 by 1.5 m, centred on the origin and facing +Z and -Z."""
    colour, shapes = ICONS[name]
    g = Geo(51)
    cream = lin(226, 208, 168)
    g.box(PAINT, (0, 0, 0), (2.3, 1.4, 0.07), None, colour)
    for y in (-0.72, 0.72):
        g.box(PAINT, (0, y, 0), (2.44, 0.09, 0.13), None, IRON)
    for x in (-1.18, 1.18):
        g.box(PAINT, (x, 0, 0), (0.09, 1.44, 0.13), None, IRON)
    for z, flip in ((0.045, 1), (-0.045, -1)):
        for sh in shapes:
            _plate(g, [(x * 1.12 * flip, y * 1.12) for x, y in sh], z, cream)
        for y in (-0.62, 0.62):
            g.box(PAINT, (0, y, z), (2.1, 0.025, 0.006), None, cream)
    for x in (-0.8, 0.8):
        g.box(PAINT, (x, 0.82, 0), (0.05, 0.14, 0.05), None, IRON)
    return g


def sign_post():
    """Gallows post: the arm reaches along -Z and the board hangs 5.3 m up, 2 m out."""
    g = Geo(52)
    g.lathe(PAINT, [(0.2, 0.0), (0.2, 0.15), (0.12, 0.25), (0.1, 6.4), (0.13, 6.42), (0.0, 6.6)], 10, (0, 0, 0), IRON)
    g.box(PAINT, (0, 6.2, -1.6), (0.09, 0.09, 3.3), None, IRON)
    g.tube(PAINT, [(0, 5.1, 0), (0, 5.75, -0.35), (0, 6.17, -1.1)], 0.035, 6, IRON, False)
    for z in (-1.2, -2.8):
        g.box(PAINT, (0, 6.1, z), (0.04, 0.16, 0.04), None, IRON)
    return g


def drops():
    out = {name: sign(name) for name in ICONS}
    out["sign_post"] = sign_post()
    out["drum"] = barrel(lin(150, 62, 44))
    return out


def barrier():
    """Cast concrete road barrier, 3 m, scuffed along the top."""
    g = Geo(61)
    half = [(0.30, 0.0), (0.30, 0.09), (0.17, 0.32), (0.10, 0.80), (0.08, 0.84)]
    prof = [(-x, y) for x, y in half] + [(x, y) for x, y in half[::-1]]
    run = 0.0
    for (z0, y0), (z1, y1) in zip(prof, prof[1:]):
        ln = np.hypot(z1 - z0, y1 - y0)
        a = [v3(-1.48, y0, z0), v3(1.48, y0, z0), v3(1.48, y1, z1), v3(-1.48, y1, z1)]
        shade = (1.0, 1.0, 1.0, 0.7 if min(y0, y1) < 0.1 else 1.0)
        g.quad("concrete", *a[::-1], uv=[(-1.48, -run - ln), (1.48, -run - ln), (1.48, -run), (-1.48, -run)], col=shade)
        run += ln
    for x in (-1.48, 1.48):
        pts = [v3(x, y, z) for z, y in (prof if x > 0 else prof[::-1])]
        for k in range(1, len(pts) - 1):
            tri = [pts[0], pts[k], pts[k + 1]]
            g.tri("concrete", tri, [(p[2], -p[1]) for p in tri])
    for x in (-0.8, 0.8):
        g.box(PAINT, (x, 0.86, 0), (0.12, 0.05, 0.03), None, IRON)
    return g
