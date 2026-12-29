"""Block B: the house beside the chimney, built from the slabs the wrecking ball knocks it
into. Walls are 0.32 m thick with toothed edges, papered inside; floors and roof are
slabs too. Every piece is exported about its own middle, named kind_side_column_row."""
import numpy as np
import town_buildings as tb
from geo import Geo, UP, WHITE, lin, rot, v3
from town_buildings import PAINT, STONE, WOOD, Side

W, D = 12.5, 13.0
GROUND, STOREY = 3.9, 3.25
TOP = GROUND + STOREY * 2 + 0.25
CREST = TOP + 0.95
THICK = 0.32
WALL = "plaster_flaking"
COLS, ROWS = 3, 3
PAPER = [lin(150, 146, 132), lin(148, 160, 142), lin(176, 146, 128)]


class Chunks:
    def __init__(self):
        self.all = {}

    def get(self, name):
        if name not in self.all:
            g = Geo(len(self.all) + 500)
            g.far = False
            g.wall = WALL
            self.all[name] = g
        return self.all[name]


def _lines(edges, step):
    out = []
    edges = sorted(set(np.round(edges, 4)))
    for a, b in zip(edges, edges[1:]):
        n = max(int(np.ceil((b - a) / step)), 1)
        out += list(a + (b - a) * np.arange(n) / n)
    return np.array(out + [edges[-1]])


def _wall(ch, key, s, holes, r):
    """Cells of brickwork, each owned by one of nine slabs."""
    drop = 1.25
    xs = _lines([0.0, s.w] + [v for h in holes for v in h[:2]], 0.42)
    ys = _lines([0.0, CREST, TOP - 0.45] + [v for h in holes for v in h[2:]] + [max(h[2] - drop, 0) for h in holes], 0.27)
    seeds = [((c + r.uniform(0.3, 0.7)) * s.w / COLS, (q + r.uniform(0.32, 0.68)) * CREST / ROWS, c, q)
             for c in range(COLS) for q in range(ROWS)]
    nx, ny = len(xs) - 1, len(ys) - 1
    own = np.full((ny + 2, nx + 2), -1)
    mx, my = (xs[1:] + xs[:-1]) / 2, (ys[1:] + ys[:-1]) / 2
    for j in range(ny):
        for i in range(nx):
            if any(h[0] < mx[i] < h[1] and h[2] < my[j] < h[3] for h in holes):
                continue
            d = [np.hypot(mx[i] - a, my[j] - b) + r.uniform(0, 0.75) for a, b, _, _ in seeds]
            own[j + 1, i + 1] = int(np.argmin(d))

    def name(k):
        return "wall_%s_%d_%d" % (key, seeds[k][2], seeds[k][3])

    def owner(x, y):
        j = np.clip(np.searchsorted(ys, y), 1, ny)
        i = np.clip(np.searchsorted(xs, x), 1, nx)
        if own[j, i] >= 0:
            return name(own[j, i])
        return name(int(np.argmin([np.hypot(x - a, y - b) for a, b, _, _ in seeds])))

    jit = r.uniform(-1, 1, (ny + 1, nx + 1, 2))

    def vert(j, i):
        q = own[j:j + 2, i:i + 2]
        inside = 0 < j < ny and 0 < i < nx and (q >= 0).all()
        if inside and len(np.unique(q)) > 1:
            return xs[i] + jit[j, i, 0] * 0.09, ys[j] + jit[j, i, 1] * 0.05
        return xs[i], ys[j]

    def soil(x, y, i):
        a = 0.0
        for h in holes:
            if h[0] < mx[i] < h[1] and y <= h[2] + 1e-3:
                a = max(a, 0.62 * np.clip(1 - (h[2] - y) / drop, 0, 1) ** 1.3)
        if y <= TOP - 0.44:
            a = max(a, 0.5 * np.clip(1 - (TOP - 0.45 - y) / 0.8, 0, 1))
        return (1.0, 1.0, 1.0, 1.0 - a)

    raw = (0.95, 0.93, 0.92, 1.0)
    for j in range(ny):
        for i in range(nx):
            k = own[j + 1, i + 1]
            if k < 0:
                continue
            g = ch.get(name(k))
            p = [vert(j, i), vert(j, i + 1), vert(j + 1, i + 1), vert(j + 1, i)]
            o = [s.at(x, y, 0) for x, y in p]
            n = [s.at(x, y, -THICK) for x, y in p]
            uv = [(x, -y) for x, y in p]
            g.quad(WALL, *o, uv=uv, col=[soil(x, y, i) for x, y in p])
            level = int(np.clip((my[j] - 0.2) / 3.5, 0, 2))
            g.quad("concrete", n[1], n[0], n[3], n[2], [uv[1], uv[0], uv[3], uv[2]], PAPER[level])
            for a, b, q in ((0, 1, own[j, i + 1]), (1, 2, own[j + 1, i + 2]), (2, 3, own[j + 2, i + 1]), (3, 0, own[j + 1, i])):
                if q == k:
                    continue
                e = [(uv[a][0], uv[a][1]), (uv[b][0], uv[b][1])]
                g.quad("brick_red", o[b], o[a], n[a], n[b],
                       [e[1], e[0], (e[0][0] + 0.15, e[0][1] + THICK), (e[1][0] + 0.15, e[1][1] + THICK)], raw)
    return owner


def _strip(ch, s, owner, profile, y_of, brackets):
    """A moulding along the wall top, shared out between the slabs below it."""
    n = int(s.w / 0.55)
    xs = np.linspace(0, s.w, n + 1)
    names = [owner((a + b) / 2, y_of) for a, b in zip(xs, xs[1:])]

    def pt(i, o, y):
        x = xs[i] - (o if i == 0 else 0) + (o if i == n else 0)
        return s.at(x, y, o)

    for i in range(n):
        g = ch.get(names[i])
        run = 0.0
        for (o0, y0), (o1, y1) in zip(profile, profile[1:]):
            ln = np.hypot(o1 - o0, y1 - y0)
            g.quad(STONE, pt(i, o0, y0), pt(i + 1, o0, y0), pt(i + 1, o1, y1), pt(i, o1, y1),
                   [(xs[i], -run), (xs[i + 1], -run), (xs[i + 1], -run - ln), (xs[i], -run - ln)])
            run += ln
        for j, flip in ((i, False), (i + 1, True)):
            other = names[j - 1] if not flip and j > 0 else (names[j] if flip and j < n else None)
            if other is None or other == names[i]:
                continue
            pts = [pt(j, o, y) for o, y in profile]
            for k in range(1, len(pts) - 1):
                t = [pts[0], pts[k + 1], pts[k]] if flip else [pts[0], pts[k], pts[k + 1]]
                g.tri(STONE, t[::-1], [(0, 0), (0.2, 0), (0.2, 0.2)])
        if brackets and i % 2 == 0:
            Side(g, s.o, s.x, s.w).box(STONE, xs[i] + 0.2, xs[i] + 0.33, y_of - 0.28, y_of - 0.08, 0.02, 0.32, tb.dirty(0.15), "kt")


def _coping(ch, s, owner, r):
    n = int(s.w / 1.25)
    ln = s.w / n
    for k in range(n):
        x = ln * (k + 0.5)
        g = ch.get(owner(x, CREST - 0.15))
        g.box(STONE, s.at(x, CREST + 0.07, -0.15), (ln - 0.02, 0.14, 0.46), s.turn @ rot(UP, r.normal(0, 0.008)))


def _deck(ch, kind, y, nx, nz, top_mat, r, thick=0.26):
    """A floor or the roof, in nx by nz ragged slabs, laths and joists showing below."""
    x1, z1 = W / 2 - THICK, D / 2 - THICK
    cx, cz = 17, 18
    xs, zs = np.linspace(-x1, x1, cx + 1), np.linspace(-z1, z1, cz + 1)
    own = np.full((cz + 2, cx + 2), -1)
    seeds = [((a + 0.5 + r.uniform(-0.15, 0.15)) / nx * 2 * x1 - x1, (b + 0.5 + r.uniform(-0.15, 0.15)) / nz * 2 * z1 - z1, a, b)
             for a in range(nx) for b in range(nz)]
    for j in range(cz):
        for i in range(cx):
            mx, mz = (xs[i] + xs[i + 1]) / 2, (zs[j] + zs[j + 1]) / 2
            own[j + 1, i + 1] = int(np.argmin([np.hypot(mx - a, mz - b) + r.uniform(0, 0.9) for a, b, _, _ in seeds]))
    jit = r.uniform(-0.16, 0.16, (cz + 1, cx + 1, 2))
    jit[[0, -1]] = 0
    jit[:, [0, -1]] = 0
    under = lin(150, 132, 112)
    for j in range(cz):
        for i in range(cx):
            k = own[j + 1, i + 1]
            g = ch.get("%s_%d_%d" % (kind, seeds[k][2], seeds[k][3]))
            c = [(j + 1, i), (j + 1, i + 1), (j, i + 1), (j, i)]
            p = [v3(xs[b] + jit[a, b, 0], y, zs[a] + jit[a, b, 1]) for a, b in c]
            q = [a - UP * thick for a in p]
            uv = [(a[0], a[2]) for a in p]
            g.quad(top_mat, *p, uv=uv, col=WHITE)
            g.quad(WOOD, q[3], q[2], q[1], q[0], [uv[3], uv[2], uv[1], uv[0]], under)
            for a, b, o in ((0, 1, own[j + 2, i + 1]), (1, 2, own[j + 1, i + 2]), (2, 3, own[j, i + 1]), (3, 0, own[j + 1, i])):
                if o != k:
                    g.quad(WOOD, q[a], q[b], p[b], p[a], None, under)
    return lambda x, z: "%s_%d_%d" % ((kind,) + seeds[int(np.argmin([np.hypot(x - a, z - b) for a, b, _, _ in seeds]))][2:])


def make():
    ch = Chunks()
    r = np.random.default_rng(114)
    base = Geo(1)
    sides = {
        "front": Side(base, (-W / 2, 0, D / 2), (1, 0, 0), W), "right": Side(base, (W / 2, 0, D / 2), (0, 0, -1), D),
        "back": Side(base, (W / 2, 0, -D / 2), (-1, 0, 0), W), "left": Side(base, (-W / 2, 0, -D / 2), (0, 0, 1), D),
    }
    frame = lin(150, 142, 128)
    for key, s in sides.items():
        holes, jobs = [], []
        if key == "front":
            holes.append((0.55, W - 0.55, 0.0, GROUND - 0.35))
        pitch = s.w / 3
        for f in range(3):
            for b in range(3):
                x = pitch * (b + 0.5)
                if f == 0 and (key == "front" or (key == "left" and b == 1)):
                    continue
                if f == 0 and b == 1:
                    h = (x - 0.6, x + 0.6, 0.0, 2.45)
                    jobs.append(("door", h))
                else:
                    y0 = GROUND + STOREY * (f - 1) + 0.85 if f else 1.15
                    h = (x - 0.675, x + 0.675, y0, y0 + (1.9 if f else 1.6))
                    jobs.append(("boards" if r.random() < (0.22 if f else 0.5) else "sash", h))
                holes.append(h)
        owner = _wall(ch, key, s, holes, r)
        for kind, h in jobs:
            q = Side(ch.get(owner(h[0] - 0.2, (h[2] + h[3]) / 2)), s.o, s.x, s.w)
            if kind == "door":
                tb.door(q, h[0], h[1], h[3], lin(110, 128, 104), r)
                continue
            tb.trim_opening(q, h, "flat")
            if kind == "sash":
                tb.sash(q, h, frame, r)
            else:
                tb.boarded(q, h, r)
        k = 1.0
        _strip(ch, s, owner, [(0.0, TOP - 0.42), (0.07 * k, TOP - 0.38), (0.07, TOP - 0.2), (0.2, TOP - 0.12), (0.42, TOP - 0.05),
                              (0.48, TOP), (0.48, TOP + 0.13), (0.0, TOP + 0.2)], TOP, True)
        _coping(ch, s, owner, r)
    s = sides["front"]
    for k, (a, b) in enumerate(((0.55, W / 2), (W / 2, W - 0.55))):
        q = Side(ch.get("shop_front_%d_0" % k), s.o, s.x, s.w)
        tb.shop_front(q, a, b, GROUND - 0.35, "yellow", r, True, 0.3)
    tb.fire_escape(Side(ch.get("escape_front_1_1"), s.o, s.x, s.w), W / 2, [GROUND + 0.55, GROUND + STOREY + 0.55], r)
    _deck(ch, "floor", GROUND, 2, 2, WOOD, r)
    _deck(ch, "upper", GROUND + STOREY, 2, 2, WOOD, r)
    at = _deck(ch, "roof", TOP + 0.25, 3, 2, "roof_felt", r)
    y = TOP + 0.25
    tb.water_tank(ch.get("tank_roof_0_0"), (0.5, y, -2.4), r)
    for x, z in ((2.8, 0.5), (-2.6, 2.4)):
        tb.air_unit(ch.get(at(x, z)), (x, y, z), r)
    g = ch.get(at(-2.4, -2.0))
    g.box(PAINT, (-2.4, y + 0.2, -2.0), (1.8, 0.4, 2.6), None, lin(120, 118, 112), "b")
    for sg in (-1, 1):
        g.box("glass_dark", (-2.4 - sg * 0.45, y + 0.62, -2.0), (1.02, 0.05, 2.5), rot((0, 0, 1), sg * 0.5))
    out = {}
    for name, g in ch.all.items():
        p = np.array(g.p).reshape(-1, 3)
        c = (p.min(0) + p.max(0)) / 2
        g.p = [[q - c for q in t] for t in g.p]
        out[name] = (g, tuple(c))
    return out
