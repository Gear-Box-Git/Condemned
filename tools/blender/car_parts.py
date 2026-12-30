"""Pieces shared by the cars: wheels, engines, drivers, panels round wheel arches."""
import numpy as np
from car_kit import (TAU, Mesh, Part, Shell, bolt, drum, fillet, grid, join, lathe, lerp, panel, patch, plate, rbox, rect,
                     rivet, ruled, tube, unit, vec)

E, S = Shell.EDGE, Shell.SIDE


# --- bodywork ---------------------------------------------------------------------------------


class Arch:
    def __init__(self, z, y, r):
        self.z, self.y, self.r = z, y, r


def low_edge(sh, z0, z1, arch, step):
    """The bottom line of a side panel in (z, s): along the sill and up over the wheel."""
    if arch is None:
        z = np.linspace(z0, z1, max(2, round((z1 - z0) / step)) + 1)
        return np.stack([z, np.ones(len(z))], 1)
    y0 = float(sh.c["y0"](arch.z))
    half = np.sqrt(arch.r**2 - (y0 - arch.y) ** 2)
    a0 = np.arctan2(y0 - arch.y, half)
    a, b = arch.z - half, arch.z + half
    pts = []
    if a > z0 + 0.03:
        z = np.linspace(z0, a, max(1, round((a - z0) / step)) + 1)[:-1]
        pts += [(q, 1.0) for q in z]
    th = np.linspace(np.pi - a0, a0, 19)
    z, y = arch.z + np.cos(th) * arch.r, arch.y + np.sin(th) * arch.r
    pts += list(zip(np.clip(z, z0, z1), sh.s_at(z, y)))
    if b < z1 - 0.03:
        z = np.linspace(b, z1, max(1, round((z1 - b) / step)) + 1)[1:]
        pts += [(q, 1.0) for q in z]
    return np.array(pts)


def side_panel(sh, z0, z1, arch=None, top=E, rows=7, step=0.072, both=1, **kw):
    low = low_edge(sh, z0, z1, arch, step)
    zt = 0.45 * low[:, 0] + 0.55 * np.linspace(z0, z1, len(low))
    high = np.stack([zt, np.full(len(low), top)], 1)
    return panel(sh, ruled(low, high, rows), vec(0, 0.55, (z0 + z1) / 2), **kw)


def flare(sh, arch, out=0.042, width=0.075, seg=18):
    y0 = float(sh.c["y0"](arch.z))
    a0 = np.arcsin(np.clip((y0 - arch.y + 0.01) / arch.r, -1, 1))
    th = np.linspace(np.pi - a0, a0, seg + 1)
    rows = [(width, 0.001), (width * 0.82, out * 0.45), (width * 0.42, out * 0.93),
            (0.004, out), (-0.008, -0.012)]
    p, e = [], []
    for dr, lift in rows:
        r = arch.r + dr
        z, y = arch.z + np.cos(th) * r, np.maximum(arch.y + np.sin(th) * r, y0 - 0.01)
        s = sh.s_at(z, y)
        k = sh(z, np.minimum(s, 1.0))
        nrm = unit(np.stack([np.ones(len(z)), 0.0 * z, 0.0 * z], 1))
        if dr < width * 0.5:  # keep the lip straight where the body curves in at the shoulder
            q = sh(z, sh.s_at(z, np.minimum(y, float(sh.c["yc"](arch.z)))))
            k[:, 0] = lerp(k[:, 0], q[:, 0], 0.75)
        k[:, 1] = np.maximum(k[:, 1], y) if dr < width * 0.5 else k[:, 1]
        p.append(k + nrm * lift)
        e.append(np.full(len(z), 1.0 if -0.01 < dr < 0.01 else 0.1))
    p, e = np.array(p), np.array(e).T
    p = p.swapaxes(0, 1)
    m = grid(p, e)
    return m if (m.n[:, 0]).mean() > 0 else grid(p[::-1], e[::-1])


def flare_bolts(sh, arch, n=7, out=0.042, width=0.075, r=0.009):
    th = np.linspace(np.radians(160), np.radians(20), n)
    z, y = arch.z + np.cos(th) * (arch.r + width * 0.62), arch.y + np.sin(th) * (arch.r + width * 0.62)
    p = sh(z, sh.s_at(z, y))
    return [rivet(q + vec(out * 0.74, 0, 0), (1, 0.35, 0), r) for q in p]


def well(sh, arch, x0, low, seg=11):
    """Dark liner inside a wheel arch."""
    r = arch.r + 0.012
    a0 = np.arcsin(np.clip((low - arch.y) / r, -1, 1))
    th = np.linspace(a0, np.pi - a0, seg + 1)
    y, z = arch.y + np.sin(th) * r, arch.z + np.cos(th) * r
    x1 = sh(z, sh.s_at(z, np.maximum(y, float(sh.c["y0"](arch.z)))))[:, 0] - 0.012
    ring = lambda x, rr: np.stack([np.broadcast_to(x, seg + 1), y, z], 1)  # noqa: E731
    m = grid(np.stack([ring(x0, r), ring(x1, r)], 1))
    if (m.n * (vec(0, arch.y, arch.z) - m.v)).sum() < 0:
        m = grid(np.stack([ring(x1, r), ring(x0, r)], 1))
    mid = ring(x0, r)
    mid[:, 1] = low
    w = grid(np.stack([ring(x0, r), mid], 1))
    return [m, w if w.n[:, 0].mean() > 0 else grid(np.stack([mid, ring(x0, r)], 1))]


def end_ring(sh, z, n=25, rows=3):
    """The outline of the body at one end: over the top, down the sides, and the straight sill."""
    s = np.concatenate([-np.linspace(1, S, 7), -np.linspace(S, E, 6)[1:], np.linspace(-E, E, n)[1:-1],
                        np.linspace(E, S, 6), np.linspace(S, 1, 7)[1:]])
    return sh(np.full(len(s), z), s)


def shrink(ring, d, dz):
    """Pull an end outline in by d all round and push it dz along the car."""
    lo, hi = ring[:, 1].min(), ring[:, 1].max()
    c, h, w = (lo + hi) / 2, (hi - lo) / 2, np.abs(ring[:, 0]).max()
    out = ring.copy()
    out[:, 0] *= 1 - d / w
    out[:, 1] = c + (ring[:, 1] - c) * (1 - d / h)
    out[:, 2] += dz
    return out


def end_cap(sh, z, steps, marks=None):
    """Close an end of the body with a rolled edge: steps are (inset, dz) pairs."""
    ring = end_ring(sh, z)
    loops = [shrink(ring, d, dz) for d, dz in steps]
    p = np.stack(loops, 1)
    e = np.broadcast_to(np.array(marks if marks else [0.0] * len(steps)), p.shape[:2])
    m = grid(p, e)
    ref = vec(0, ring[:, 1].mean(), z * 0.8)
    m = m if (m.n * (m.v - ref)).sum() > 0 else grid(p[::-1], e[::-1])
    # the straight strip under the end
    a, b = p[0], p[-1]
    q = np.stack([lerp(a, b, t) for t in np.linspace(0, 1, 9)])
    u = grid(q)
    return m, (u if u.n[:, 1].mean() < 0 else grid(q[::-1])), loops[-1]


def end_plate(loop, z, facing):
    """Flat back wall inside an end outline."""
    hi = loop.copy()
    hi[:, 2] = z
    lo = hi.copy()
    lo[:, 1] = loop[:, 1].min()
    p = np.stack([lo, lerp(lo, hi, 0.5), hi], 1)
    m = grid(p)
    return m if m.n[:, 2].mean() * facing > 0 else grid(p[::-1])


def sweep(path, prof, up=vec(0, 1, 0), e=None):
    """Run a closed (out, up) profile along a path; out is square to the path, level."""
    path, prof = np.asarray(path, float), np.asarray(prof, float)
    d = unit(np.gradient(path, axis=0))
    o = unit(np.cross(d, up))
    if (o * (path - path.mean(0) + vec(0, 0, np.sign(path[len(path) // 2, 2])))).sum() < 0:
        o = -o
    pr = np.concatenate([prof, prof[:1]])
    p = path[:, None] + o[:, None] * pr[None, :, :1] + up * pr[None, :, 1:]
    ee = 0.1 if e is None else np.broadcast_to(np.r_[e, e[0]], p.shape[:2])
    m = grid(p, ee)
    ctr = np.repeat(path, len(pr), 0)
    return m if (m.n * (m.v - ctr)).sum() > 0 else grid(p[::-1], ee if e is None else ee[::-1])


def on_body(sh, pts, lift=0.0, side=1):
    """Points and outward normals on the body at (z, s)."""
    out = []
    for z, s in pts:
        h = 1e-3
        a = sh(z + h, s) - sh(z - h, s)
        b = sh(z, s + h) - sh(z, s - h)
        n = unit(np.cross(a, b))
        p = sh(z, s)
        if n @ (p - vec(0, 0.5, z)) < 0:
            n = -n
        out.append((p + n * lift, n))
    return out


def edge_walk(corners, step):
    """Evenly spaced points round a polygon."""
    out = []
    c = [np.asarray(k, float) for k in corners]
    for a, b in zip(c, c[1:] + c[:1]):
        n = max(1, round(np.linalg.norm(b - a) / step))
        out += [lerp(a, b, k / n) for k in range(n)]
    return out


class Cabin:
    """Roof, pillars and glass between four corner points (right-hand side given)."""

    def __init__(self, a, b, c, d, bow=0.09, bow_top=0.05, crown=0.05, bulge=0.02, back_bow=0.05, arch=0.012):
        self.p = [np.asarray(k, float) for k in (a, b, c, d)]
        self.bow, self.bow_top, self.crown, self.bulge, self.back_bow, self.arch = bow, bow_top, crown, bulge, back_bow, arch
        self.base = None

    def side(self, t, h):
        a, b, c, d = self.p
        t, h = t[..., None], h[..., None]
        lo = lerp(a, d, t)
        if self.base is not None:
            lo = self.base(lo)
        hi = lerp(b, c, t) + vec(0, self.arch, 0) * np.sin(np.pi * t)
        return lerp(lo, hi, h) + vec(self.bulge, 0, 0) * np.sin(np.pi * np.clip(h, 0, 1))

    def _line(self, u, k, crown, bow):
        q = 1 - np.abs(u) ** 2.2
        return np.stack([u * k[0], k[1] + crown * q, k[2] + bow * q], -1)

    def front(self, u, v):
        lo, hi = self._line(u, self.p[0], 0.035, -self.bow), self._line(u, self.p[1], self.crown, -self.bow_top)
        return lerp(lo, hi, v[..., None]) + vec(0, 0.35, -1) * (0.022 * np.sin(np.pi * v) * (1 - u * u))[..., None]

    def back(self, u, v):
        lo, hi = self._line(u, self.p[3], 0.03, self.back_bow), self._line(u, self.p[2], self.crown, self.bow_top * 0.6)
        return lerp(lo, hi, v[..., None]) + vec(0, 0.35, 1) * (0.018 * np.sin(np.pi * v) * (1 - u * u))[..., None]

    def roof(self, u, v):
        b, c = self.p[1], self.p[2]
        k = lerp(b, c, v[..., None]) + vec(0, self.arch, 0) * np.sin(np.pi * v)[..., None]
        q = 1 - np.abs(u) ** 2.2
        bow = lerp(-self.bow_top, self.bow_top * 0.6, v)
        return np.stack([u * k[..., 0], k[..., 1] + self.crown * q, k[..., 2] + bow * q], -1)

    def build(self, body, seats_z, pillars=(0.075, 0.58, 0.635, 0.80), marks=(0.06, 0.94), rear=True, cols=5):
        """Adds roof, pillars, glass and seals to body. rear=False leaves the back open;
        cols is how finely the panel behind the last window is cut."""
        out = vec(0, self.p[0][1] + 0.05, seats_z)
        lo, hi = marks
        body.add("paint", patch(self.roof, rect(-1, 1, 0, 1, 18, 10), out))
        for f, w in ((self.front, 0.93), (self.back, 0.90))[:2 if rear else 1]:
            for g in (rect(-1, -w, 0, 1, 1, 9), rect(w, 1, 0, 1, 1, 9), rect(-w, w, hi, 1, 16, 1), rect(-w, w, 0, lo, 16, 1)):
                body.add("paint", patch(f, g, out, e=0.3))
            body.add("glass", patch(f, rect(-w, w, lo, hi, 12, 7), out, lift=-0.006))
            rim = np.concatenate([rect(-w, w, lo, lo, 8, 1)[:, 0], rect(w, w, lo, hi, 1, 4)[0][1:],
                                  rect(w, -w, hi, hi, 8, 1)[1:, 0], rect(-w, -w, hi, lo, 1, 4)[0][1:-1]])
            body.add("black", tube(f(rim[:, 0], rim[:, 1]), 0.011, 5, closed=True))
        p1, p2, p3, p4 = pillars
        for g in (rect(0, p1, 0, 1, 1, 8), rect(p2, p3, 0, 1, 1, 8), rect(p4, 1, 0, 1, cols, 8),
                  rect(p1, p2, 0.94, 1, 9, 1), rect(p3, p4, 0.94, 1, 3, 1)):
            if g[-1, 0, 0] - g[0, 0, 0] > 0.004:
                body.add("paint", patch(self.side, g, out, e=0.25), both=True)
        for a, b, n in ((p1, p2, 9), (p3, p4, 3)):
            if b - a < 0.02:
                continue
            body.add("glass", patch(self.side, rect(a, b, 0, 0.94, n, 6), out, lift=-0.008), both=True)
            rim = np.array([(a, 0.0), (a, 0.5), (a, 0.94), (lerp(a, b, 0.5), 0.94), (b, 0.94), (b, 0.5), (b, 0.0), (lerp(a, b, 0.5), 0.0)])
            body.add("black", tube(self.side(rim[:, 0], rim[:, 1]), 0.009, 5, closed=True), both=True)
        t = np.linspace(0, 1, 12)
        rail = np.concatenate([self.side(np.zeros(4), np.linspace(0.02, 0.85, 4)), self.side(t, np.ones(12)),
                               self.side(np.ones(4), np.linspace(0.85, 0.02, 4))])
        body.add("paint", tube(rail, 0.013, 6, e=0.6), both=True)


# --- running gear -----------------------------------------------------------------------------


def wheel(r, w, rim_r, tread, style):
    """A right-hand wheel round the origin, outside face at +x."""
    p = Part()
    h = w / 2
    deep = 0.016 if tread == "road" else 0.03
    rr = r - deep
    side = [(rim_r - 0.008, -h * 0.72), (rim_r + 0.012, -h * 0.86), (lerp(rim_r, rr, 0.45), -h * 1.0), (rr - 0.035, -h * 0.97),
            (rr - 0.004, -h * 0.74), (rr + 0.003, 0)]
    prof = side + [(a, -x) for a, x in side[-2::-1]]
    p.add("rubber", lathe(prof, 24, 50, 0.0))
    for x in (1,):  # raised ring on the outer wall
        p.add("rubber", lathe([(lerp(rim_r, rr, 0.62) + 0.006 * k, x * (h + j * 0.004)) for k, j in ((-1, -1), (0, 1), (1, -1))][::x], 30, 80, 0.3))

    def block(a, x, sx, sa, tilt=0.0, up=deep, lean=0.0):
        m = _lug(sx, up + 0.008, sa)
        m.turn("y", tilt).turn("z", lean).move(x, r - (up + 0.008) / 2 - abs(lean) * 0.0006, 0).turn("x", np.degrees(a))
        return m

    if tread == "road":
        n = 20
        for i in range(n):
            a, g = TAU * i / n, TAU * r / n
            p.add("rubber", block(a, w * 0.17, w * 0.29, g * 0.74, 16), block(a + TAU / n / 2, -w * 0.17, w * 0.29, g * 0.74, 16))
            for sgn, off in ((1, 0.55), (-1, 0.05)):
                p.add("rubber", block(a + off * TAU / n, sgn * h * 0.80, w * 0.15, g * 0.66, 0))
    else:
        n = 20
        for i in range(n):
            a = TAU * i / n
            g = TAU * r / n
            p.add("rubber", block(a, w * 0.15, w * 0.24, g * 0.52, 24), block(a + TAU / n / 2, -w * 0.15, w * 0.24, g * 0.52, 24))
            for sgn, off in ((1, 0.5), (-1, 0.0)):
                p.add("rubber", block(a + off * TAU / n, sgn * h * 0.70, w * 0.23, g * 0.6, 0))
                lug = _lug(0.022, 0.07, g * 0.5).move(sgn * (h + 0.003), rr - 0.045, 0).turn("x", np.degrees(a + off * TAU / n))
                p.add("rubber", lug)
    # rim: barrel, outer lip, dish
    p.add("rim", lathe([(rim_r - 0.03, -h * 0.7), (rim_r + 0.004, -h * 0.74), (rim_r - 0.004, -h * 0.6)], 24, 40, 0.5))
    p.add("rim", lathe([(rim_r - 0.045, h * 0.1), (rim_r - 0.028, h * 0.58), (rim_r - 0.012, h * 0.8), (rim_r + 0.006, h * 0.86), (rim_r + 0.008, h * 0.7)][::-1], 24, 50, 0.4))
    p.add("black", lathe([(rim_r - 0.012, -h * 0.68), (rim_r - 0.045, h * 0.1)][::-1], 24, 50, 0))
    p.add("steel_dark", drum(rim_r * 0.80, 0.024, 16, 0).move(-h * 0.12, 0, 0), rbox((0.05, 0.10, 0.07), 0.01, (-h * 0.12, rim_r * 0.62, 0.02)))
    hub = h * 0.42
    if style == "spoke":
        for i in range(5):
            def bend(v):
                k = np.clip((v[:, 1] - 0.05) / (rim_r - 0.07), 0, 1)
                width = lerp(0.036, 0.024, k) / 0.03
                return np.stack([v[:, 0] * lerp(1.25, 0.8, k) + hub + np.sin(k * np.pi * 0.55) * h * 0.18, v[:, 1], v[:, 2] * width], 1)
            m = rbox((0.03, rim_r - 0.055, 0.06), 0.007, (0, (rim_r - 0.055) / 2 + 0.035, 0))
            m = m.warp(bend)
            p.add("rim", m.turn("x", 72 * i))
    else:  # pressed steel disc with round holes suggested by bosses
        p.add("rim", lathe([(0, hub + 0.012), (0.075, hub + 0.012), (0.10, hub - 0.012), (rim_r * 0.62, hub + 0.006), (rim_r * 0.82, hub - 0.004), (rim_r - 0.03, hub * 0.7)][::-1], 24, 50, 0.1))
        for i in range(8):
            a = TAU * i / 8
            p.add("black", drum(0.021, 0.008, 8, 0).move(hub - 0.001, np.cos(a) * rim_r * 0.70, np.sin(a) * rim_r * 0.70))
        p.add("rim", lathe([(rim_r + 0.002, h * 0.93), (rim_r - 0.022, h * 0.95), (rim_r - 0.026, h * 0.82)], 24, 60, 0.6))
        for i in range(12):
            a = TAU * i / 12
            p.add("rim", bolt((h * 0.945, np.cos(a) * (rim_r - 0.011), np.sin(a) * (rim_r - 0.011)), (1, 0, 0), 0.007))
    p.add("rim", lathe([(0.062, hub - 0.012), (0.056, hub + 0.020), (0.032, hub + 0.024), (0.028, hub + 0.052), (0, hub + 0.056)], 12, 40, 0.3))
    for i in range(5):
        a = TAU * (i + 0.5) / 5
        p.add("steel_dark", bolt((hub + 0.018, np.cos(a) * 0.046, np.sin(a) * 0.046), (1, 0, 0), 0.0075))
    return p


def _lug(sx, sy, sz):
    """A tread block: tapered, no underside."""
    x, z = np.array([-1, 1, 1, -1]) * sx / 2, np.array([1, 1, -1, -1]) * sz / 2
    hi, lo = np.stack([x * 0.86, 0 * x + sy / 2, z * 0.86], 1), np.stack([x, 0 * x - sy / 2, z], 1)
    v, n, uv, e, f = [hi], [np.tile([0, 1.0, 0], (4, 1))], [hi[:, [0, 2]]], [0.1] * 4, [[0, 1, 2], [0, 2, 3]]
    for i in range(4):
        j, k = (i + 1) % 4, 4 + 4 * i
        q = np.array([lo[i], lo[j], hi[j], hi[i]])
        v.append(q), n.append(np.tile(unit(np.cross(q[1] - q[0], q[2] - q[0])), (4, 1))), uv.append(q[:, [0, 1]])
        e += [0, 0, 0.8, 0.8]
        f += [[k, k + 1, k + 2], [k, k + 2, k + 3]]
    return Mesh(np.concatenate(v), np.concatenate(n), np.concatenate(uv), np.array(e), f)


def v8(part, at, scale=1.0, tall=0.0):
    """Block, heads, covers, intake, air cleaner, headers and belts, facing forward."""
    q = Part()
    q.add("engine_metal", rbox((0.30, 0.26, 0.56), 0.02, (0, 0, 0)), rbox((0.22, 0.12, 0.60), 0.03, (0, -0.17, 0)),
          rbox((0.24, 0.10, 0.44), 0.02, (0, 0.17, 0)))
    for s in (1, -1):
        q.add("engine_metal", rbox((0.17, 0.12, 0.54), 0.012).turn("z", -45 * s).move(0.17 * s, 0.13, 0))
        q.add("cover", rbox((0.125, 0.07, 0.52), 0.024).turn("z", -45 * s).move(0.232 * s, 0.195, 0))
        for k in range(6):
            q.add("chrome", bolt(vec(0.232 * s, 0.195, -0.22 + k * 0.088) + unit(vec(s, 1, 0)) * 0.034, (s, 1, 0), 0.007))
        for k in range(4):
            z = -0.2 + k * 0.133
            q.add("exhaust", tube(fillet([(0.24 * s, 0.09, z), (0.34 * s, 0.09, z), (0.36 * s, -0.06, z + 0.04), (0.33 * s, -0.24, 0.24)], 0.07, 2), 0.021, 7))
            q.add("rubber", tube(fillet([(0.27 * s, 0.16, z + 0.03), (0.30 * s, 0.27, z + 0.03), (0.10 * s, 0.31, 0.2), (0.02 * s, 0.27, 0.27)], 0.05, 1), 0.006, 4))
        q.add("exhaust", tube([(0.33 * s, -0.22, 0.18), (0.31 * s, -0.26, 0.55)], 0.034, 10))
    y = 0.27 + tall
    q.add("engine_metal", rbox((0.13, 0.09 + tall, 0.17), 0.012, (0, 0.24 + tall / 2, 0)))
    q.add("chrome", lathe([(0.0, 0.085), (0.02, 0.083), (0.022, 0.066), (0.15, 0.062), (0.168, 0.05), (0.168, 0.042)][::-1], 24, 40, 0.3).turn("z", 90).move(0, y + 0.03, 0))
    q.add("filter", lathe([(0.15, 0.0), (0.155, 0.042)], 28, 40).turn("z", 90).move(0, y + 0.03, 0))
    q.add("chrome", lathe([(0.0, 0.0), (0.168, -0.004), (0.168, 0.005)][::1], 24, 40).turn("z", 90).move(0, y + 0.03, 0))
    q.add("cover", drum(0.045, 0.10, 12).turn("z", 90).move(0.0, 0.27, 0.27))
    for x, yy, r in ((0, -0.10, 0.085), (0.14, 0.12, 0.055), (-0.15, 0.10, 0.06), (0, 0.12, 0.06)):
        q.add("steel_dark", drum(r, 0.03, 16).turn("y", 90).move(x, yy, -0.33))
    q.add("rubber", tube([(0.16, 0.165, -0.33), (0.20, 0.12, -0.33), (0.09, -0.12, -0.33), (0, -0.185, -0.33), (-0.09, -0.12, -0.33), (-0.205, 0.08, -0.33), (-0.16, 0.155, -0.33)], 0.009, 5, closed=True))
    q.add("engine_metal", drum(0.055, 0.13, 14).turn("y", 90).move(-0.15, 0.10, -0.25))
    for x in range(-3, 4):  # fan blades
        q.add("black", rbox((0.05, 0.16, 0.006), 0.002, (0, 0.11, 0)).turn("y", 24).turn("z", x * 51.4).move(0, 0.10, -0.37))
    for k, m in q.items:
        m.v = m.v * scale
        part.add(k, m.move(*at))


def inline_four(part, at, scale=1.0):
    """Four in a row across the car: cam cover, coil leads, runners, headers down the front, turbo."""
    q = Part()
    q.add("engine_metal", rbox((0.54, 0.30, 0.24), 0.02), rbox((0.50, 0.12, 0.30), 0.03, (0, -0.19, 0)), rbox((0.55, 0.10, 0.27), 0.015, (0, 0.19, 0)))
    q.add("red", rbox((0.52, 0.06, 0.20), 0.022, (0, 0.265, 0)))
    for k in range(4):
        x = -0.195 + k * 0.13
        q.add("engine_metal", tube(fillet([(x, 0.19, 0.12), (x, 0.24, 0.22), (x, 0.14, 0.31)], 0.06, 3), 0.026, 8))
        q.add("exhaust", tube(fillet([(x, 0.17, -0.12), (x, 0.15, -0.22), (0.10 + x * 0.35, -0.06, -0.24)], 0.06, 3), 0.021, 8))
        q.add("rubber", tube(fillet([(x, 0.295, 0), (x, 0.33, 0.03), (0.30, 0.32, 0.08)], 0.03, 2), 0.006, 4))
        q.add("chrome", bolt((x + 0.065, 0.294, 0.06), (0, 1, 0), 0.009), bolt((x + 0.065, 0.294, -0.06), (0, 1, 0), 0.009))
    q.add("engine_metal", drum(0.045, 0.52, 14).move(0, 0.12, 0.32), rbox((0.16, 0.16, 0.12), 0.02, (-0.33, 0.12, 0.28)))
    q.add("exhaust", drum(0.075, 0.07, 18, 0.02).move(0.12, -0.08, -0.26))
    q.add("engine_metal", drum(0.085, 0.05, 18, 0.018).move(0.19, -0.08, -0.26), lathe([(0.034, 0), (0.034, 0.10), (0.042, 0.105)], 12, 50).move(0.21, -0.08, -0.26))
    q.add("chrome", drum(0.03, 0.02, 10).turn("z", 90).move(-0.12, 0.305, 0.0))
    for y, z, r in ((-0.12, 0, 0.08), (0.18, 0.05, 0.06), (0.03, -0.16, 0.05)):
        q.add("steel_dark", drum(r, 0.03, 16).move(-0.30, y, z))
    q.add("rubber", tube([(-0.30, -0.20, 0.02), (-0.30, -0.15, -0.08), (-0.30, 0.03, -0.215), (-0.30, 0.10, -0.18), (-0.30, 0.235, 0.03), (-0.30, 0.19, 0.115), (-0.30, -0.10, 0.082)], 0.009, 5, closed=True))
    for k, m in q.items:
        m.v = m.v * scale
        part.add(k, m.move(*at))


def blower(part, at):
    """Belt-driven compressor in a finned case with a three-hole scoop on top. at is its foot."""
    q = Part()
    q.add("engine_metal", rbox((0.24, 0.17, 0.40), 0.03, (0, 0.085, 0)), rbox((0.28, 0.02, 0.44), 0.006, (0, 0.01, 0)))
    for k in range(9):
        q.add("engine_metal", rbox((0.262, 0.13, 0.012), 0.004, (0, 0.09, -0.16 + k * 0.04)))
    q.add("steel_raw", rbox((0.22, 0.016, 0.34), 0.005, (0, 0.18, 0)))
    side = plate([(-0.17, 0.0), (0.17, 0.0), (0.19, 0.03), (0.12, 0.13), (-0.13, 0.15), (-0.18, 0.13)], 0.24, 0.02)
    q.add("chrome", side.turn("y", 90).move(0, 0.19, 0))
    q.add("black", rbox((0.205, 0.095, 0.02), 0.02, (0, 0.262, -0.177)))
    for x in (-0.066, 0, 0.066):
        q.add("steel_raw", drum(0.030, 0.012, 12).turn("y", 90).move(x, 0.262, -0.186))
        q.add("red", rbox((0.05, 0.008, 0.006), 0.002, (x, 0.262, -0.194)))
    q.add("steel_dark", drum(0.065, 0.07, 16).turn("y", 90).move(0, 0.09, -0.26), drum(0.045, 0.07, 14).turn("y", 90).move(0.09, -0.08, -0.26))
    q.add("rubber", *[tube([(-0.068, 0.10, z), (0, 0.158, z), (0.066, 0.10, z), (0.136, -0.08, z), (0.085, -0.34, z), (0, -0.40, z), (-0.085, -0.34, z)], 0.012, 5, closed=True, flat=1.0) for z in (-0.275, -0.253, -0.231)])
    for sg in (1, -1):
        q.add("chrome", *[bolt((0.13 * sg, 0.022, z), (0, 1, 0), 0.009) for z in (-0.18, -0.06, 0.06, 0.18)])
    for k, m in q.items:
        part.add(k, m.move(*at))


def flat_four(part, at):
    """Air-cooled engine for the buggy: fan housing, finned barrels, stacks, megaphones."""
    q = Part()
    q.add("engine_metal", rbox((0.26, 0.28, 0.46), 0.03), rbox((0.34, 0.07, 0.34), 0.02, (0, -0.16, 0)))
    for s in (1, -1):
        for z in (-0.12, 0.12):
            for k in range(6):
                q.add("engine_metal", drum(0.085, 0.009, 12, 0.003).move(s * (0.15 + k * 0.022), -0.02, z))
            q.add("steel_dark", drum(0.065, 0.16, 10).move(s * 0.2, -0.02, z))
            q.add("exhaust", tube(fillet([(0.25 * s, -0.09, z), (0.25 * s, -0.22, z + 0.04), (0.16 * s, -0.24, 0.32), (0.13 * s, -0.10, 0.42)], 0.06, 3), 0.022, 8))
            q.add("chrome", lathe([(0.028, 0), (0.024, 0.09), (0.04, 0.15), (0.043, 0.152), (0.036, 0.145), (0.02, 0.08), (0, 0.08)][:5], 12, 60, 0.5).turn("z", 90).move(s * 0.17, 0.19, z))
        q.add("cover", rbox((0.05, 0.13, 0.36), 0.02, (0.295 * s, -0.02, 0)))
        q.add("engine_metal", rbox((0.09, 0.10, 0.30), 0.015, (0.17 * s, 0.13, 0)))
        q.add("exhaust", lathe([(0.030, 0), (0.030, 0.12), (0.055, 0.42), (0.058, 0.425), (0.050, 0.41), (0.028, 0.15), (0, 0.15)], 14, 50, 0.4)
              .turn("z", 90).turn("x", 50).move(0.13 * s, -0.11, 0.41))
    q.add("black", drum(0.15, 0.12, 20, 0.02).turn("y", 90).move(0, 0.20, -0.14))
    q.add("engine_metal", lathe([(0.15, 0), (0.156, 0.012), (0.14, 0.016), (0.135, 0.0)], 20, 40).turn("y", -90).move(0, 0.20, -0.08))
    q.add("engine_metal", drum(0.035, 0.05, 12).turn("y", 90).move(0, 0.20, -0.065))
    for k in range(9):
        q.add("engine_metal", rbox((0.022, 0.10, 0.004), 0.0015, (0, 0.085, 0)).turn("y", 30).turn("z", 40 * k).move(0, 0.20, -0.072))
    q.add("steel_dark", drum(0.07, 0.025, 16).turn("y", 90).move(0, 0.02, 0.25), drum(0.05, 0.025, 14).turn("y", 90).move(0.11, 0.17, 0.25))
    q.add("rubber", tube([(0.0, -0.055, 0.25), (-0.075, 0.03, 0.25), (0.08, 0.215, 0.25), (0.15, 0.20, 0.25), (0.16, 0.15, 0.25)], 0.009, 5, closed=True))
    q.add("red", drum(0.05, 0.12, 12).turn("z", 90).move(-0.05, 0.30, 0.06))
    for k, m in q.items:
        part.add(k, m.move(*at))


def driver(part, at, wheel_at, helmet="white"):
    """Sitting, strapped in, hands on the wheel. at is the hip."""
    x, y, z = at
    p = lambda a, b, c: (x + a, y + b, z + c)  # noqa: E731
    spine = np.array([p(0, 0.0, 0), p(0, 0.15, 0.015), p(0, 0.32, 0.03), p(0, 0.45, 0.04), p(0, 0.51, 0.04), p(0, 0.57, 0.035)])
    part.add("cloth", tube(spine, [0.15, 0.155, 0.175, 0.15, 0.07, 0.06], 12, flat=1.0).warp(lambda v: np.stack([v[:, 0], v[:, 1], (v[:, 2] - z) * 0.72 + z], 1)))
    hx = vec(*wheel_at)
    for s in (1, -1):
        hand = hx + vec(0.15 * s, 0.05, 0.02)
        elbow = lerp(vec(*p(0.2 * s, 0.4, 0.03)), hand, 0.5) + vec(0.07 * s, -0.09, 0)
        part.add("cloth", tube(fillet([p(0.10 * s, 0.43, 0.04), p(0.2 * s, 0.41, 0.03), elbow, hand], 0.09, 3), [0.07] * 5 + [0.055] * 3 + [0.04] * 2, 8))
        part.add("black", rbox((0.06, 0.08, 0.09), 0.02, tuple(hand)))
        part.add("cloth", tube(fillet([p(0.09 * s, 0.0, 0), p(0.12 * s, 0.10, -0.36), p(0.12 * s, -0.12, -0.66)], 0.1, 3), 0.075, 8))
        part.add("red", tube(spine[1:4] + vec(0.075 * s, 0, -0.125), 0.017, 4))
    part.add("red", tube([p(-0.13, 0.13, -0.10), p(0, 0.13, -0.125), p(0.13, 0.13, -0.10)], 0.017, 4))
    a = np.linspace(0, np.pi, 11)
    head = lathe(np.stack([np.sin(a) * 0.135, -np.cos(a) * 0.145], 1), 16, 80, 0.0).turn("z", 90)
    head.v[:, 2] *= 1.12
    part.add(helmet, head.move(*p(0, 0.69, 0.02)))
    v = lambda u, w: np.stack([np.sin(u) * 0.142 * np.cos(w * 0.42), 0.145 * np.sin(w * 0.42), -np.cos(u) * 0.157 * np.cos(w * 0.42)], -1) + vec(*p(0, 0.70, 0.02))  # noqa: E731
    part.add("glass", patch(v, rect(-1.25, 1.25, -0.75, 0.75, 9, 3), vec(*p(0, 0.69, 0.02)), e=0.0))
    part.add("black", tube(v(np.array([-1.25, -0.6, 0, 0.6, 1.25, 1.25, 0.6, 0, -0.6, -1.25]), np.array([-0.8] * 5 + [0.8] * 5)), 0.007, 5, closed=True))


def seat(part, at, w=0.46):
    x, y, z = at
    part.add("cloth", rbox((w, 0.12, 0.5), 0.045, (x, y - 0.09, z - 0.18)))
    part.add("cloth", rbox((w, 0.62, 0.11), 0.045).turn("x", 12).move(x, y + 0.22, z + 0.17))
    part.add("black", rbox((w * 0.55, 0.16, 0.08), 0.035).turn("x", 12).move(x, y + 0.60, z + 0.25))


def steering(part, at, tilt=25):
    a = np.linspace(0, TAU, 17)[:-1]
    ring = tube(np.stack([np.cos(a) * 0.17, np.sin(a) * 0.17, 0 * a], 1), 0.013, 6, closed=True)
    bits = [("black", ring), ("steel_dark", rbox((0.32, 0.025, 0.008), 0.003)), ("steel_dark", rbox((0.025, 0.16, 0.008), 0.003, (0, -0.08, 0))),
            ("black", drum(0.035, 0.03, 10).turn("y", 90)), ("steel_dark", tube([(0, 0, 0), (0, 0, -0.35)], 0.014, 6))]
    for k, m in bits:
        part.add(k, m.turn("x", -tilt).move(*at))


def round_lamp(part, at, r=0.075, facing=1, guard=True, body="black"):
    """A deep round lamp looking forwards (facing=1) with a wire guard."""
    turn = 90 if facing > 0 else -90
    part.add(body, lathe([(0, -0.09), (r * 0.5, -0.085), (r * 0.92, -0.04), (r * 1.05, 0.0), (r * 1.05, 0.02), (r * 0.95, 0.024), (r * 0.93, 0.006)], 14, 45, 0.3).turn("y", turn).move(*at))
    part.add("lamp_white", lathe([(r * 0.94, 0.006), (r * 0.6, 0.016), (0, 0.022)], 14, 60, 0).turn("y", turn).move(*at))
    if guard:
        for k in (-0.4, 0.4):
            h = r * np.sqrt(1 - k * k)
            part.add("steel_dark", tube([(k * r, -h, 0.02), (k * r, 0, 0.045), (k * r, h, 0.02)], 0.004, 5).turn("y", 0 if facing < 0 else 180).move(*at))


def crate(part, at, size, turn=0.0, mat="olive"):
    """Ammunition-style box: ribs, lid, latches."""
    sx, sy, sz = size
    q = [(mat, rbox((sx, sy * 0.76, sz), 0.012, (0, sy * 0.38, 0))), (mat, rbox((sx + 0.015, sy * 0.22, sz + 0.015), 0.012, (0, sy * 0.88, 0)))]
    for k in (-0.3, 0.3):
        q.append((mat, rbox((0.035, sy * 0.74, sz + 0.018), 0.005, (k * sx, sy * 0.38, 0))))
        q.append(("steel_dark", rbox((0.03, 0.06, sz + 0.03), 0.004, (k * sx, sy * 0.76, 0))))
    for s in (1, -1):
        q.append(("steel_dark", tube(fillet([(s * sx / 2, sy * 0.5, -0.06), (s * (sx / 2 + 0.03), sy * 0.5, -0.06), (s * (sx / 2 + 0.03), sy * 0.5, 0.06), (s * sx / 2, sy * 0.5, 0.06)], 0.015, 2), 0.006, 5)))
    for k, m in q:
        part.add(k, m.turn("y", turn).move(*at))


def spare(part, at, r, w):
    q = wheel(r, w, r * 0.56, "road", "spoke")
    for k, m in q.items:
        if m.v[:, 0].max() < 0.0:
            continue  # underneath, never seen
        part.add(k, m.turn("z", 90).move(*at))


__all__ = [n for n in dir() if not n.startswith("_")]
