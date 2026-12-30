"""Everything made for Whiteout: log chalets, spruces, lumps of snow, the cable car and its
tower, what is left of them afterwards, piste poles and signs."""
import bpy  # noqa: F401  (first: it brings bmesh)
import bmesh
import numpy as np
from geo import Geo, UP, WHITE, lin, rot, unit, v3
import town_props

PAINT, RUST, WOOD, SNOW = "painted_metal", "rust_metal", "wood_boards", "snow"
LOG = lin(188, 122, 80)
LOG_DARK = lin(148, 94, 62)
TRIM = lin(160, 104, 70)
GREEN = lin(62, 118, 84)
RED = lin(196, 34, 26)
GREY = lin(128, 126, 124)
OXIDE = lin(150, 92, 78)
DARK = lin(44, 44, 46)
TOWER = 17.0


# Snow


def blob(g, r, at, size, turn=0.0, sides=9, rows=4, flat=0.0):
    """A rounded lump. `flat` squares it off, for blocks that broke from a crust."""
    c, s = np.cos(turn), np.sin(turn)
    wob = r.uniform(0.78, 1.18, (rows + 1, sides))
    ring = []
    for i in range(rows + 1):
        t = i / rows
        y = np.sin((t - 0.25) / 0.75 * np.pi / 2) if t > 0.25 else (t - 0.25) * 1.6
        w = np.sqrt(max(1 - max(y, 0) ** 2, 0.0)) if t > 0.25 else 1.0
        w = w * (1 - flat) + flat * (1.0 if t < 0.9 else 0.72)
        row = []
        for k in range(sides):
            a = (k + 0.5 * (i % 2)) / sides * 2 * np.pi
            q = wob[i, k] if 0 < i < rows else 1.0
            x, z = np.cos(a) * w * q * size[0], np.sin(a) * w * q * size[2]
            row.append(np.asarray(at) + v3(x * c - z * s, y * size[1] * (0.9 + 0.2 * r.random()), x * s + z * c))
        ring.append(row)
    top = np.mean(ring[-1], 0) + UP * size[1] * 0.04
    pts = []
    for i in range(rows):
        for k in range(sides):
            n = (k + 1) % sides
            pts.append((ring[i][n], ring[i][k], ring[i + 1][k]))
            pts.append((ring[i][n], ring[i + 1][k], ring[i + 1][n]))
    for k in range(sides):
        pts.append((ring[-1][(k + 1) % sides], ring[-1][k], top))
    soft(g, pts, SNOW)


def soft(g, tris, mat, col=WHITE, keep=0.35):
    """Triangles with averaged normals, bent back a little so facets still show."""
    acc = {}
    flat = []
    for t in tris:
        f = np.cross(t[1] - t[0], t[2] - t[0])
        flat.append(unit(f))
        for q in t:
            key = tuple(np.round(q, 4))
            acc[key] = acc.get(key, 0) + f
    for t, f in zip(tris, flat):
        nr = [unit(unit(acc[tuple(np.round(q, 4))]) * (1 - keep) + f * keep) for q in t]
        g.tri(mat, t, [(q[0] + q[1] * 0.5, q[2] + q[1] * 0.5) for q in t], col, nr)


def clod(seed, size):
    """One hard angular block from an avalanche."""
    g = Geo(seed)
    r = np.random.default_rng(seed)
    bm = bmesh.new()
    for _ in range(15):
        q = r.normal(0, 1, 3)
        q = np.sign(q) * np.abs(q / np.abs(q).max()) ** 0.75 * r.uniform(0.72, 1.0)
        bm.verts.new(q * np.array([1.0, 0.75, 0.85]) * size)
    hull = bmesh.ops.convex_hull(bm, input=bm.verts[:])
    bmesh.ops.delete(bm, geom=[e for e in set(hull["geom_interior"] + hull["geom_unused"]) if isinstance(e, bmesh.types.BMVert)], context="VERTS")
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bm.normal_update()
    soft(g, [[v3(*l.vert.co) for l in f.loops] for f in bm.faces], SNOW, keep=0.75)
    bm.free()
    return g


def bank(seed):
    """Ploughed snow, 2.4 m along X, for the edge of the piste."""
    g = Geo(seed)
    r = np.random.default_rng(seed)
    for k in range(6):
        s = r.uniform(0.26, 0.5)
        blob(g, r, (-1.05 + 2.1 * k / 5 + r.normal(0, 0.1), 0.03, r.normal(0, 0.16)),
             (s * r.uniform(1.0, 1.5), s * r.uniform(0.75, 1.1), s), r.uniform(-0.5, 0.5), 8, 3, r.choice([0.0, 0.25, 0.5]))
    for _ in range(6):
        s = r.uniform(0.08, 0.18)
        blob(g, r, (r.uniform(-1.2, 1.2), 0, r.normal(0, 0.55)), (s * 1.2, s, s), r.uniform(0, 3), 6, 2, 0.3)
    return g


def crumbs(seed):
    g = Geo(seed)
    r = np.random.default_rng(seed)
    for _ in range(7):
        s = r.uniform(0.04, 0.12)
        blob(g, r, (r.normal(0, 0.5), 0, r.normal(0, 0.5)), (s * 1.3, s * 0.9, s), r.uniform(0, 3), 5, 2, 0.3)
    return g


# Trees


def spruce(seed, height, spread, tiers, cards):
    """Drooping boughs in whorls. COLOR: r tint, g sway, b light inside the crown."""
    g = Geo(seed)
    r = np.random.default_rng(seed)
    g.tube("bark", [(0, -0.4, 0), (0, height * 0.5, 0), (0, height * 0.97, 0)], [height * 0.022, height * 0.014, 0.02], 6, (0.8, 0.75, 0.7, 1), False)
    spin = 0.0
    for i in range(tiers):
        t = i / (tiers - 1)
        y = height * (0.09 + 0.86 * t ** 0.92)
        reach = spread * (1 - t) ** 0.85 + 0.28
        n = max(int(round(cards * (1 - 0.45 * t))), 4)
        spin += 1.1
        for k in range(n):
            a = spin + k / n * 2 * np.pi + r.normal(0, 0.12)
            ln = reach * r.uniform(0.82, 1.14)
            wide = ln * 0.44 + 0.13
            out, side = v3(np.cos(a), 0, np.sin(a)), v3(-np.sin(a), 0, np.cos(a))
            roll = r.normal(0, 0.16)
            up = 0.10 + 0.55 * t ** 3
            quad = r.integers(0, 4)
            u0, w0 = (quad % 2) * 0.5, (quad // 2) * 0.5
            rows = []
            for d, h in ((0.0, 0.0), (0.5, up * 0.5), (1.0, up * 0.35 - 0.36 + 0.2 * t)):
                c = UP * (y + h * ln) + out * (d * ln + 0.02)
                w = side * wide + UP * (roll - 0.22 * d) * wide
                w2 = side * wide - UP * (roll + 0.22 * d) * wide
                rows.append((c - w2, c + w, d))
            tint = r.random()
            for (a0, b0, d0), (a1, b1, d1) in zip(rows, rows[1:]):
                pts = [a0, b0, b1, a1]
                uv = [(u0, w0 + 0.5 * (1 - d0)), (u0 + 0.5, w0 + 0.5 * (1 - d0)), (u0 + 0.5, w0 + 0.5 * (1 - d1)), (u0, w0 + 0.5 * (1 - d1))]
                nr = [unit(UP * 0.9 + (q - UP * y) * 0.55 / max(ln, 0.3)) for q in pts]
                lit = [(tint, 0.3 + 0.7 * t, 0.35 + 0.65 * d, 1.0) for d in (d0, d0, d1, d1)]
                g.quad("spruce", *pts, uv=uv, col=lit, nrm=nr)
    return g


# Chalets


def log_wall(g, x0, x1, z, holes, r, turn, y0=0.6, y1=3.2, over=0.35):
    """Round logs along X at depth z, turned about Y by `turn`, broken by windows and doors."""
    t = rot(UP, turn)
    d = 0.26
    n = int(round((y1 - y0) / d))
    for k in range(n):
        y = y0 + d * (k + 0.5)
        cuts = sorted((h[0], h[1]) for h in holes if h[2] < y + 0.08 and h[3] > y - 0.08)
        at, end = x0 - over, x1 + over
        for a, b in cuts + [(end, end)]:
            if a - at > 0.05:
                c = tuple(np.array(LOG[:3]) * r.uniform(0.72, 1.12)) + (0.8 if k < 2 else 1.0,)
                g.tube(WOOD, [t @ v3(at, y, z), t @ v3(a, y, z)], d * 0.54, 7, c, True)
            at = b


def window(g, x, y, w, h, z, turn, lit, shutters=True):
    t = rot(UP, turn)

    def put(mat, c, s, col=WHITE):
        g.box(mat, t @ v3(*c), s, t, col)
    put("window_lit" if lit else "glass_dark", (x, y, z - 0.02), (w, h, 0.04), WHITE)
    for sx in (-1, 0, 1):
        put(WOOD, (x + sx * w / 2, y, z + 0.03), (0.07 if sx else 0.045, h + 0.08, 0.08), lin(196, 176, 146))
    for sy in (-1, 0.15, 1):
        put(WOOD, (x, y + sy * h / 2, z + 0.03), (w + 0.1, 0.07 if abs(sy) == 1 else 0.04, 0.08), lin(196, 176, 146))
    put(SNOW, (x, y - h / 2 + 0.03, z + 0.12), (w + 0.16, 0.07, 0.16))
    if shutters:
        for sx in (-1, 1):
            cx = x + sx * (w / 2 + 0.3)
            put(WOOD, (cx, y, z + 0.11), (0.5, h + 0.1, 0.05), GREEN)
            for sy in (-0.3, 0.3):
                put(WOOD, (cx, y + sy * h, z + 0.145), (0.44, 0.08, 0.03), tuple(np.array(GREEN[:3]) * 0.7) + (1,))


def roof_snow(g, r, half_w, half_d, eave, ridge, thick, bare=()):
    """A soft quilt over a gable roof whose ridge runs along X."""
    nx, nz = 14, 14
    under, over = {}, {}
    for i in range(nx + 1):
        for j in range(nz + 1):
            x = -half_w + 2 * half_w * i / nx
            q = -1 + 2 * j / nz
            z = q * half_d
            base = ridge - (ridge - eave) * abs(q)
            lip = min(1 - abs(q), (1 - abs(x) / half_w) * half_w / half_d)
            full = 1 - (1 - np.clip(lip / 0.1, 0, 1)) ** 2
            # The ridge is rounded off and the eaves sag over the edge.
            h = thick * (0.35 + 0.65 * full) * (1 + 0.16 * np.sin(x * 1.3 + q * 2) + r.normal(0, 0.03)) - 0.16 * np.exp(-(q / 0.09) ** 2)
            under[i, j] = v3(x, base - 0.02, z)
            over[i, j] = v3(x, base + h, z * (1 + 0.03 * full))
    tris = []
    for i in range(nx):
        for j in range(nz):
            a, b, c, d = over[i, j], over[i, j + 1], over[i + 1, j + 1], over[i + 1, j]
            tris += [(a, b, c), (a, c, d)]
    for i in range(nx):
        for j, f in ((0, 1), (nz, 0)):
            a, b, c, d = under[i, j], under[i + 1, j], over[i + 1, j], over[i, j]
            tris += [(b, a, d), (b, d, c)] if f else [(a, b, c), (a, c, d)]
    for j in range(nz):
        for i, f in ((0, 0), (nx, 1)):
            a, b, c, d = under[i, j], under[i, j + 1], over[i, j + 1], over[i, j]
            tris += [(b, a, d), (b, d, c)] if f else [(a, b, c), (a, c, d)]
    soft(g, tris, SNOW, keep=0.1)


def chalet(seed, w, d, balcony, lit):
    """Log house, front to +Z, ridge along X. Stone foot, balcony, chimney, deep snow."""
    g = Geo(seed)
    r = np.random.default_rng(seed)
    hw, hd = w / 2, d / 2
    eave, ridge = 3.25, 3.25 + d * 0.42
    g.box("concrete", (0, 0.1, 0), (w + 0.2, 1.1, d + 0.2), None, lin(196, 188, 178))
    n = 3 if w > 8 else 2
    wins = [(-hw + w * (k + 0.5) / n, 1.95, 1.25, 1.25) for k in range(n)]
    door = None
    if balcony:
        door = (wins[-1][0] - 0.5, wins[-1][0] + 0.5)
    holes = [(x - ww / 2, x + ww / 2, y - hh / 2, y + hh / 2) for x, y, ww, hh in wins]
    log_wall(g, -hw, hw, hd, holes, r, 0.0)
    log_wall(g, -hw, hw, hd, holes[:2], r, np.pi)
    side = [(-0.65, 0.65, 1.35, 2.55)]
    for t in (np.pi / 2, -np.pi / 2):
        log_wall(g, -hd, hd, hw, side, r, t)
        window(g, 0, 1.95, 1.3, 1.2, hw - 0.04, t, r.random() < lit)
        # Boarded gable.
        tt = rot(UP, t)
        m = 16
        for k in range(m):
            z0, z1 = -hd + d * k / m, -hd + d * (k + 1) / m
            top = [eave - 0.05 + (ridge - eave) * (1 - abs(z) / hd) for z in (z0, z1)]
            c = tuple(np.array(LOG_DARK[:3]) * r.uniform(0.75, 1.15)) + (1,)
            q = [tt @ v3(z0, eave - 0.2, hw - 0.02), tt @ v3(z1 - 0.02, eave - 0.2, hw - 0.02), tt @ v3(z1 - 0.02, top[1], hw - 0.02), tt @ v3(z0, top[0], hw - 0.02)]
            g.quad(WOOD, *q, uv=[(q0[1], z0 * 1.0 + k * 0.3 + e) for q0, e in zip(q, (0, 0.13, 0.13, 0))], col=c)
        window(g, 0, eave + 0.75, 0.8, 0.8, hw + 0.03, t, r.random() < lit, False)
    for k, (x, y, ww, hh) in enumerate(wins):
        window(g, x, y, ww, hh, hd - 0.04, 0.0, r.random() < lit)
        if k < 2:
            window(g, x, y, ww, hh, hd - 0.04, np.pi, r.random() < lit)
    g.box("wood_boards", (0, 1.9, 0), (w - 0.5, 2.5, d - 0.5), None, (0.02, 0.015, 0.012, 1), "tb")
    # Roof: boards, barge boards, rafters' ends, quilt of snow.
    over_x, over_z = hw + 0.75, hd + 0.95
    drop = (ridge - eave) / hd * over_z
    low = ridge - drop
    slope = np.arctan2(drop, over_z)
    ln = np.hypot(drop, over_z)
    for s in (-1, 1):
        mid = v3(0, ridge - drop / 2, s * over_z / 2)
        g.box(WOOD, mid, (over_x * 2, 0.1, ln), rot((1, 0, 0), s * slope), LOG_DARK)
        for x in (-over_x, over_x):
            g.box(WOOD, mid + v3(x, -0.04, 0), (0.08, 0.3, ln + 0.05), rot((1, 0, 0), s * slope), TRIM)
        for k in range(9):
            x = -over_x + 0.3 + (over_x * 2 - 0.6) * k / 8
            g.box(WOOD, (x, low + 0.02 + 0.3 * np.tan(slope), s * (over_z - 0.4)), (0.12, 0.16, 0.9), rot((1, 0, 0), s * slope), LOG)
        # Icicles along the eaves.
        x = -over_x + 0.2
        while x < over_x - 0.2:
            h = abs(r.normal(0, 0.22)) + 0.08
            g.lathe("icicle", [(0.0, -h), (0.012, -h * 0.6), (0.032, 0.0)], 5, (x, low + 0.02, s * (over_z - 0.03)))
            x += r.uniform(0.12, 0.6)
    roof_snow(g, r, over_x + 0.05, over_z + 0.04, low + 0.05, ridge + 0.05, 0.5)
    # Chimney with its own cap of snow.
    cx, cz = hw * 0.45, -hd * 0.35
    base = ridge - (ridge - eave) * abs(cz) / hd
    g.box("stone_trim", (cx, base + 0.75, cz), (0.75, 1.9, 0.75), None, lin(200, 192, 180))
    g.box("stone_trim", (cx, base + 1.72, cz), (0.95, 0.12, 0.95), None, lin(186, 180, 170))
    blob(g, r, (cx, base + 1.78, cz), (0.5, 0.26, 0.5), 0.3, 9, 3, 0.3)
    if balcony:
        y, out = 0.72, 1.5
        g.box(WOOD, (0, y - 0.08, hd + out / 2), (w + 0.4, 0.14, out), None, TRIM)
        n = int(w / 0.95)
        for k in range(n + 1):
            x = -hw - 0.1 + (w + 0.2) * k / n
            g.box(WOOD, (x, y + 0.5, hd + out - 0.08), (0.09, 1.0, 0.09), None, LOG)
            if k < n:
                g.box(WOOD, (x + (w + 0.2) / n / 2, y + 0.45, hd + out - 0.08), ((w + 0.2) / n * 1.1, 0.06, 0.05), rot((0, 0, 1), 0.7 if k % 2 else -0.7), LOG)
        for h in (0.18, 1.0):
            g.box(WOOD, (0, y + h, hd + out - 0.08), (w + 0.4, 0.1, 0.1), None, LOG)
        for x in (-hw - 0.15, hw + 0.15):
            for h in (0.18, 1.0):
                g.box(WOOD, (x, y + h, hd + out / 2), (0.08, 0.1, out), None, LOG)
        for k in range(4):
            g.box("concrete", (-hw + 0.4 + (w - 0.8) * k / 3, 0.25, hd + out - 0.25), (0.28, 0.9, 0.28), None, lin(196, 188, 178))
        for k in range(5):
            blob(g, r, (-hw + 0.6 + (w - 1.2) * k / 4, y + 1.04, hd + out - 0.08), (0.6, 0.1, 0.09), 0.0, 7, 2, 0.2)
    # Drift against the walls.
    for k in range(9):
        a = k / 9 * 2 * np.pi
        blob(g, r, (np.cos(a) * (hw + 0.5), -0.25, np.sin(a) * (hd + (1.6 if balcony and np.sin(a) > 0 else 0.5))),
             (1.9, 0.75, 1.3), r.uniform(-0.3, 0.3), 9, 3)
    return g


def broken_log(seed):
    g = Geo(seed)
    r = np.random.default_rng(seed)
    ln = r.uniform(2.2, 4.6)
    c = tuple(np.array(LOG[:3]) * r.uniform(0.8, 1.15)) + (1,)
    g.tube(WOOD, [(-ln / 2, 0, 0), (0, r.normal(0, 0.05), 0), (ln / 2, 0, 0)], 0.15, 7, c)
    for s in (-1, 1):
        for _ in range(4):
            a = r.uniform(0, 6.28)
            q = v3(s * ln / 2, np.cos(a) * 0.09, np.sin(a) * 0.09)
            g.tube(WOOD, [q - v3(s * 0.1, 0, 0), q + v3(s * r.uniform(0.15, 0.5), r.normal(0, 0.03), r.normal(0, 0.03))], [0.05, 0.008], 4, lin(196, 150, 104), False)
    return g


def broken_roof():
    """A corner of the buried chalet's roof, still under its snow."""
    g = Geo(77)
    r = np.random.default_rng(77)
    for k in range(17):
        x = -2.4 + k * 0.3
        a, b = r.uniform(-2.2, -1.2), r.uniform(1.0, 2.3)
        g.box(WOOD, (x, 0, (a + b) / 2), (0.27, 0.07, b - a), None, tuple(np.array(LOG_DARK[:3]) * r.uniform(0.8, 1.2)) + (1,))
    for z in (-0.9, 0.7):
        g.box(WOOD, (0, -0.14, z), (5.6, 0.18, 0.14), rot(UP, r.normal(0, 0.03)), LOG)
    for k in range(7):
        blob(g, r, (r.uniform(-1.8, 1.8), 0.03, r.uniform(-1.0, 0.9)), (r.uniform(0.7, 1.2), 0.3, 0.8), r.uniform(0, 3), 9, 3, 0.2)
    return g


# Cable car


def lattice(g, corners, ys, t, col, r=None, bend=None, every=1):
    """A tapering square mast. corners(y) gives half its width; bend(p) moves every joint."""
    f = bend or (lambda q: q)

    def at(i, y):
        h = corners(y)
        return f(v3([-h, h, h, -h][i % 4], y, [-h, -h, h, h][i % 4]))
    for k, (y0, y1) in enumerate(zip(ys, ys[1:])):
        for i in range(4):
            g.tube(PAINT, [at(i, y0), at(i, y1)], t, 5, col, False)
            pair = [(at(i, y0), at(i + 1, y1)), (at(i + 1, y0), at(i, y1))]
            for a, b in pair if every == 1 else pair[k % 2:k % 2 + 1]:
                if r is None or r.random() > 0.08:
                    g.tube(PAINT, [a, b], t * 0.5, 4, col, False)
            g.tube(PAINT, [at(i, y1), at(i + 1, y1)], t * 0.6, 4, col, False)


def tower_width(y):
    return np.interp(y, [0, TOWER - 1.0, TOWER], [1.55, 0.48, 0.45])


def tower(bent):
    """The mast, foot at the origin. Bent, it has buckled across a third of the way up."""
    g = Geo(31)
    r = np.random.default_rng(31)
    ys = [0, 1.9, 3.7, 5.4, 7.0, 8.5, 9.9, 11.2, 12.4, 13.5, 14.6, 15.7, TOWER]

    def crumple(p):
        y = p[1]
        k = np.exp(-((y - 7.6) / 1.6) ** 2)
        q = p + v3(0.55 * np.sin(y * 0.42), 0, 0.0) * min(y / 5, 1)
        q[2] = p[2] * (1 - 0.55 * k) - 0.35 * k
        return q + r.normal(0, 0.035, 3) * (y > 0.1)
    lattice(g, tower_width, ys, 0.085, OXIDE, r if bent else None, crumple if bent else None)
    f = crumple if bent else (lambda q: q)
    if not bent:
        for y in np.arange(0.5, TOWER - 0.8, 0.42):
            h = tower_width(y)
            g.box(PAINT, (0.24, y, h + 0.06), (0.4, 0.035, 0.035), None, GREY)
        for x in (0.04, 0.44):
            g.tube(PAINT, [(x, 0.2, tower_width(0) + 0.06), (x, TOWER, tower_width(TOWER) + 0.06)], 0.025, 4, GREY, False)
    # Cross-arm with two banks of wheels.
    top = f(v3(0, TOWER, 0))
    t = rot((1, 0, 0), 0.25) @ rot((0, 0, 1), 0.12) if bent else np.eye(3)

    def put(mat, c, s, col):
        g.box(mat, top + t @ v3(*c), s, t, col)
    put(PAINT, (0, 0.25, 0), (0.5, 0.5, 4.6), OXIDE)
    put(PAINT, (0, 0.55, 0), (0.8, 0.08, 4.2), GREY)
    for z in (-2.1, 2.1):
        put(PAINT, (0, 0.02, z), (2.5, 0.16, 0.12), DARK)
        for k in range(5):
            x = -1.05 + 0.525 * k
            hub = top + t @ v3(x, 0.24, z)
            g.tube(PAINT, [hub - t @ v3(0, 0, 0.09), hub + t @ v3(0, 0, 0.09)], 0.2, 10, DARK, True)
    for x in (-0.36, 0.36):
        for z in (-2.0, 0, 2.0):
            g.tube(PAINT, [top + t @ v3(x, 0.55, z), top + t @ v3(x, 1.4, z)], 0.025, 4, GREY, False)
        g.tube(PAINT, [top + t @ v3(x, 1.4, -2.0), top + t @ v3(x, 1.4, 2.0)], 0.025, 4, GREY, False)
    return g


def footing():
    g = Geo(33)
    g.lathe("concrete", [(2.75, -1.5), (2.7, 0.35), (2.55, 0.45), (0.0, 0.45)], 24, (0, 0, 0), lin(206, 200, 192), False)
    for x in (-1.55, 1.55):
        for z in (-1.55, 1.55):
            g.box("concrete", (x, 0.55, z), (0.6, 0.3, 0.6), None, lin(214, 208, 200))
            g.box(RUST, (x, 0.72, z), (0.42, 0.05, 0.42))
            for k in range(4):
                a = k * np.pi / 2 + 0.78
                g.tube(RUST, [(x + np.cos(a) * 0.2, 0.7, z + np.sin(a) * 0.2), (x + np.cos(a) * 0.2, 0.86, z + np.sin(a) * 0.2)], 0.025, 5)
    return g


def _hull(g, f, col, r):
    """Cabin shell: rounded box 3.1 long (x), 1.9 wide, 2.1 high, origin at its floor."""
    prof = [(0.0, 0.62), (0.08, 0.86), (0.35, 0.95), (1.0, 1.0), (1.72, 0.92), (1.98, 0.78), (2.1, 0.5)]
    m = 28

    def ring(y, s):
        out = []
        for k in range(m + 1):
            a = k / m * 2 * np.pi
            c, q = np.cos(a), np.sin(a)
            p = 0.32
            out.append(f(v3(np.sign(c) * abs(c) ** p * 1.55 * (0.72 + 0.28 * s), y, np.sign(q) * abs(q) ** p * 0.96 * s)))
        return out
    rows = [ring(y, s) for y, s in prof]
    for i, (a, b) in enumerate(zip(rows, rows[1:])):
        glass = i == 3
        for k in range(m):
            post = k % 7 in (0, 3, 6)
            mat = "glass_dark" if glass and not post else PAINT
            tone = col if i != 4 or not post else col
            q = [a[k + 1], a[k], b[k], b[k + 1]]
            if glass and not post and r is not None and r.random() < 0.55:
                continue
            g.quad(mat, *q, col=WHITE if mat != PAINT else tone)
    for row, flip, c in ((rows[0], True, DARK), (rows[-1], False, col)):
        mid = np.mean(row[:-1], 0)
        for k in range(m):
            tri = [mid, row[k], row[k + 1]] if flip else [mid, row[k + 1], row[k]]
            g.tri(PAINT, tri, [(q[0], q[2]) for q in tri], c)


def cabin(wreck):
    g = Geo(41)
    r = np.random.default_rng(41)

    def f(p):
        if not wreck:
            return p
        x, y, z = p
        k = np.exp(-((x - 1.4) ** 2 + (y - 1.9) ** 2 * 0.6 + (z - 0.6) ** 2) / 0.9)
        k2 = np.exp(-((x + 1.3) ** 2 + (y - 0.1) ** 2) / 0.5)
        wob = 0.05 * v3(np.sin(y * 7 + z * 3), np.sin(x * 6 + z * 5), np.sin(x * 8 + y * 4))
        return p + v3(-0.55, -0.6, -0.3) * k + v3(0.4, 0.25, 0) * k2 + wob
    _hull(g, f, RED, r if wreck else None)
    if wreck:
        # Dark inside, seen through the broken panes.
        for q0, q1 in (((-1.3, 0.3, 0.0), (1.3, 0.3, 0.0)),):
            g.box(PAINT, (np.array(q0) + q1) / 2 + UP * 0.5, (2.4, 0.9, 1.4), None, (0.03, 0.03, 0.03, 0.6))
    for z in (-0.985, 0.985):
        g.box(PAINT, f(v3(0, 0.72, z)), (2.7, 0.1, 0.05), None, lin(226, 222, 212))
        g.box(PAINT, f(v3(0.0, 1.0, z * 1.01)), (0.05, 1.8, 0.05), None, lin(120, 24, 20))
    if not wreck:
        blob(g, r, (0, 2.06, 0), (1.35, 0.24, 0.72), 0.0, 14, 3, 0.45)
    # Ski racks and bumper rail.
    for z in (-1.1, 1.1):
        g.tube(PAINT, [f(v3(-1.2, 0.45, z)), f(v3(0, 0.45, z)), f(v3(1.2, 0.45, z))], 0.035, 5, GREY, False)
    # Hanger: up to the cable at 5.2 m.
    if wreck:
        pts = [(0, 2.05, 0), (0.3, 2.7, -0.2), (1.1, 3.2, -0.9), (1.7, 3.3, -1.5)]
    else:
        pts = [(0, 2.05, 0), (0, 3.2, 0.32), (0, 4.6, 0.32), (0, 5.05, 0)]
    g.tube(PAINT, pts, 0.09, 8, DARK, True)
    g.box(PAINT, f(v3(0, 2.12, 0)), (0.9, 0.14, 0.5), None, DARK)
    end = v3(*pts[-1])
    g.box(PAINT, end + UP * 0.05, (1.1, 0.22, 0.2), None, DARK)
    for x in (-0.4, 0.4):
        g.tube(PAINT, [end + v3(x, 0.12, -0.08), end + v3(x, 0.12, 0.08)], 0.14, 9, GREY, True)
    return g


# Piste furniture and small drops


def pole():
    g = Geo(51)
    g.tube(PAINT, [(0, -0.3, 0), (0, 1.75, 0)], 0.035, 6, lin(206, 40, 28), True)
    g.tube(PAINT, [(0, 1.3, 0), (0, 1.5, 0)], 0.038, 6, lin(236, 232, 224), False)
    return g


def skis():
    """Skis and sticks left standing in a rack."""
    g = Geo(52)
    r = g.r
    for x in (-1.0, 1.0):
        g.box(WOOD, (x, 0.5, 0), (0.1, 1.2, 0.1), None, LOG)
    g.box(WOOD, (0, 0.95, 0), (2.3, 0.1, 0.12), None, LOG)
    for k in range(9):
        c = [lin(200, 60, 40), lin(44, 88, 150), lin(230, 190, 70), lin(230, 226, 214)][r.integers(0, 4)]
        t = rot((1, 0, 0), 0.16 + r.normal(0, 0.03)) @ rot((0, 0, 1), r.normal(0, 0.05))
        g.box(PAINT, v3(-0.85 + k * 0.21, 0.85, 0.05), (0.085, 1.75, 0.025), t, c)
    return g


def woodpile():
    g = Geo(53)
    r = g.r
    for row in range(5):
        for k in range(11 - row % 2):
            x = -1.5 + k * 0.3 + (row % 2) * 0.15
            c = tuple(np.array(lin(150, 108, 74)[:3]) * r.uniform(0.75, 1.15)) + (1,)
            g.tube(WOOD, [(x, 0.15 + row * 0.26, -0.5 + r.normal(0, 0.03)), (x, 0.15 + row * 0.26, 0.5 + r.normal(0, 0.03))], 0.145, 7, c)
    for k in range(4):
        blob(g, r, (-1.1 + k * 0.75, 1.4, 0), (0.6, 0.24, 0.62), r.uniform(-0.2, 0.2), 9, 3, 0.2)
    return g


def log():
    """Stands on end like the drum it stands in for: 0.9 long, 0.3 round."""
    g = Geo(54)
    r = g.r
    g.tube("bark", [(0, -0.44, 0), (0, 0, 0), (0, 0.44, 0)], [0.3, 0.29, 0.3], 14, (0.95, 0.8, 0.68, 1), False)
    for y, s in ((-0.44, -1), (0.44, 1)):
        for r0, r1, c in ((0.0, 0.11, lin(196, 148, 98)), (0.11, 0.2, lin(218, 176, 124)), (0.2, 0.3, lin(188, 140, 94))):
            ring = [(r0, y + s * 0.001), (r1, y + s * 0.001)]
            g.lathe(WOOD, ring if s < 0 else ring[::-1], 14, (0, 0, 0), c, False)
    for _ in range(5):
        a = r.uniform(0, 6.28)
        blob(g, r, (np.cos(a) * 0.27, r.uniform(-0.3, 0.3), np.sin(a) * 0.27), (0.12, 0.05, 0.1), a, 6, 2)
    return g


def _flake():
    out = []
    for k in range(6):
        c, s = np.cos(k * np.pi / 3), np.sin(k * np.pi / 3)
        for x0, y0, x1, y1, w in ((0.0, 0.0, 0.62, 0.0, 0.045), (0.34, 0.0, 0.5, 0.17, 0.035), (0.34, 0.0, 0.5, -0.17, 0.035)):
            d = np.array([x1 - x0, y1 - y0])
            n = np.array([-d[1], d[0]]) / np.linalg.norm(d) * w
            q = [(x0 - n[0], y0 - n[1]), (x1 - n[0], y1 - n[1]), (x1 + n[0], y1 + n[1]), (x0 + n[0], y0 + n[1])]
            out.append([(x * c - y * s, x * s + y * c) for x, y in q])
    return out


town_props.ICONS.update({
    "sign_flake": (lin(38, 84, 140), _flake()),
    "sign_slope": (lin(172, 44, 34), [[(-0.85, 0.42), (-0.78, 0.52), (0.85, -0.42), (0.78, -0.52)][::-1],
                                      town_props._round(-0.1, 0.42, 0.13), [(-0.32, 0.18), (-0.1, 0.28), (0.12, 0.02), (0.0, -0.06)][::-1]]),
    "sign_hut": (lin(50, 92, 70), [[(-0.8, 0.0), (0.8, 0.0), (0.0, 0.62)], [(-0.52, -0.5), (0.52, -0.5), (0.52, -0.05), (-0.52, -0.05)]]),
})


def make():
    return {
        "snow": {"bank_a": bank(1), "bank_b": bank(2), "bank_c": bank(3), "crumbs": crumbs(4),
                 "clod_a": clod(11, 0.9), "clod_b": clod(12, 0.55), "clod_c": clod(13, 0.3)},
        "trees": {"spruce_a": spruce(21, 9.4, 2.5, 15, 10), "spruce_b": spruce(22, 7.2, 2.0, 13, 9), "spruce_c": spruce(23, 4.4, 1.45, 9, 8)},
        "chalets": {"chalet_a": chalet(61, 9.6, 6.6, True, 1.0), "chalet_b": chalet(62, 8.4, 6.4, True, 0.8), "chalet_c": chalet(63, 7.2, 5.8, False, 0.9)},
        "wreckage": {"log_a": broken_log(71), "log_b": broken_log(72), "log_c": broken_log(73), "roof": broken_roof()},
        "cable": {"tower": tower(False), "tower_bent": tower(True), "footing": footing(), "cabin": cabin(False), "cabin_wreck": cabin(True)},
        "props": {"pole": pole(), "skis": skis(), "woodpile": woodpile()},
        "drops": {"sign_flake": town_props.sign("sign_flake"), "sign_slope": town_props.sign("sign_slope"),
                  "sign_hut": town_props.sign("sign_hut"), "sign_post": town_props.sign_post(), "drum": log()},
    }
