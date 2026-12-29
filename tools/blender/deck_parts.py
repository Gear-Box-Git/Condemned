"""Everything made for Top Deck: parapets, columns, parked cars, water tank, spiral ramp,
broken concrete, street signs for the drops and taller blocks for the city round it."""
import bpy  # noqa: F401  (first: it brings bmesh)
import bmesh
import numpy as np
from geo import Geo, UP, WHITE, lin, rot, unit, v3
import town_buildings
import town_props

PAINT, RUST, CONC = "painted_metal", "rust_metal", "concrete"
STEEL = lin(140, 142, 140)
YELLOW = lin(222, 160, 34)
RED = lin(158, 64, 36)
RAW = lin(236, 228, 214)
STREET = -12.6  # below the roof
RAMP_IN, RAMP_OUT = 3.6, 9.4
CORE = 2.1


def reshape(g, f):
    """Move every corner by f(point) and work the normals out again, flat."""
    out = Geo(1)
    for p, uv, c, m in zip(g.p, g.uv, g.c, g.m):
        out.tri(g.mats[m], [f(q) for q in p], uv, c)
    return out


def rebar(g, r, at, way, length, bend=0.35):
    d = unit(way)
    pts = [np.asarray(at, dtype=float)]
    for _ in range(3):
        d = unit(d + r.normal(0, bend, 3))
        pts.append(pts[-1] + d * length / 3)
    g.tube(RUST, pts, 0.022, 4, lin(176, 122, 92), False)


def lump(seed, size, bars=2, flat=1.0):
    """A broken piece of concrete with bent bars. `size` is half its span."""
    g = Geo(seed)
    r = np.random.default_rng(seed)
    s = np.array([size, size * 0.62 * flat, size * 0.8])
    bm = bmesh.new()
    for k in range(18):
        q = r.normal(0, 1, 3)
        q = np.sign(q) * np.abs(q / np.abs(q).max()) ** 0.7 * r.uniform(0.7, 1.0)
        bm.verts.new(q * s)
    hull = bmesh.ops.convex_hull(bm, input=bm.verts[:])
    bmesh.ops.delete(bm, geom=[e for e in set(hull["geom_interior"] + hull["geom_unused"]) if isinstance(e, bmesh.types.BMVert)], context="VERTS")
    g.add_bmesh(bm, CONC, RAW)
    bm.free()
    for _ in range(bars):
        way = unit(r.normal(0, 1, 3) * v3(1, 0.5, 1))
        rebar(g, r, way * s * 0.7, way, size * r.uniform(0.7, 1.3))
    return g


def jagged(g, r, x0, x1, h0, h1, thick, col=WHITE, step=0.22):
    """A wall along x whose top is broken: height runs from h0 to h1 with teeth."""
    n = max(int((x1 - x0) / step), 1)
    tops = [max(h0 + (h1 - h0) * k / n + r.normal(0, 0.11), 0.03) for k in range(n + 1)]
    z = thick / 2
    for k in range(n):
        a, b = x0 + (x1 - x0) * k / n, x0 + (x1 - x0) * (k + 1) / n
        ya, yb = tops[k], tops[k + 1]
        for s in (1, -1):
            q = [v3(a, 0, s * z), v3(b, 0, s * z), v3(b, yb, s * z), v3(a, ya, s * z)]
            uv = [(p[0], -p[1]) for p in q]
            g.quad(CONC, *(q if s > 0 else q[::-1]), uv=uv if s > 0 else uv[::-1], col=col)
        q = [v3(a, ya, z), v3(b, yb, z), v3(b, yb, -z), v3(a, ya, -z)]
        g.quad(CONC, *q, col=RAW)
        if k % 2 == 0:
            rebar(g, r, (a, ya - 0.05, r.uniform(-0.05, 0.05)), (r.normal(0, 0.4), 1, r.normal(0, 0.5)), r.uniform(0.2, 0.6))
    for x, y, s in ((x0, tops[0], -1), (x1, tops[-1], 1)):
        q = [v3(x, 0, z), v3(x, 0, -z), v3(x, y, -z), v3(x, y, z)]
        g.quad(CONC, *(q if s > 0 else q[::-1]), col=RAW)


def rail(g, x0, x1):
    g.tube(PAINT, [(x0, 1.36, 0), (x1, 1.36, 0)], 0.035, 6, STEEL, False)


def parapet(seed):
    """4 m of roof edge: wall with a coping and a rail. Rain has run down from the top."""
    g = Geo(seed)
    r = np.random.default_rng(seed)
    n = 8
    for s in (1, -1):
        for k in range(n):
            a, b = -2 + 4 * k / n, -2 + 4 * (k + 1) / n
            z = 0.12 * s
            q = [v3(a, -0.05, z), v3(b, -0.05, z), v3(b, 1.0, z), v3(a, 1.0, z)]
            d = [r.uniform(0.35, 0.9), r.uniform(0.35, 0.9)]
            cols = [(1, 1, 1, 0.55), (1, 1, 1, 0.55), (1, 1, 1, d[0]), (1, 1, 1, d[1])]
            uv = [(p[0] + seed * 4, -p[1]) for p in q]
            if s < 0:
                q, cols, uv = q[::-1], cols[::-1], uv[::-1]
            g.quad(CONC, *q, uv=uv, col=cols)
    g.box(CONC, (0, 1.04, 0), (4.0, 0.1, 0.34), None, lin(226, 222, 214))
    rail(g, -2, 2)
    for x in (-1.98, 0):
        g.box(RUST, (x, 1.22, 0), (0.05, 0.3, 0.05))
        g.box(RUST, (x, 1.1, 0), (0.16, 0.02, 0.16))
    return g


def parapet_broken(seed, flip):
    """Where the wall ends: full height at one side, gone at the other."""
    g = Geo(seed)
    r = np.random.default_rng(seed)
    jagged(g, r, -2.0, 1.6, 1.05 if not flip else 0.1, 0.1 if not flip else 1.05, 0.24)
    x = -1.95 if not flip else 1.55
    s = 1 if not flip else -1
    g.tube(PAINT, [(x, 1.36, 0), (x + s * 0.9, 1.3, 0.04), (x + s * 1.6, 0.95, 0.35), (x + s * 1.9, 0.4, 0.55)], 0.035, 6, STEEL, False)
    return g


def column():
    g = Geo(4)
    g.box(CONC, (0, -2.75, 0), (0.72, 5.5, 0.72), None, (1, 1, 1, 0.8), "tb")
    g.box(CONC, (0, -0.25, 0), (1.3, 0.5, 1.3), None, (1, 1, 1, 0.75), "t")
    return g


def bars(length, seed):
    """Bars torn out of a slab's edge, along z, reaching across +x."""
    g = Geo(seed)
    r = np.random.default_rng(seed)
    z = -length / 2
    while z < length / 2:
        rebar(g, r, (-0.25, -0.12, z), (1, r.normal(-0.15, 0.2), r.normal(0, 0.25)), r.uniform(0.55, 1.05), 0.18)
        z += r.uniform(0.16, 0.34)
    return g


def hut():
    """The attendant's hut, 5.4 by 4 m. Door and window toward +Z."""
    g = Geo(12)
    w, d, h = 5.4, 4.0, 2.8
    wall = "plaster_flaking"
    low = (1, 1, 1, 0.55)
    for a, b in (((-w / 2, d / 2), (w / 2, d / 2)), ((w / 2, d / 2), (w / 2, -d / 2)), ((w / 2, -d / 2), (-w / 2, -d / 2)), ((-w / 2, -d / 2), (-w / 2, d / 2))):
        p, q = v3(a[0], 0, a[1]), v3(b[0], 0, b[1])
        ln = np.linalg.norm(q - p)
        ends = [(p, q, 0.0, 0.7, low, WHITE), (p, q, 0.7, h, WHITE, WHITE)]
        for p0, q0, y0, y1, c0, c1 in ends:
            g.quad(wall, p0 + UP * y0, q0 + UP * y0, q0 + UP * y1, p0 + UP * y1, [(0, -y0), (ln, -y0), (ln, -y1), (0, -y1)], [c0, c0, c1, c1])
    g.box(CONC, (0, h + 0.1, 0), (w + 0.7, 0.22, d + 0.7), None, (1, 1, 1, 0.8))
    g.box("roof_felt", (0, h + 0.23, 0), (w + 0.4, 0.04, d + 0.4))
    green = lin(52, 92, 66)
    g.box(PAINT, (1.6, 1.05, d / 2 + 0.03), (1.0, 2.1, 0.07), None, green)
    g.box(PAINT, (1.95, 1.0, d / 2 + 0.09), (0.05, 0.14, 0.06), None, STEEL)
    g.box("glass_dark", (-0.7, 1.6, d / 2 + 0.02), (2.2, 1.0, 0.05), None, (0.6, 0.6, 0.62, 1))
    for x in (-1.84, -0.7, 0.44):
        g.box(PAINT, (x, 1.6, d / 2 + 0.05), (0.07, 1.1, 0.06), None, RAW)
    for y in (1.07, 2.13):
        g.box(PAINT, (-0.7, y, d / 2 + 0.05), (2.36, 0.07, 0.08), None, RAW)
    for y in (1.35, 1.75, 2.1):
        g.box("wood_boards", (w / 2 + 0.03, y, 0.1 + (y - 1.7) * 0.2), (0.04, 0.2, 1.7), rot((1, 0, 0), 0.06 * (y * 5 % 2 - 1)), lin(190, 164, 130))
    g.far = False
    town_buildings.air_unit(g, (-1.2, h + 0.25, -0.6), g.r, (1.2, 0.8, 0.9))
    return g


def mast():
    """Lamp mast in a yellow drum, two heads on a cross arm along z."""
    g = Geo(13)
    g.lathe(PAINT, [(0.42, 0), (0.42, 0.75), (0.36, 0.82), (0.0, 0.82)], 14, (0, 0, 0), YELLOW, False)
    g.tube(PAINT, [(0, 0.8, 0), (0, 4, 0), (0, 7.6, 0)], [0.09, 0.075, 0.06], 8, STEEL)
    g.box(PAINT, (0, 7.55, 0), (0.09, 0.09, 2.4), None, STEEL)
    for z in (-1.3, 1.3):
        g.box(PAINT, (0, 7.55, z), (0.42, 0.14, 0.7), None, STEEL)
        g.box("glass_dark", (0, 7.47, z), (0.32, 0.03, 0.58), None, (2.4, 2.35, 2.2, 1))
    return g


def wheel_stop():
    g = Geo(14)
    for s in (1, -1):
        q = [v3(-0.9, 0, s * 0.09), v3(0.9, 0, s * 0.09), v3(0.86, 0.13, s * 0.05), v3(-0.86, 0.13, s * 0.05)]
        g.quad(CONC, *(q if s > 0 else q[::-1]), col=(1, 1, 1, 0.8))
    g.quad(CONC, v3(-0.86, 0.13, 0.05), v3(0.86, 0.13, 0.05), v3(0.86, 0.13, -0.05), v3(-0.86, 0.13, -0.05))
    return g


def cone():
    g = Geo(15)
    orange, white = lin(224, 84, 28), lin(226, 222, 212)
    g.box(PAINT, (0, 0.02, 0), (0.4, 0.04, 0.4), None, (0.04, 0.04, 0.04, 1))
    rows = [(0.15, 0.04, orange), (0.115, 0.26, white), (0.085, 0.44, orange), (0.03, 0.74, orange)]
    for (r0, y0, c), (r1, y1, _) in zip(rows, rows[1:]):
        g.lathe(PAINT, [(r0, y0), (r1, y1)], 12, (0, 0, 0), c)
    return g


def trestle():
    """Red and white road-works board on legs, 2.4 m, faces +Z and -Z."""
    g = Geo(16)
    for k in range(8):
        c = lin(196, 44, 34) if k % 2 else lin(226, 222, 212)
        for y in (0.55, 0.95):
            g.box(PAINT, (-1.05 + k * 0.3, y, 0), (0.3, 0.2, 0.04), None, c)
    for x in (-1.0, 1.0):
        for s in (-1, 1):
            g.tube(PAINT, [(x, 1.1, 0), (x, 0, s * 0.35)], 0.025, 5, STEEL, False)
    return g


def vent():
    g = Geo(17)
    g.far = False
    town_buildings.air_unit(g, (0, 0.12, 0), g.r, (2.2, 1.3, 1.5))
    for x in (-0.8, 0.8):
        g.box(CONC, (x, 0.07, 0), (0.25, 0.14, 1.7))
    return g


def meter():
    """Pay machine."""
    g = Geo(18)
    g.box(CONC, (0, 0.08, 0), (0.7, 0.16, 0.6))
    g.box(PAINT, (0, 0.9, 0), (0.5, 1.5, 0.4), None, lin(44, 84, 130))
    g.box(PAINT, (0, 1.72, 0), (0.6, 0.16, 0.5), None, lin(226, 222, 212))
    g.box("glass_dark", (0, 1.35, 0.205), (0.3, 0.2, 0.02))
    g.box(PAINT, (0, 0.95, 0.205), (0.32, 0.3, 0.02), None, STEEL)
    return g


CAR_COLOURS = {
    "red": lin(150, 36, 28), "blue": lin(42, 66, 124), "white": lin(206, 204, 196), "silver": lin(128, 132, 134),
    "olive": lin(94, 100, 62), "yellow": lin(204, 152, 44), "navy": lin(34, 44, 74), "sand": lin(166, 146, 110),
}


def parked():
    out = {}
    plan = [("saloon", "red"), ("saloon", "white"), ("saloon", "silver"), ("saloon", "yellow"), ("saloon", "navy"),
            ("pickup", "blue"), ("pickup", "olive"), ("pickup", "sand")]
    for k, (kind, colour) in enumerate(plan):
        out["%s_%s" % (kind, colour)] = town_props.wreck(kind, CAR_COLOURS[colour], 210 + k)
    return out


def drum_profile(bulge=0.0):
    rad, h = 3.4, 5.8
    p = [(0.0, -0.3), (1.8, -0.22), (rad, 0.0)]
    for k in range(5):
        y = h * k / 4
        p += [(rad, y + 0.001), (rad + 0.07, y + 0.02), (rad + 0.07, y + 0.16), (rad, y + 0.18)]
    return p + [(rad, h + 0.2), (rad + 0.22, h + 0.2), (rad + 0.18, h + 0.32), (1.9, h + 1.1), (0.5, h + 1.62), (0.0, h + 1.66)]


def drum():
    """The tank itself, origin at the middle of its floor."""
    g = Geo(31)
    g.lathe(PAINT, drum_profile(), 40, (0, 0, 0), RED)
    for k in range(20):  # plate seams
        t = rot(UP, k * np.pi / 10)
        for f in range(4):
            if (k + f) % 2:
                g.box(PAINT, t @ v3(0, 0.82 + f * 1.45, 3.405), (0.12, 1.28, 0.03), t, tuple(np.array(RED[:3]) * 0.8) + (0.7,))
    for y in np.arange(0.3, 6.0, 0.35):
        g.box(RUST, (0, y, 3.62), (0.44, 0.035, 0.035))
    for x in (-0.23, 0.23):
        g.box(RUST, (x, 3.0, 3.62), (0.035, 6.2, 0.035))
    g.tube(RUST, [(0.8, 0, 0), (0.8, -1.2, 0)], 0.16, 10)
    return g


def drum_burst():
    """After the fall: stove in on one side, a plate torn open."""
    r = np.random.default_rng(5)
    ph = r.uniform(0, 7, 6)

    def bend(p):
        a = np.arctan2(p[0], p[2])
        rad = np.hypot(p[0], p[2])
        wave = 0.16 * np.sin(a * 5 + p[1] * 0.9 + ph[0]) + 0.1 * np.sin(a * 9 - p[1] * 2 + ph[1])
        flat = 0.85 * np.exp(-((((a + np.pi) % (2 * np.pi)) - np.pi) / 0.75) ** 2)  # the side it lies on, +Z
        dent = 1.15 * np.exp(-((a - 1.9) / 0.4) ** 2 - ((p[1] - 3.4) / 1.6) ** 2)
        f = max(rad - (wave + flat + dent) * min(rad / 3.0, 1.0), 0.0) / max(rad, 1e-6)
        return v3(p[0] * f, p[1] + 0.12 * np.sin(a * 3 + ph[2]) * rad / 3.4, p[2] * f)

    g = Geo(32)
    prof = [(3.4, 5.8 * k / 14) for k in range(15)]
    whole = Geo(33)
    whole.lathe(PAINT, [(0.0, -0.3), (1.8, -0.22), (3.4, 0.0)] + prof[1:] + [(3.55, 5.95), (1.9, 6.9), (0.5, 7.4), (0.0, 7.45)], 40, (0, 0, 0), RED)
    for p, uv, c, m in zip(whole.p, whole.uv, whole.c, whole.m):
        mid = sum(p) / 3
        a = np.arctan2(mid[0], mid[2])
        if abs(a + 1.9) + 0.12 * np.sin(mid[1] * 6) < 0.36 and 0.5 < mid[1] < 5.2:
            continue
        q = [bend(k) for k in p]
        g.tri(PAINT, q, uv, c)
        inward = [k * v3(0.985, 1, 0.985) for k in q]
        g.tri(RUST, inward[::-1], uv[::-1], (0.25, 0.2, 0.17, 1))
    for k, (y, tilt) in enumerate(((1.6, 0.5), (3.4, 0.9))):  # the torn plate, curled out
        t = rot(UP, -1.9 - 0.42) @ rot(UP, -tilt)
        o = rot(UP, -1.9 - 0.36) @ v3(0, y, 3.3)
        g.box(PAINT, o + t @ v3(0.5, 0, 0.1), (1.1, 1.5, 0.03), t, RED)
    return g


def leg(kind):
    """One tower leg, foot at the origin, 7.4 m tall; braces lean toward +x."""
    g = Geo(34)
    col = lin(170, 74, 50)
    if kind == "sound":
        pts = [v3(0, 0, 0), v3(0, 7.4, 0)]
    else:
        pts = [v3(0, 0, 0), v3(0, 2.2, 0), v3(0.25, 3.6, 0.1), v3(0.1, 5.4, 0.35), v3(0.3, 7.4, 0.3)]
    for a, b in zip(pts, pts[1:]):
        d = b - a
        for o in ((0.09, 0.0), (0.0, 0.09)):
            q = Geo(1)
            q.box(PAINT, (o[0], np.linalg.norm(d) / 2, o[1]), (0.03 if o[0] == 0 else 0.2, np.linalg.norm(d), 0.03 if o[1] == 0 else 0.2), None, col)
            ax = np.cross(UP, unit(d))
            t = rot(ax, np.arcsin(min(np.linalg.norm(ax), 1))) if np.linalg.norm(ax) > 1e-6 else np.eye(3)
            g.add(q, a, t)
    g.box(CONC, (0, 0.12, 0), (0.9, 0.24, 0.9))
    g.box(RUST, (0, 0.27, 0), (0.5, 0.06, 0.5))
    return g


def braces():
    """Everything between the four legs, 5 m square."""
    g = Geo(35)
    col = lin(170, 74, 50)
    s = 2.5
    ring = [v3(-s, 0, s), v3(s, 0, s), v3(s, 0, -s), v3(-s, 0, -s)]
    for k in range(4):
        a, b = ring[k], ring[(k + 1) % 4]
        for y in (2.5, 4.9, 7.3):
            g.tube(PAINT, [a + UP * y, b + UP * y], 0.07, 5, col, False)
        for y in (0.3, 2.5, 4.9):
            g.tube(RUST, [a + UP * y, b + UP * (y + 2.3)], 0.028, 4, WHITE, False)
            g.tube(RUST, [b + UP * y, a + UP * (y + 2.3)], 0.028, 4, WHITE, False)
    for x in (-1.6, 0, 1.6):
        g.box(PAINT, (x, 7.45, 0), (0.22, 0.26, 6.0), None, col)
    return g


def _arc(g, a0, a1, r0, r1, y0, y1, thick, n=3, col=WHITE):
    """Part of a sloping ring: floor plate between two radii."""
    def at(a, r, y):
        return v3(np.cos(a) * r, y, np.sin(a) * r)
    for k in range(n):
        b0, b1 = a0 + (a1 - a0) * k / n, a0 + (a1 - a0) * (k + 1) / n
        h0, h1 = y0 + (y1 - y0) * k / n, y0 + (y1 - y0) * (k + 1) / n
        top = [at(b0, r0, h0), at(b1, r0, h1), at(b1, r1, h1), at(b0, r1, h0)]
        low = [p - UP * thick for p in top]
        g.quad(CONC, *top[::-1], uv=[(p[0], p[2]) for p in top[::-1]], col=col)
        g.quad(CONC, *low, uv=[(p[0], p[2]) for p in low], col=(1, 1, 1, 0.6))
        g.quad(CONC, low[2], low[3], top[3], top[2], col=col)
        g.quad(CONC, low[0], low[1], top[1], top[0], col=col)
        if k == 0:
            g.quad(CONC, low[3], low[0], top[0], top[3], col=RAW)
        if k == n - 1:
            g.quad(CONC, low[1], low[2], top[2], top[1], col=RAW)


def ramp():
    """The spiral in 30 degree pieces, the core in drums, each as (Geo, home)."""
    out = {}
    m = 24
    drop = -STREET / m
    r = np.random.default_rng(61)
    for k in range(m):
        # Starts at the roof (angle pi, toward -x) and winds down two turns.
        a0, a1 = np.pi + k * np.pi / 6, np.pi + (k + 1) * np.pi / 6
        y0, y1 = -k * drop, -(k + 1) * drop
        mid = v3(np.cos((a0 + a1) / 2) * 6.8, (y0 + y1) / 2, np.sin((a0 + a1) / 2) * 6.8)
        g = Geo(600 + k)
        _arc(g, a0, a1, RAMP_IN, RAMP_OUT, y0, y1, 0.4, 4)
        shade = (1, 1, 1, float(r.uniform(0.6, 0.9)))
        for q0, q1 in ((RAMP_OUT - 0.02, RAMP_OUT + 0.24), (RAMP_IN - 0.2, RAMP_IN)):
            if k == 0 and q0 > 5:
                continue
            _arc(g, a0, a1, q0, q1, y0 + 0.95, y1 + 0.95, 1.4, 4, shade)
        g.r = r
        for a in (a0, a1):
            for q in np.linspace(4.2, 9.0, 7):
                rebar(g, r, (np.cos(a) * q, (y0 if a == a0 else y1) - 0.2, np.sin(a) * q), (np.sin(a) * (1 if a == a0 else -1), -0.2, -np.cos(a) * (1 if a == a0 else -1)), 0.14, 0.1)
        moved = Geo(1)
        moved.add(g, -mid)
        out["ring_%02d" % k] = (moved, mid)
    for k in range(8):
        a = np.pi / 8 + k * np.pi / 4
        g = Geo(640 + k)
        top = -1.2 - drop * (((a - np.pi) % (2 * np.pi)) / (np.pi / 6))
        g.box(CONC, (0, (top - STREET) / 2, 0), (0.6, top - STREET, 0.6), None, (1, 1, 1, 0.8))
        out["post_%d" % k] = (g, v3(np.cos(a) * 9.0, STREET, np.sin(a) * 9.0))
    ys = [STREET, -8.0, -3.2, 0.8, 3.4, 6.0, 8.6, 11.2]
    for k, (y0, y1) in enumerate(zip(ys, ys[1:])):
        mid = (y0 + y1) / 2
        out["core_%d" % k] = (_core(k, y0 - mid, y1 - mid, k == len(ys) - 2), v3(0, mid, 0))
    head = Geo(660)
    head.lathe(CONC, [(0.0, -0.2), (CORE + 0.5, -0.2), (CORE + 0.5, 0.25), (0.0, 0.3)], 24, (0, 0, 0), WHITE, False)
    head.lathe(PAINT, [(1.15, 0.3), (1.15, 1.7), (0.0, 1.95)], 12, (0, 0, 0), lin(52, 92, 66), False)
    for k in range(6):
        t = rot(UP, k * np.pi / 3)
        head.box("glass_dark", t @ v3(0, 1.0, 1.06), (0.8, 0.8, 0.14), t)
    head.tube(PAINT, [(0, 1.9, 0), (0, 4.2, 0)], 0.04, 5, STEEL)
    out["head"] = (head, v3(0, 11.4, 0))
    return out


def _core(k, y0, y1, top):
    """A drum of the lift shaft: hollow, broken edges."""
    g = Geo(650 + k)
    r = np.random.default_rng(650 + k)
    n = 24
    thick = 0.28

    def lip(seed, amp):
        q = np.random.default_rng(seed)
        v = q.uniform(-1, 1, n) * amp + np.sin(np.arange(n) / n * 6.28 * 2 + q.uniform(0, 6)) * amp
        return np.append(v, v[0])
    # Drums share the seed of their joint, so they fit until they part.
    lo = lip(900 + k, 0.22) if k > 0 else np.zeros(n + 1)
    hi = lip(901 + k, 0.22) if not top else np.zeros(n + 1)
    for i in range(n):
        a = [i / n * 2 * np.pi, (i + 1) / n * 2 * np.pi]
        d = [v3(np.sin(x), 0, np.cos(x)) for x in a]
        ys = [(y0 + lo[i], y1 + hi[i]), (y0 + lo[i + 1], y1 + hi[i + 1])]
        for rad, sg in ((CORE, 1), (CORE - thick, -1)):
            q = [d[0] * rad + UP * ys[0][0], d[1] * rad + UP * ys[1][0], d[1] * rad + UP * ys[1][1], d[0] * rad + UP * ys[0][1]]
            uv = [(x * rad, -p[1]) for x, p in zip((a[0], a[1], a[1], a[0]), q)]
            nn = [d[0] * sg, d[1] * sg, d[1] * sg, d[0] * sg]
            c = WHITE if sg > 0 else (0.4, 0.38, 0.36, 1)
            g.quad(CONC, *(q if sg > 0 else q[::-1]), uv=uv if sg > 0 else uv[::-1], col=c, nrm=nn if sg > 0 else nn[::-1])
        for j, up in ((1, 1), (0, -1)):
            q = [d[0] * CORE + UP * ys[0][j], d[1] * CORE + UP * ys[1][j], d[1] * (CORE - thick) + UP * ys[1][j], d[0] * (CORE - thick) + UP * ys[0][j]]
            g.quad(CONC, *(q if up > 0 else q[::-1]), col=RAW)
            if i % 2 == 0 and not (top and j):
                rebar(g, r, d[0] * (CORE - 0.14) + UP * (ys[0][j] - up * 0.05), v3(0, up, 0), r.uniform(0.15, 0.35), 0.3)
    if k >= 3:  # slit windows
        for i in range(4):
            t = rot(UP, i * np.pi / 2 + k * 0.4)
            g.box("glass_dark", t @ v3(0, 0, CORE - 0.02), (0.5, 1.1, 0.1), t)
            g.box(CONC, t @ v3(0, -0.6, CORE + 0.03), (0.7, 0.09, 0.14), t)
    return g


def shell(seed):
    """A curved piece of the core lying on its back."""
    g = Geo(seed)
    r = np.random.default_rng(seed)
    w, n = r.uniform(0.7, 1.0), 6
    ends = [r.normal(0, 0.16, 2) for _ in range(n + 1)]
    ln = r.uniform(0.9, 1.4)
    pts = []
    for k in range(n + 1):
        a = -w + 2 * w * k / n
        rows = []
        for rad in (CORE, CORE - 0.28):
            p = v3(np.sin(a) * rad, CORE - np.cos(a) * rad, 0)
            rows.append([p + v3(0, 0, -ln + ends[k][0]), p + v3(0, 0, ln + ends[k][1])])
        pts.append(rows)
    for k in range(n):
        o0, i0 = pts[k]
        o1, i1 = pts[k + 1]
        g.quad(CONC, o1[0], o1[1], o0[1], o0[0], col=WHITE)
        g.quad(CONC, i0[0], i0[1], i1[1], i1[0], col=lin(170, 164, 156))
        g.quad(CONC, i0[1], o0[1], o1[1], i1[1], col=RAW)
        g.quad(CONC, i1[0], o1[0], o0[0], i0[0], col=RAW)
        rebar(g, r, (o0[1] + i0[1]) / 2, (0, 0.2, 1), r.uniform(0.2, 0.6), 0.3)
    for rows, s in ((pts[0], 1), (pts[-1], -1)):
        o, i = rows
        q = [o[0], o[1], i[1], i[0]]
        g.quad(CONC, *(q if s > 0 else q[::-1]), col=RAW)
    return g


def rubble():
    out = {"lump_%d" % k: lump(700 + k, s, b, f) for k, (s, b, f) in enumerate(
        ((1.15, 4, 0.8), (0.9, 3, 1.0), (0.75, 3, 0.7), (0.55, 2, 1.0), (0.4, 1, 0.8)))}
    out["crumb_a"] = lump(710, 0.17, 0)
    out["crumb_b"] = lump(711, 0.11, 0, 0.7)
    out["shell_a"], out["shell_b"] = shell(720), shell(721)
    out["bars"] = bars(6.0, 730)
    out["parapet_lump"] = _parapet_lump()
    return out


def _parapet_lump():
    g = Geo(740)
    r = np.random.default_rng(740)
    jagged(g, r, -0.9, 0.9, 0.85, 1.0, 0.24)
    g.box(CONC, (0.1, 0.0, 0), (1.5, 0.12, 0.24), None, RAW)
    return g


def edge():
    return {
        "parapet_a": parapet(1), "parapet_b": parapet(2), "parapet_c": parapet(3),
        "end_l": parapet_broken(5, False), "end_r": parapet_broken(6, True), "column": column(),
    }


def props():
    return {"hut": hut(), "mast": mast(), "wheel_stop": wheel_stop(), "cone": cone(), "trestle": trestle(), "vent": vent(), "meter": meter()}


town_props.ICONS.update({
    # A car, an arrow, a pound of petrol: car park signs without words.
    "sign_car": (lin(38, 78, 140), [
        [(-0.62, -0.3), (0.62, -0.3), (0.64, 0.0), (0.4, 0.06), (0.24, 0.32), (-0.26, 0.32), (-0.42, 0.06), (-0.64, 0.0)],
        town_props._round(-0.34, -0.34, 0.14), town_props._round(0.34, -0.34, 0.14)]),
    "sign_arrow": (lin(40, 100, 66), [[(-0.6, -0.14), (0.1, -0.14), (0.1, -0.42), (0.66, 0.0), (0.1, 0.42), (0.1, 0.14), (-0.6, 0.14)]]),
    "sign_stop": (lin(168, 42, 32), [[(-0.62, -0.13), (0.62, -0.13), (0.62, 0.13), (-0.62, 0.13)]]),
})


def drops():
    return {"sign_car": town_props.sign("sign_car"), "sign_arrow": town_props.sign("sign_arrow"), "sign_stop": town_props.sign("sign_stop"),
            "sign_post": town_props.sign_post(), "drum": town_props.barrel(YELLOW)}


TOWERS = {
    "tower_a": dict(w=17.0, d=15.0, floors=7, wall="brick_cream", shop="green", bays=5, lintel="flat", bands=True, escape=0.5, cornice=1.2,
                    side_bays=4, roof=[("tank", -0.4, -0.3, 1.1), ("ac", 0.4, 0.4), ("hut", 0.5, -0.5)]),
    "tower_b": dict(w=15.0, d=14.0, floors=6, wall="plaster_flaking", shop="red", bays=4, lintel="key", side_bays=4,
                    roof=[("ac", -0.5, 0.4), ("ac", 0.3, 0.5), ("tank", 0.4, -0.4)]),
    "tower_c": dict(w=16.0, d=14.0, floors=8, wall="brick_dark", shop="blue", bays=5, lintel="flat", quoins=True, escape=0.3, side_bays=4,
                    roof=[("ac", -0.4, 0.2), ("hut", 0.4, -0.4), ("ac", 0.5, 0.5)]),
}


def towers():
    return {name: town_buildings.building(spec, 300 + k * 7, True) for k, (name, spec) in enumerate(TOWERS.items())}


def tank():
    return {"drum": drum(), "drum_burst": drum_burst(), "leg": leg("sound"), "leg_bent": leg("bent"), "braces": braces()}
