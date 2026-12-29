"""Small mesh kit for build_cars.py. Plain numpy, in game space: x right, y up, forward -z.

Every vertex carries its own normal, a UV in metres and two marks: how close it is to an edge
(paint chips there first) and how worn it starts out. Blender only bakes the shading and exports.
"""
import bpy  # noqa: F401  (must load before mathutils)
import numpy as np
from scipy.interpolate import PchipInterpolator

TAU = np.pi * 2


def vec(*a):
    return np.array(a, float)


def unit(v):
    n = np.linalg.norm(v, axis=-1, keepdims=True)
    return v / np.maximum(n, 1e-12)


def lerp(a, b, t):
    return a + (b - a) * t


class Mesh:
    def __init__(self, v, n, uv, e, f):
        self.v, self.n = np.asarray(v, float).reshape(-1, 3), np.asarray(n, float).reshape(-1, 3)
        self.uv = np.asarray(uv, float).reshape(-1, 2)
        self.e = np.broadcast_to(np.asarray(e, float), (len(self.v),)).copy()
        self.f = np.asarray(f, int).reshape(-1, 3)
        self.wear = 0.0

    def move(self, *d):
        self.v = self.v + vec(*d)
        return self

    def turn(self, axis, deg):
        a = np.radians(deg)
        c, s = np.cos(a), np.sin(a)
        i, j = [(1, 2), (2, 0), (0, 1)]["xyz".index(axis)]
        m = np.eye(3)
        m[i, i] = m[j, j] = c
        m[i, j], m[j, i] = -s, s
        self.v, self.n = self.v @ m.T, self.n @ m.T
        return self

    def aim(self, at, d):
        """Point local +y along d and move to at."""
        d = unit(np.asarray(d, float))
        ref = vec(1, 0, 0) if abs(d[0]) < 0.9 else vec(0, 0, 1)
        x = unit(np.cross(d, ref))
        m = np.stack([x, d, np.cross(x, d)], 1)
        self.v, self.n = self.v @ m.T + at, self.n @ m.T
        return self

    def mirror(self):
        s = vec(-1, 1, 1)
        m = Mesh(self.v * s, self.n * s, self.uv, self.e, self.f[:, ::-1])
        m.wear = self.wear
        return m

    def warp(self, fn):
        """Bend by any function of position, keeping normals right."""
        h = 1e-4
        j = np.stack([(fn(self.v + h * a) - fn(self.v - h * a)) / (2 * h) for a in np.eye(3)], 2)
        self.v, self.n = fn(self.v), unit(np.einsum("nji,nj->ni", np.linalg.inv(j), self.n))
        return self

    def worn(self, w):
        self.wear = w
        return self


def join(parts):
    v, n, uv, e, f, k = [], [], [], [], [], 0
    for p in parts:
        v.append(p.v), n.append(p.n), uv.append(p.uv), e.append(p.e), f.append(p.f + k)
        k += len(p.v)
    return Mesh(*(np.concatenate(a) for a in (v, n, uv, e, f)))


# --- surfaces ---------------------------------------------------------------------------------


def _arc_uv(p):
    du = np.linalg.norm(np.diff(p, axis=0), axis=2).mean(1)
    dv = np.linalg.norm(np.diff(p, axis=1), axis=2).mean(0)
    u, v = np.r_[0, np.cumsum(du)], np.r_[0, np.cumsum(dv)]
    return np.stack(np.meshgrid(u, v, indexing="ij"), 2)


def _grid_normals(p, wrap=False):
    if wrap:
        q = np.concatenate([p[-2:-1], p, p[1:2]])
        du = (q[2:] - q[:-2])
    else:
        du = np.gradient(p, axis=0)
    return unit(np.cross(du, np.gradient(p, axis=1)))


def _quads(a, b):
    i = np.arange(a * b).reshape(a, b)
    q = [i[:-1, :-1], i[1:, :-1], i[1:, 1:], i[:-1, 1:]]
    q = [k.ravel() for k in q]
    return np.concatenate([np.stack([q[0], q[1], q[2]], 1), np.stack([q[0], q[2], q[3]], 1)])


def _clean(m):
    a, b, c = (m.v[m.f[:, i]] for i in range(3))
    m.f = m.f[np.linalg.norm(np.cross(b - a, c - a), axis=1) > 1e-9]
    return m


def grid(p, e=0.0, wrap=False):
    """p[i, j] are points; the front faces along d/di x d/dj."""
    p = np.asarray(p, float)
    e = np.broadcast_to(e, p.shape[:2])
    return _clean(Mesh(p, _grid_normals(p, wrap), _arc_uv(p), e.ravel(), _quads(*p.shape[:2])))


def rect(u0, u1, v0, v1, nu, nv):
    u, v = np.meshgrid(np.linspace(u0, u1, nu + 1), np.linspace(v0, v1, nv + 1), indexing="ij")
    return np.stack([u, v], 2)


def ruled(low, high, nv):
    low, high = np.asarray(low, float), np.asarray(high, float)
    t = np.linspace(0, 1, nv + 1)[None, :, None]
    return low[:, None] * (1 - t) + high[:, None] * t


def _face_out(surf, g, away):
    p = surf(g[..., 0], g[..., 1])
    n = _grid_normals(p)
    d = p - away if len(np.shape(away)) == 1 else np.broadcast_to(away[0], p.shape)
    return p if np.nansum(n * d) > 0 else p[::-1]


def patch(surf, g, away, lift=0.0, e=0.0):
    p = _face_out(surf, g, away)
    if lift:
        p = p + _grid_normals(p) * lift
    return grid(p, e)


def _support(p, inset, near):
    """Pull the first and last rows in and tuck a second row close behind them."""
    a, b = unit(p[0] - p[1]), unit(p[-1] - p[-2])
    first, last = p[0] - a * inset, p[-1] - b * inset
    return np.concatenate([[first, first - a * near], p[1:-1], [last - b * near, last]])


def panel(surf, g, away, r=0.006, gap=0.007, depth=0.022, lift=0.0, near=0.012):
    """A pressed sheet: a surface with rolled edges, set back from its seams by half a gap."""
    p = _face_out(surf, g, away)
    if lift:
        p = p + _grid_normals(p) * lift
    p = _support(p, r + gap / 2, near)
    p = _support(p.swapaxes(0, 1), r + gap / 2, near).swapaxes(0, 1)
    a, b = p.shape[:2]
    n = _grid_normals(p)
    e = np.zeros((a, b))
    e[[0, -1]] = 0.75
    e[:, [0, -1]] = 0.75
    top = grid(p, e)
    top.n = n.reshape(-1, 3)
    o = np.zeros_like(p)
    o[0] += unit(p[0] - p[1])
    o[-1] += unit(p[-1] - p[-2])
    o[:, 0] += unit(p[:, 0] - p[:, 1])
    o[:, -1] += unit(p[:, -1] - p[:, -2])
    o = unit(o - n * (o * n).sum(2, keepdims=True))
    i = [(k, 0) for k in range(a - 1)] + [(a - 1, k) for k in range(b - 1)]
    i += [(k, b - 1) for k in range(a - 1, 0, -1)] + [(0, k) for k in range(b - 1, -1, -1)]
    i = tuple(np.array(i).T)
    pb, nb, ob = p[i], n[i], o[i]
    rings = np.stack([pb, pb + ob * r * 0.7 - nb * r * 0.3, pb + ob * r - nb * r, pb + ob * r - nb * (r + depth)], 1)
    norms = np.stack([nb, unit(nb + ob), ob, ob], 1)
    k = rings.shape[0]
    f = _quads(k, 4)[:, ::-1]
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(pb, axis=0), axis=1))]
    uv = np.stack(np.broadcast_arrays(s[:, None], np.array([0, 0.008, 0.012, 0.012 + depth])[None]), 2)
    rim = Mesh(rings, norms, uv, np.broadcast_to([0.75, 1, 1, 0.8], (k, 4)).ravel(), f)
    return _clean(join([top, rim]))


class Shell:
    """A car's lower body. s runs over the section: 0 is the top centre line, +-EDGE the bonnet
    or window edge, +-SIDE the widest line, +-1 the sill. Each keyed curve is smooth along z."""

    EDGE, SIDE = 0.45, 0.68

    def __init__(self, z, bow=(0.0, 0.0), crease=0.12, **curves):
        self.z = z
        self.c = {k: PchipInterpolator(z, v) for k, v in curves.items()}
        self.bow, self.crease = bow, crease
        self.extra = None

    def __call__(self, z, s):
        z, s = np.broadcast_arrays(np.asarray(z, float), np.asarray(s, float))
        side, q = np.where(s < 0, -1.0, 1.0), np.abs(s)
        zc = np.clip(z, self.z[0], self.z[-1])
        w, ye, yt, yc, y0, xb, tuck = (self.c[k](zc) for k in ("w", "ye", "yt", "yc", "y0", "xb", "tuck"))
        t = np.clip(q / self.EDGE, 0, 1)
        x, y = xb * t, yt - (yt - ye) * t**2.4
        slope = -2.4 * (yt - ye) / xb
        t = np.clip((q - self.EDGE) / (self.SIDE - self.EDGE), 0, 1)
        reach = (w - xb) * 0.62
        drop = (ye - yc) * 0.42
        bx, by = _bez(t, xb, xb + reach, w + drop * -self.crease, w), _bez(t, ye, ye + slope * reach, yc + drop, yc)
        x, y = np.where(q > self.EDGE, bx, x), np.where(q > self.EDGE, by, y)
        t = np.clip((q - self.SIDE) / (1 - self.SIDE), 0, 1)
        h = yc - y0
        cx, cy = _bez(t, w, w - h * self.crease * 0.33, w - tuck * 0.25, w - tuck), _bez(t, yc, yc - h * 0.33, y0 + h * 0.3, y0)
        x, y = np.where(q > self.SIDE, cx, x), np.where(q > self.SIDE, cy, y)
        k = 1 - (x / w) ** 2
        front = np.clip((self.z[0] * 0.55 - z) / (-self.z[0] * 0.45), 0, 1) ** 2
        back = np.clip((z - self.z[-1] * 0.55) / (self.z[-1] * 0.45), 0, 1) ** 2
        p = np.stack([x * side, y, z - self.bow[0] * k * front + self.bow[1] * k * back], -1)
        return p if self.extra is None else self.extra(p, z, s)

    def s_at(self, z, y):
        """The s (0..1) where the side of the body passes height y."""
        s = np.linspace(self.EDGE, 1, 160)
        out = []
        for zz, yy in zip(np.atleast_1d(z), np.broadcast_to(y, np.shape(np.atleast_1d(z)))):
            h = self(np.full(160, zz), s)[:, 1]
            out.append(np.interp(-yy, -h, s))
        return np.array(out)


def _bez(t, a, b, c, d):
    u = 1 - t
    return u**3 * a + 3 * u * u * t * b + 3 * u * t * t * c + t**3 * d


# --- solids -----------------------------------------------------------------------------------


def rbox(size, b=0.008, at=(0, 0, 0)):
    """A box with worn-off corners."""
    h = np.asarray(size, float) / 2
    b = min(b, h.min() * 0.95)
    plain = h.min() < 0.0085  # too thin for its corners to show
    if plain:
        b = 0.0
    sg = np.array([[x, y, z] for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)], float)
    v, n, uv = [], [], []
    for a in range(3):
        for s in sg:
            p = s * (h - b)
            p[a] = s[a] * h[a]
            v.append(p)
            n.append(np.eye(3)[a] * s[a])
            uv.append(np.delete(p, a))
    v, n, uv = np.array(v), np.array(n), np.array(uv)
    idx = lambda a, s: a * 8 + int((s[0] > 0) * 4 + (s[1] > 0) * 2 + (s[2] > 0))  # noqa: E731
    f, g = [], []
    for a in range(3):
        b1, c1 = (a + 1) % 3, (a + 2) % 3
        for sa in (-1, 1):
            q = []
            for sb, sc in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                s = np.zeros(3)
                s[[a, b1, c1]] = sa, sb, sc
                q.append(idx(a, s))
            f += [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]
            for sb in (-1, 1):  # edge between faces a and b1
                q = []
                for face, sc in ((a, -1), (a, 1), (b1, 1), (b1, -1)):
                    s = np.zeros(3)
                    s[[a, b1, c1]] = sa, sb, sc
                    q.append(idx(face, s) + 24)
                g += [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]
    g += [[idx(0, s) + 24, idx(1, s) + 24, idx(2, s) + 24] for s in sg]
    v, n, uv = np.tile(v, (2, 1)), np.tile(n, (2, 1)), np.tile(uv, (2, 1))
    if plain:
        v, n, uv, g = v[:24], n[:24], uv[:24], []
    f = np.array(f + g)
    c = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    bad = (c * v[f].mean(1)).sum(1) < 0
    f[bad] = f[bad][:, ::-1]
    return Mesh(v, n, uv, 0.3 if plain else np.r_[np.zeros(24), np.ones(24)], f).move(*at)


def lathe(profile, seg=24, sharp=38, e=0.15, arc=TAU):
    """Turn (radius, x) points round the x axis. Going +x on the outside faces outwards."""
    pr = np.asarray(profile, float)
    d = unit(np.diff(pr, axis=0))
    nr = np.stack([d[:, 1], -d[:, 0]], 1)
    pts, nrm, segs = [], [], []
    for i in range(len(d)):
        a, b = nr[i], nr[i]
        if i > 0 and nr[i] @ nr[i - 1] > np.cos(np.radians(sharp)):
            a = unit(nr[i] + nr[i - 1])
        if i < len(d) - 1 and nr[i] @ nr[i + 1] > np.cos(np.radians(sharp)):
            b = unit(nr[i] + nr[i + 1])
        if i > 0 and np.allclose(nrm[-1], a):
            segs.append((len(pts) - 1, len(pts)))
            pts.append(pr[i + 1]), nrm.append(b)
        else:
            segs.append((len(pts), len(pts) + 1))
            pts += [pr[i], pr[i + 1]]
            nrm += [a, b]
    pts, nrm = np.array(pts), np.array(nrm)
    t = np.linspace(0, arc, seg + 1)[:, None]
    ring = lambda q: np.stack([np.broadcast_to(q[:, 1], (seg + 1, len(q))), q[:, 0] * np.cos(t), q[:, 0] * np.sin(t)], 2)  # noqa: E731
    v, n = ring(pts), ring(nrm)
    k = len(pts)
    along = np.r_[0, np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]
    uv = np.stack(np.broadcast_arrays(t * pts[:, 0].max(), along[None]), 2)
    f = []
    for i in range(seg):
        for a, b in segs:
            f += [[i * k + a, i * k + b, (i + 1) * k + b], [i * k + a, (i + 1) * k + b, (i + 1) * k + a]]
    m = Mesh(v, n, uv, e, f)
    c = np.cross(m.v[m.f[:, 1]] - m.v[m.f[:, 0]], m.v[m.f[:, 2]] - m.v[m.f[:, 0]])
    bad = (c * m.n[m.f].sum(1)).sum(1) < 0
    m.f[bad] = m.f[bad][:, ::-1]
    return _clean(m)


def drum(r, length, seg=16, b=0.006, e=0.15):
    """A closed cylinder along x, centred."""
    h = length / 2
    if r < 0.04 or length < 0.02:
        return lathe([(0, -h), (r, -h), (r, h), (0, h)], seg, 50, e)
    return lathe([(0, -h), (r - b, -h), (r, -h + b), (r, h - b), (r - b, h), (0, h)], seg, 50, e)


def fillet(pts, rad=0.06, seg=3):
    """Round the corners of a bent tube."""
    p = [np.asarray(q, float) for q in pts]
    out = [p[0]]
    for a, b, c in zip(p, p[1:], p[2:]):
        la, lc = np.linalg.norm(a - b), np.linalg.norm(c - b)
        r = min(rad, la * 0.45, lc * 0.45)
        s, t = b + (a - b) / la * r, b + (c - b) / lc * r
        out += [(1 - k) ** 2 * s + 2 * k * (1 - k) * b + k * k * t for k in np.linspace(0, 1, seg + 1)]
    return np.array(out + [p[-1]])


def tube(path, r, n=8, caps=True, e=0.1, closed=False, flat=1.0):
    p = np.asarray(path, float)
    if closed:
        p = np.concatenate([p, p[:1]])
    d = np.gradient(p, axis=0)
    if closed:
        d[0] = d[-1] = p[1] - p[-2]
    d = unit(d)
    x = np.cross(d[0], vec(0, 1, 0) if abs(d[0][1]) < 0.9 else vec(1, 0, 0))
    xs = []
    for k in d:
        x = unit(x - k * (x @ k))
        xs.append(x)
    xs = np.array(xs)
    if closed:  # spread the twist left after one lap
        tw = np.arctan2(np.cross(xs[-1], xs[0]) @ d[0], xs[-1] @ xs[0]) * np.linspace(0, 1, len(p))[:, None]
        xs = xs * np.cos(tw) + np.cross(d, xs) * np.sin(tw)
    ys = np.cross(d, xs)
    a = np.linspace(0, TAU, n + 1)
    r = np.broadcast_to(r, len(p))
    nn = xs[:, None] * np.cos(a)[None, :, None] + ys[:, None] * np.sin(a)[None, :, None] * flat
    v = p[:, None] + nn * r[:, None, None]
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]
    uv = np.stack(np.broadcast_arrays(a[None] * r.max(), s[:, None]), 2)
    parts = [Mesh(v, unit(nn), uv, e, _quads(len(p), n + 1)[:, ::-1])]
    m = parts[0]
    c = np.cross(m.v[m.f[:, 1]] - m.v[m.f[:, 0]], m.v[m.f[:, 2]] - m.v[m.f[:, 0]])
    if (c * m.n[m.f].sum(1)).sum() < 0:
        m.f = m.f[:, ::-1]
    if caps and not closed:
        for ring, dr in ((v[0, :-1], -d[0]), (v[-1, :-1], d[-1])):
            f = [[0, i, i + 1] for i in range(1, n - 1)]
            c = np.cross(ring[1] - ring[0], ring[2] - ring[0])
            f = f if c @ dr > 0 else [q[::-1] for q in f]
            parts.append(Mesh(ring, np.tile(dr, (n, 1)), ring[:, :2] * 1.0, 0.8, f))
    return _clean(join(parts))


def rivet(at, d, r=0.011, seg=5):
    """A domed head standing on a surface."""
    m = lathe([(r, 0), (r * 0.8, r * 0.55), (0, r * 0.75)], seg, 80, 0.7)
    m.v, m.n = m.v[:, [1, 0, 2]] * vec(1, 1, -1), m.n[:, [1, 0, 2]] * vec(1, 1, -1)
    return m.aim(np.asarray(at, float), d)


def bolt(at, d, r=0.014):
    """Hexagon head."""
    m = lathe([(r * 1.15, 0), (r, r * 0.8), (0, r * 0.95)], 6, 20, 0.7)
    m.v, m.n = m.v[:, [1, 0, 2]] * vec(1, 1, -1), m.n[:, [1, 0, 2]] * vec(1, 1, -1)
    return m.aim(np.asarray(at, float), d)


def plate(outline, thick, b=0.004):
    """A flat cut sheet in the xy plane (outline runs anticlockwise), centred on z."""
    p = np.asarray(outline, float)
    prev, nxt = np.roll(p, 1, 0), np.roll(p, -1, 0)
    en = lambda a, c: unit(np.stack([(c - a)[:, 1], -(c - a)[:, 0]], 1))  # noqa: E731
    n0, n1 = en(prev, p), en(p, nxt)
    o = n0 + n1
    o = o / np.maximum((o * n0).sum(1, keepdims=True), 0.3)
    q, h, k = p - o * b, thick / 2, len(p)
    parts = []
    tri = _ears(q)
    for s in (1, -1):
        v = np.c_[q, np.full(k, h * s)]
        parts.append(Mesh(v, np.tile([0, 0, s], (k, 1)), q, 0.0, tri if s > 0 else tri[:, ::-1]))
    for i in range(k):
        j = (i + 1) % k
        n = n1[i]
        ring = [(q, h, (0, 0, 1)), (p, h - b, (*n, 0)), (p, b - h, (*n, 0)), (q, -h, (0, 0, -1))]
        v = [[*w[a], z] for w, z, _ in ring for a in (i, j)]
        nn = [m for _, _, m in ring for _ in (i, j)]
        d = np.linalg.norm(p[j] - p[i])
        uv = [[x, y] for y in (0, b, thick, thick + b) for x in (0, d)]
        f = [t for r in range(3) for t in ([2 * r, 2 * r + 2, 2 * r + 3], [2 * r, 2 * r + 3, 2 * r + 1])]
        parts.append(Mesh(v, nn, uv, 1.0, f))
    return _clean(join(parts))


def _ears(p):
    from mathutils.geometry import tessellate_polygon
    from mathutils import Vector

    t = np.array(tessellate_polygon([[Vector((*q, 0)) for q in p]]))
    a, b, c = p[t[:, 0]], p[t[:, 1]], p[t[:, 2]]
    area = (b - a)[:, 0] * (c - a)[:, 1] - (b - a)[:, 1] * (c - a)[:, 0]
    t[area < 0] = t[area < 0][:, ::-1]
    return t


class Part:
    """One node of the model: meshes by material name. origin is where its node sits."""

    def __init__(self, origin=None):
        self.origin, self.items = origin, []

    def add(self, mat, *meshes, both=False):
        for m in meshes:
            self.items.append((mat, m))
            if both:
                self.items.append((mat, m.mirror()))
        return self

    def tris(self):
        return sum(len(m.f) for _, m in self.items)
