"""The wooden coaster, built where it stands: x is world x, z = 0 its middle, facing +Z.
Between CUT[0] and CUT[1] it comes apart into chunks, named for column, level and face."""
import numpy as np
from fair_wheel import WARM, bulb
from geo import Geo, UP, WHITE, lin, rot, unit, v3

BAY = 3.0
LEVEL = 3.2
X0, X1 = -108.0, 114.0
CUT = (20.0, 47.0)
PINE = [lin(255, 188, 128), lin(240, 170, 112), lin(255, 200, 144), lin(226, 164, 118)]
RAIL = lin(150, 70, 52)
KEYS = [(-112, 2.5), (-80, 17.0), (-46, 6.0), (-16, 14.5), (12, 5.0), (43, 20.0), (80, 6.5), (106, 12.0), (118, 9.0)]
TOP_HALF = 1.45


def height(x):
    for (a, ya), (b, yb) in zip(KEYS, KEYS[1:]):
        if a <= x <= b:
            return ya + (yb - ya) * (1 - np.cos((x - a) / (b - a) * np.pi)) / 2
    return KEYS[-1][1]


def beam(g, a, b, w, d, tint=None, face=(0, 0, 1)):
    a, b = np.asarray(a, dtype=float), np.asarray(b, dtype=float)
    ax = unit(b - a)
    side = unit(np.cross(face, ax))
    t = np.stack([side, ax, np.cross(side, ax)], -1)
    ln = np.linalg.norm(b - a)
    c = tint if tint is not None else PINE[g.r.integers(0, 4)]
    k = g.r.uniform(0.82, 1.1)
    g.box("wood_boards", (a + b) / 2, (w, ln, d), t, (c[0] * k, c[1] * k, c[2] * k, 1.0))


def spread(x, y):
    """Half the trestle's depth at height y: legs lean out toward the ground."""
    return TOP_HALF + 0.095 * max(height(x) - y, 0)


class Pile:
    def __init__(self):
        self.g = {}

    def __getitem__(self, key):
        if key not in self.g:
            self.g[key] = Geo(len(self.g) + 5)
        return self.g[key]


def key_of(x, level, side):
    if CUT[0] < x < CUT[1]:
        return "chunk_%d_%d_%s" % (int((x - CUT[0]) / 5.4), level, "f" if side > 0 else "k")
    return "west_%d" % int((x - X0) / 32.1) if x < CUT[0] else "east_%d" % int((x - CUT[1]) / 34.0)


def frame(pile):
    xs = [x for x in np.arange(X0, X1 + 0.1, BAY)]
    # Bents stand at the very ends of the gap, so nothing is left floating.
    xs = sorted({round(float(x), 3) for x in xs if not (abs(x - CUT[0]) < 1.4 or abs(x - CUT[1]) < 1.4)} | set(CUT))
    for i, x in enumerate(xs):
        top = height(x) - 0.25
        eps = -0.01 if x == CUT[0] else (0.01 if x == CUT[1] else 0)
        levels = max(int(np.ceil(top / LEVEL)), 1)
        for lv in range(levels):
            y0, y1 = lv * LEVEL, min((lv + 1) * LEVEL, top)
            if y1 - y0 < 0.2:
                continue
            for s in (-1, 1):
                g = pile[key_of(x + eps, lv, s)]
                beam(g, (x, y0 - (0.2 if lv == 0 else 0), s * spread(x, y0)), (x, y1, s * spread(x, y1)), 0.24, 0.24)
                if lv == 0:
                    g.box("concrete", (x, 0.08, s * spread(x, 0)), (0.6, 0.3, 0.6))
            g = pile[key_of(x + eps, lv, 1)]
            beam(g, (x + 0.16, y1, -spread(x, y1) - 0.2), (x + 0.16, y1, spread(x, y1) + 0.2), 0.12, 0.2, None, (1, 0, 0))
            f = 1 if (lv + i) % 2 else -1
            beam(g, (x - 0.16, y0 + 0.1, -f * spread(x, y0)), (x - 0.16, y1 - 0.1, f * spread(x, y1)), 0.09, 0.18, None, (1, 0, 0))
            if y1 - y0 > 2 and spread(x, y0) > 2.2:
                beam(g, (x + 0.02, y0, 0), (x + 0.02, y1, 0), 0.18, 0.18)
        # Outer raking legs on the tall bents.
        if top > 9 and i % 2 == 0:
            for s in (-1, 1):
                a, b = v3(x, 0, s * (spread(x, 0) + 1.7)), v3(x, top * 0.62, s * spread(x, top * 0.62))
                for lv in range(int(np.ceil(b[1] / LEVEL))):
                    t0, t1 = lv * LEVEL / b[1], min((lv + 1) * LEVEL / b[1], 1)
                    beam(pile[key_of(x + eps, lv, s)], a + (b - a) * t0, a + (b - a) * t1, 0.2, 0.2)
        if i + 1 == len(xs):
            break
        nx = xs[i + 1]
        mx = (x + nx) / 2
        for lv in range(levels + 1):
            y0, y1 = lv * LEVEL, (lv + 1) * LEVEL
            lo = min(height(x), height(nx)) - 0.25
            for s in (-1, 1):
                g = pile[key_of(mx, lv, s)]
                if y1 < lo:
                    beam(g, (x - 0.15, y1, s * (spread(x, y1) + 0.17)), (nx + 0.15, y1, s * (spread(nx, y1) + 0.17)), 0.2, 0.1)
                if y0 < lo - 1.0 and (i + lv) % 2 == 0:
                    t = min(y1, lo)
                    beam(g, (x, y0 + 0.1, s * (spread(x, y0) + 0.17)), (nx, t, s * (spread(nx, t) + 0.17)), 0.17, 0.08)
                    if (i + lv) % 4 == 0:
                        beam(g, (nx, y0 + 0.1, s * (spread(nx, y0) + 0.25)), (x, t, s * (spread(x, t) + 0.25)), 0.17, 0.08)


def track(g, path, bulbs=True, wrecked=False):
    """Stringers, sleepers, two rails, walk boards and a hand rail along points."""
    r = np.random.default_rng(len(path))
    path = [np.asarray(p, dtype=float) for p in path]
    for i, (a, b) in enumerate(zip(path, path[1:])):
        d = unit(b - a)
        side = v3(0, 0, 1)
        up = np.cross(side, d) if np.cross(side, d)[1] > 0 else np.cross(d, side)
        for s in (-0.85, 0.85):
            beam(g, a + side * s - up * 0.05, b + side * s - up * 0.05, 0.12, 0.26, None, up)
        for s in (-0.62, 0.62):
            g.tube("painted_metal", [a + side * s + up * 0.27, b + side * s + up * 0.27], 0.07, 6, RAIL, False)
        n = max(int(np.linalg.norm(b - a) / 0.75), 1)
        for k in range(n):
            if wrecked and r.random() < 0.16:
                continue
            p = a + (b - a) * (k + 0.5) / n + up * 0.14
            t = np.stack([d, up, np.cross(d, up)], -1)
            if wrecked:
                t = t @ rot(UP, r.normal(0, 0.05))
            wide = 2.3 if k % 2 or wrecked else 3.6
            g.box("wood_boards", p, (0.2, 0.12, wide), t, tuple(np.array(PINE[(i + k) % 4][:3]) * 0.85) + (1.0,))
        if wrecked:
            continue
        for s in (-1.7, 1.7):
            beam(g, a + side * s, a + side * s + UP * 1.15, 0.08, 0.08)
            beam(g, a + side * s + UP * 1.1, b + side * s + UP * 1.1, 0.08, 0.06)
            beam(g, a + side * s * 0.88 + up * 0.22, b + side * s * 0.88 + up * 0.22, 0.32, 0.05, None, up)
        if bulbs:
            m = max(int(np.linalg.norm(b - a) / 1.0), 1)
            for k in range(m):
                bulb(g, a + (b - a) * k / m + side * 1.78 + UP * 1.22, 0.095, WARM, ((i * m + k) / 5.0) % 1)


def flat(length, wrecked=True):
    """A torn length of track lying straight, along X, middle at the origin, deck up."""
    g = Geo(33)
    r = np.random.default_rng(int(length * 10))
    n = max(int(length / 2.2), 2)
    pts = [v3(-length / 2 + length * k / n, 0, 0) for k in range(n + 1)]
    track(g, pts, False, wrecked)
    for s in (-0.85, 0.85):  # splintered stringer ends
        for e in (-1, 1):
            beam(g, (e * length / 2, -0.05, s), (e * (length / 2 + r.uniform(0.3, 1.0)), r.uniform(-0.1, 0.25), s + r.normal(0, 0.1)), 0.06, 0.12)
    for s in (-0.62, 0.62):
        x = length / 2
        g.tube("painted_metal", [(x, 0.27, s), (x + 0.6, 0.36, s * 1.05), (x + 1.1, 0.62, s * 1.2)], 0.07, 6, RAIL)
    return g


def train(front):
    """One car, nose to -X, 2.7 m long, sitting on the rails (origin at rail height)."""
    g = Geo(40)
    body = lin(226, 150, 34) if front else lin(186, 34, 28)
    trim = lin(236, 222, 196)
    prof = [(-1.3, 0.25), (-1.3, 0.6), (-1.05, 0.85), (-0.55, 0.95), (-0.45, 0.62), (0.9, 0.62), (1.0, 1.15), (1.28, 1.15), (1.3, 0.25)]
    if front:
        prof = [(-1.85, 0.3), (-1.8, 0.5), (-1.45, 0.78), (-0.95, 0.98), (-0.55, 1.05)] + prof[4:]
    for s in (-0.68, 0.68):
        c = v3(0.1, 0.45, s)
        for (x0, y0), (x1, y1) in zip(prof, prof[1:] + prof[:1]):
            a, b = v3(x0, y0, s), v3(x1, y1, s)
            uv = [(q[0], -q[1]) for q in (c, a, b)]
            for tri in ([c, a, b], [c, b, a]):
                g.tri("painted_metal", tri, uv, body)
        beam_red = [v3(x, y + 0.02, s) for x, y in prof[2:7]]
        g.tube("painted_metal", beam_red, 0.05, 6, trim)
    for (x0, y0), (x1, y1) in zip(prof, prof[1:] + prof[:1]):
        p = [v3(x0, y0, -0.68), v3(x0, y0, 0.68), v3(x1, y1, 0.68), v3(x1, y1, -0.68)]
        g.quad("painted_metal", *p, col=body)
        g.quad("painted_metal", *p[::-1], col=body)
    for x in (-0.1, 0.72):
        g.box("cloth", (x, 0.72, 0), (0.45, 0.16, 1.2), None, (0.05, 0.04, 0.04, 1))
        g.box("cloth", (x + 0.24, 1.0, 0), (0.14, 0.62, 1.2), rot((0, 0, 1), -0.15), (0.05, 0.04, 0.04, 1))
        g.tube("painted_metal", [(x - 0.3, 0.7, -0.5), (x - 0.25, 1.0, -0.5), (x - 0.25, 1.0, 0.5), (x - 0.3, 0.7, 0.5)], 0.03, 5, trim)
    wheel = Geo(1)
    wheel.lathe("rust_metal", [(0, -0.05), (0.16, -0.05), (0.16, 0.05), (0, 0.05)], 10, (0, 0, 0), WHITE, False)
    for x in (-0.85, 0.85):
        for s in (-0.62, 0.62):
            g.add(wheel, (x, 0.16, s), rot((1, 0, 0), np.pi / 2))
        g.box("rust_metal", (x, 0.2, 0), (0.12, 0.12, 1.2))
    g.box("rust_metal", (1.45, 0.3, 0), (0.4, 0.08, 0.1))
    if front:
        for s in (-0.35, 0.35):
            bulb(g, (-1.72, 0.66, s), 0.1, (1.0, 0.86, 0.6), 0.0)
    return g


def planks():
    out = {}
    for k, (w, h, d) in enumerate(((0.16, 0.05, 2.2), (0.22, 0.05, 1.2), (0.12, 0.12, 1.7), (0.07, 0.03, 0.6))):
        g = Geo(60 + k)
        g.box("wood_boards", (0, 0, 0), (w, h, d), None, WHITE)
        g.box("wood_boards", (w * 0.2, 0, d * 0.52), (w * 0.4, h * 0.7, d * 0.2), None, (1.2, 1.1, 0.95, 1))
        out["plank_%d" % k] = g
    return out


def make():
    pile = Pile()
    frame(pile)
    for name, (a, b) in {"track_west": (X0, CUT[0] + 0.7), "track_mid": CUT, "track_east": (CUT[1] - 0.7, X1)}.items():
        n = int(round((b - a) / 1.5))
        track(pile[name], [v3(x, height(x), 0) for x in np.linspace(a, b, n + 1)])
    out = {}
    for name, g in pile.g.items():
        if len(g) == 0:
            continue
        if name.startswith("chunk"):
            c = np.mean([np.mean(p, axis=0) for p in g.p], axis=0)
            g.p = [[q - c for q in p] for p in g.p]
            out[name] = (g, tuple(c))
        else:
            out[name] = g
    out["flat_a"], out["flat_b"], out["flat_c"] = flat(11.5), flat(12.5), flat(8.0)
    out["car"], out["car_front"] = train(False), train(True)
    out.update(planks())
    return out
