"""The chimney, cut into the pieces it breaks into. Every cell of brickwork belongs to
exactly one piece, so together they stand as one shaft and apart they have toothed ends.
Pieces share one frame: origin at the base, y up the shaft. +X faces the approaching cars."""
import numpy as np
from geo import Geo, UP, WHITE, lin, rot, unit, v3

HEIGHT = 34.0
R0, R1 = 2.3, 1.65
COLS, CELL = 48, 0.25
ROWS = int(HEIGHT / CELL)
AROUND = 12.0  # texture metres round the shaft, a whole number of brick tiles
BRICK = "chimney_brick"
CUTS = {"stump": 3.4, "low": 9.9, "mid": 16.5, "crush": 23.5, "high": 29.2, "crown": 99.0}
PANELS = 12


def radius(y):
    r = R0 + (R1 - R0) * y / HEIGHT
    # Corbelled crown.
    for at, out in ((32.0, 0.07), (32.35, 0.15), (32.7, 0.24)):
        if y > at:
            r = R0 + (R1 - R0) * y / HEIGHT + out
    if y > 33.6:
        r -= 0.12
    return r


def teeth(r, amp):
    """A ragged line round the shaft: slow wander plus sharp brick steps."""
    a = np.arange(COLS) / COLS * 2 * np.pi
    v = sum(np.sin(a * k + r.uniform(0, 7)) * amp / k for k in (1, 2, 3, 5))
    v = v + r.uniform(-1, 1, COLS) * amp * 0.75
    v[::r.integers(5, 8)] += amp * r.choice([-1, 1]) * 1.2
    return np.round(v / CELL).astype(int)


def owners():
    r = np.random.default_rng(41)
    own = np.zeros((ROWS, COLS), dtype=int)
    names = list(CUTS)
    line = np.zeros(COLS, dtype=int)
    for k, (name, top) in enumerate(CUTS.items()):
        end = np.full(COLS, ROWS) if top > HEIGHT else int(top / CELL) + teeth(r, {"stump": 0.55, "mid": 0.7, "crush": 0.7}.get(name, 0.42))
        for c in range(COLS):
            own[line[c]:end[c], c] = k
        line = np.minimum(end, ROWS)
    # The part that lands on the road shatters into curved panels.
    crush = names.index("crush")
    seeds = [(r.uniform(16.5, 23.5), (k + r.uniform(0.1, 0.9)) / PANELS * COLS * 2 % COLS) for k in range(PANELS)]
    for row, c in zip(*np.where(own == crush)):
        y = row * CELL
        d = [np.hypot((y - sy) * 1.0, (min(abs(c - sc), COLS - abs(c - sc))) * 0.27) + r.random() * 0.35 for sy, sc in seeds]
        own[row, c] = 100 + int(np.argmin(d))
    # A hole that opens on the second charge, facing the straight.
    for row in range(ROWS):
        for c in range(COLS):
            off = min(abs(c - COLS / 4), COLS - abs(c - COLS / 4)) * 0.3
            y = row * CELL + 0.12
            if own[row, c] == 1 and np.hypot(off / 0.95, (y - 6.2) / 1.35) + r.random() * 0.35 < 1.05:
                own[row, c] = 50
    return own, names


def shell(own, ident, seed, dark=0.42):
    g = Geo(seed)
    jr = np.random.default_rng(77)
    jit = jr.uniform(-1, 1, (ROWS + 1, COLS, 2))
    padded = np.vstack([own[:1] * 0 - 1, own, own[-1:] * 0 - 1])

    def seam(i, j):
        q = {padded[i, j % COLS], padded[i, (j - 1) % COLS], padded[i + 1, j % COLS], padded[i + 1, (j - 1) % COLS]}
        return len(q) > 1 and 0 < i < ROWS

    def vert(i, j, inner):
        y = i * CELL
        a = j / COLS * 2 * np.pi
        if seam(i, j):
            y += jit[i, j % COLS, 0] * 0.055
            a += jit[i, j % COLS, 1] * 0.016
        rad = radius(i * CELL) - (0.42 - 0.12 * i / ROWS if inner else 0.0)
        d = v3(np.sin(a), 0, np.cos(a))
        return d * rad + UP * y, d, (a / (2 * np.pi) * AROUND, -y)

    soot = (dark, dark * 0.95, dark * 0.92, 1.0)
    raw = (1.18, 1.08, 1.0, 1.0)
    for i, j in zip(*np.where(own == ident)):
        q = [(i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)]
        o = [vert(a, b, False) for a, b in q]
        n = [vert(a, b, True) for a, b in q]
        flat = radius((i + 0.5) * CELL + 0.01) != radius((i + 0.5) * CELL)
        g.quad(BRICK, *[p[0] for p in o], uv=[p[2] for p in o], nrm=None if flat else [p[1] for p in o])
        k = [n[1], n[0], n[3], n[2]]
        g.quad(BRICK, *[p[0] for p in k], uv=[p[2] for p in k], col=soot, nrm=[-p[1] for p in k])
        for (a, b), other in (((0, 1), (i - 1, j)), ((1, 2), (i, j + 1)), ((2, 3), (i + 1, j)), ((3, 0), (i, j - 1))):
            oi, oj = other
            if 0 <= oi < ROWS and own[oi, oj % COLS] == ident:
                continue
            uv = [(o[a][2][0], o[a][2][1]), (o[b][2][0], o[b][2][1]),
                  (o[b][2][0] + 0.21, o[b][2][1] + 0.3), (o[a][2][0] + 0.21, o[a][2][1] + 0.3)]
            pts = [o[b][0], o[a][0], n[a][0], n[b][0]]
            g.quad(BRICK, *pts, uv=[uv[1], uv[0], uv[3], uv[2]], col=raw)
    return g


def band(g, y):
    r = radius(y)
    g.lathe("painted_metal", [(r - 0.01, y - 0.075), (r + 0.045, y - 0.07), (r + 0.04, y + 0.07), (r - 0.01, y + 0.075)],
            COLS, (0, 0, 0), lin(150, 142, 134))
    for a in (0.7, 0.7 + np.pi):
        t = rot(UP, a)
        g.box("rust_metal", t @ v3(0, y, r + 0.08), (0.22, 0.2, 0.12), t)


def rungs(g, y0, y1):
    t = rot(UP, np.pi * 1.25)
    for y in np.arange(y0, y1, 0.34):
        r = radius(y)
        g.box("rust_metal", t @ v3(0, y, r + 0.13), (0.42, 0.03, 0.03), t)
        for s in (-0.2, 0.2):
            g.box("rust_metal", t @ v3(s, y, r + 0.05), (0.03, 0.03, 0.18), t, WHITE, "fk")


def make():
    own, names = owners()
    out = {}
    for k, name in enumerate(names):
        if name == "crush":
            continue
        out[name] = shell(own, k, k)
    st = out["stump"]
    st.lathe("concrete", [(2.95, -0.2), (2.95, 0.32), (2.85, 0.42), (2.62, 0.42), (2.62, 0.95), (2.5, 1.08), (2.2, 1.1)], 32,
             (0, 0, 0), WHITE, False)
    t = rot(UP, 0.35)
    st.box("concrete", t @ v3(0, 1.35, 2.3), (1.3, 1.7, 0.5), t)
    st.box("painted_metal", t @ v3(0, 1.3, 2.56), (0.95, 1.25, 0.06), t, lin(92, 78, 66))
    for y in (6.9 + 1.4, 4.7):
        band(out["low"], y)
    for y in (11.6, 14.2):
        band(out["mid"], y)
    for y in (25.4, 27.6):
        band(out["high"], y)
    band(out["crown"], 31.0)
    rungs(out["low"], 4.6, 8.8)
    rungs(out["mid"], 11.0, 15.4)
    rungs(out["high"], 24.6, 28.0)
    rungs(out["crown"], 30.4, 31.8)
    out["plug"] = shell(own, 50, 60)
    for k in range(PANELS):
        g = shell(own, 100 + k, 70 + k)
        if len(g) == 0:
            continue
        # Panels tumble about their own middles.
        c = np.mean([np.mean(p, axis=0) for p in g.p], axis=0)
        g.p = [[q - c for q in p] for p in g.p]
        out["panel_%02d" % k] = (g, tuple(c))
    return out


def _chip(g, size, seed, mat, whole):
    """A block with knocked-off corners. Single bricks map to one brick of the texture."""
    import bmesh
    r = np.random.default_rng(seed)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    if not whole:
        bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=1, use_grid_fill=True)
    s = np.array(size)
    for v in bm.verts:
        p = np.array(v.co)
        far = np.sum(np.abs(p) > 0.49)
        q = p * s + r.normal(0, 0.012 if whole else 0.03, 3) * (s / s.max() + 0.25) * 0.5
        if far == 3 and r.random() < 0.55:
            q *= r.uniform(0.62, 0.92)
        elif far == 2 and r.random() < 0.3:
            q *= r.uniform(0.85, 0.96)
        v.co = q
    for f in bm.faces:
        f.smooth = False
    before = len(g)
    g.add_bmesh(bm, mat)
    if whole:
        for k in range(before, len(g)):
            uv = np.array(g.uv[k])
            g.uv[k] = [(3.0 + 0.125 + u * 0.55, 0.0417 + v * 0.33) for u, v in uv]
    bm.free()


def bits():
    out = {}
    for k, (name, size) in enumerate({"brick": (0.25, 0.083, 0.12), "half": (0.13, 0.083, 0.12)}.items()):
        g = Geo(k)
        _chip(g, size, 5 + k, BRICK, True)
        out[name] = g
    for k in range(3):  # lumps of several bricks still in mortar
        g = Geo(10 + k)
        r = np.random.default_rng(20 + k)
        for c in range(3 + k % 2):
            w = r.uniform(0.3, 0.55)
            _chip(g, (w, 0.15, r.uniform(0.24, 0.4)), 30 + k * 7 + c, BRICK, False)
            for i in range(len(g) - 48, len(g)):
                if i >= 0:
                    g.p[i] = [q + v3(0, c * 0.12 - 0.14, 0) + v3((c % 2) * 0.11, 0, (c % 3) * 0.05) for q in g.p[i]]
        out["lump_%d" % k] = g
    return out
