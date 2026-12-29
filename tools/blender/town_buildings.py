"""Old Town's condemned shops. Front faces +Z, origin on the ground at the centre."""
import numpy as np
from geo import Geo, UP, WHITE, lin, rot, unit, v3

GLASS = "glass_dark"
PAINT = "painted_metal"
STONE = "stone_trim"
WOOD = "wood_boards"
CLOTH = "cloth"
IRON = lin(52, 50, 50)
FRAME = lin(74, 68, 62)
COLOURS = {
    "red": lin(196, 48, 38), "blue": lin(56, 92, 158), "green": lin(44, 124, 88), "yellow": lin(226, 164, 40),
}
SHOP_PAINT = {
    "red": lin(150, 44, 36), "blue": lin(50, 78, 130), "green": lin(38, 92, 70), "yellow": lin(196, 142, 44),
}


class Side:
    """One elevation, drawn in its own frame: x to the right seen from outside, y up, d out."""

    def __init__(self, geo, origin, right, width):
        self.g, self.o, self.x, self.w = geo, np.asarray(origin, float), unit(right), width
        self.n = np.cross(self.x, UP)
        self.turn = np.stack([self.x, UP, self.n], -1)

    def at(self, x, y, d=0.0):
        return self.o + self.x * x + UP * y + self.n * d

    def box(self, mat, x0, x1, y0, y1, d0, d1, col=WHITE, skip="k", tilt=0.0):
        t = self.turn if tilt == 0 else self.turn @ rot((0, 0, 1), tilt)
        self.g.box(mat, self.at((x0 + x1) / 2, (y0 + y1) / 2, (d0 + d1) / 2), (x1 - x0, y1 - y0, d1 - d0), t, col, skip)

    def rect(self, mat, x0, x1, y0, y1, d, col=WHITE, metric=True):
        uv = [(x0, -y0), (x1, -y0), (x1, -y1), (x0, -y1)] if metric else None
        self.g.quad(mat, self.at(x0, y0, d), self.at(x1, y0, d), self.at(x1, y1, d), self.at(x0, y1, d), uv, col)


def dirty(a):
    return (1.0, 1.0, 1.0, 1.0 - a)


def wall(s, mat, height, holes, ledges=()):
    """Brick wall with real openings. Dirt is baked under sills and ledges."""
    drop = 1.25
    xs = {0.0, s.w}
    ys = {0.0, height}
    for h in holes:
        xs |= {h[0], h[1]}
        ys |= {h[2], h[3], max(h[2] - drop, 0.0)}
    for y in ledges:
        ys |= {y, max(y - 0.8, 0.0)}
    xs, ys = sorted(xs), sorted(ys)

    def soil(x0, x1, y, cell_top):
        a = 0.0
        for h in holes:
            if h[0] <= x0 + 1e-6 and x1 <= h[1] + 1e-6 and cell_top <= h[2] + 1e-6:
                a = max(a, 0.62 * np.clip(1 - (h[2] - y) / drop, 0, 1) ** 1.3)
        for led in ledges:
            if cell_top <= led + 1e-6:
                a = max(a, 0.5 * np.clip(1 - (led - y) / 0.8, 0, 1))
        return a

    for x0, x1 in zip(xs, xs[1:]):
        for y0, y1 in zip(ys, ys[1:]):
            if x1 - x0 < 1e-5 or y1 - y0 < 1e-5:
                continue
            cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
            if any(h[0] < cx < h[1] and h[2] < cy < h[3] for h in holes):
                continue
            lo, hi = dirty(soil(x0, x1, y0, y1)), dirty(soil(x0, x1, y1, y1))
            s.rect(mat, x0, x1, y0, y1, 0.0, [lo, lo, hi, hi])


def reveal(s, mat, h, depth):
    x0, x1, y0, y1 = h
    g, a, sh = s.g, s.at, dirty(0.25)
    g.quad(mat, a(x0, y0, 0), a(x0, y0, -depth), a(x0, y1, -depth), a(x0, y1, 0), None, sh)
    g.quad(mat, a(x1, y0, -depth), a(x1, y0, 0), a(x1, y1, 0), a(x1, y1, -depth), None, sh)
    g.quad(mat, a(x0, y1, -depth), a(x1, y1, -depth), a(x1, y1, 0), a(x0, y1, 0), None, dirty(0.4))
    g.quad(mat, a(x0, y0, 0), a(x1, y0, 0), a(x1, y0, -depth), a(x0, y0, -depth), None, sh)


def trim_opening(s, h, style):
    x0, x1, y0, y1 = h
    if s.g.far:
        s.box(STONE, x0 - 0.13, x1 + 0.13, y0 - 0.15, y0, -0.05, 0.13, WHITE, "klr")
        s.rect(STONE, x0 - 0.16, x1 + 0.16, y1, y1 + 0.26, 0.03)
        return
    s.box(STONE, x0 - 0.13, x1 + 0.13, y0 - 0.15, y0, -0.05, 0.13)
    if style == "hood":
        s.box(STONE, x0 - 0.16, x1 + 0.16, y1, y1 + 0.24, -0.05, 0.05)
        s.box(STONE, x0 - 0.22, x1 + 0.22, y1 + 0.24, y1 + 0.34, -0.05, 0.16)
    elif style == "key":
        s.box(STONE, x0 - 0.16, x1 + 0.16, y1, y1 + 0.27, -0.05, 0.035)
        m = (x0 + x1) / 2
        s.box(STONE, m - 0.11, m + 0.11, y1 - 0.03, y1 + 0.34, -0.05, 0.09)
    else:
        s.box(STONE, x0 - 0.16, x1 + 0.16, y1, y1 + 0.26, -0.05, 0.04)


def sash(s, h, frame, r):
    """Two sliding sashes, some left open, some with a blind or a smashed pane."""
    x0, x1, y0, y1 = h
    if s.g.far:
        mid = (y0 + y1) / 2
        s.rect(GLASS, x0, x1, y0, y1, -0.16, (0.75 + r.random() * 0.5,) * 3 + (1.0,))
        s.rect(PAINT, x0, x1, mid - 0.04, mid + 0.04, -0.14, frame)
        if r.random() < 0.4:
            s.rect(PAINT, x0, x1, y1 - r.uniform(0.2, 0.8), y1, -0.13, lin(180, 170, 148))
        return
    d, t = -0.17, 0.065
    s.box(PAINT, x0, x0 + t, y0, y1, d - 0.06, d + 0.04, frame, "kb")
    s.box(PAINT, x1 - t, x1, y0, y1, d - 0.06, d + 0.04, frame, "kb")
    s.box(PAINT, x0, x1, y1 - t, y1, d - 0.06, d + 0.04, frame, "k")
    s.box(PAINT, x0, x1, y0, y0 + t, d - 0.06, d + 0.05, frame, "k")
    mid = (y0 + y1) / 2 + 0.03
    up = r.choice([0.0, 0.0, 0.0, 0.35, 0.6]) * (y1 - mid)
    m = (x0 + x1) / 2
    glass = (0.75 + r.random() * 0.5,) * 3 + (1.0,)
    s.rect(GLASS, x0 + t, x1 - t, mid, y1 - t, d - 0.02, glass)
    s.box(PAINT, x0 + t, x1 - t, mid - 0.03, mid + 0.03, d - 0.03, d + 0.015, frame, "klr")
    s.box(PAINT, m - 0.018, m + 0.018, mid, y1 - t, d - 0.03, d + 0.005, frame, "ktb")
    lo = y0 + t + up
    s.rect(GLASS, x0 + t, x1 - t, lo, mid + up, d - 0.05, glass)
    s.box(PAINT, x0 + t, x1 - t, lo, lo + 0.06, d - 0.06, d - 0.02, frame, "klr")
    s.box(PAINT, m - 0.018, m + 0.018, lo, mid + up, d - 0.06, d - 0.03, frame, "ktb")
    if up > 0:
        s.rect(GLASS, x0 + t, x1 - t, y0 + t, lo, d - 0.09, (0.06, 0.06, 0.06, 1))
    roll = r.random()
    if roll < 0.36:
        cloth = [lin(196, 186, 164), lin(170, 160, 142), lin(150, 158, 156), lin(182, 150, 118)][r.integers(4)]
        drop = r.uniform(0.25, 0.9) * (y1 - mid)
        slant = r.normal(0, 0.05) if r.random() < 0.3 else 0
        a = s.at
        s.g.quad(CLOTH, a(x0 + t, y1 - t - drop + slant, d - 0.015), a(x1 - t, y1 - t - drop - slant, d - 0.015),
                 a(x1 - t, y1 - t, d - 0.015), a(x0 + t, y1 - t, d - 0.015), None, cloth)
    elif roll < 0.56:
        # A star-shaped hole.
        cx, cy = r.uniform(x0 + 0.35, x1 - 0.35), r.uniform(y0 + 0.35, mid)
        ang = np.sort(r.random(9)) * 2 * np.pi
        rad = r.uniform(0.08, 0.34, 9)
        pts = [s.at(np.clip(cx + np.cos(q) * w, x0 + t, x1 - t), np.clip(cy + np.sin(q) * w * 1.2, y0 + t, y1 - t), d + 0.0)
               for q, w in zip(ang, rad)]
        c = s.at(cx, cy, d)
        for k in range(9):
            s.g.tri(GLASS, [c, pts[k], pts[(k + 1) % 9]], [(0.5, 0.5)] * 3, (0.03, 0.03, 0.035, 1))


def boarded(s, h, r):
    x0, x1, y0, y1 = h
    if s.g.far:
        s.rect(WOOD, x0 - 0.05, x1 + 0.05, y0 + 0.05, y1 - 0.05, 0.02, lin(196, 172, 142))
        return
    s.rect(GLASS, x0, x1, y0, y1, -0.19, (0.25, 0.25, 0.26, 1))
    if r.random() < 0.3:  # one sheet of ply
        c = lin(*(np.array([206, 176, 142]) * r.uniform(0.8, 1.1)))
        s.box(WOOD, x0 - 0.06, x1 + 0.06, y0 + 0.05, y1 - r.uniform(0, 0.3), 0.0, 0.035, c, "k", r.normal(0, 0.015))
        return
    y = y0 + r.uniform(0.06, 0.2)
    while y < y1 - 0.12:
        hgt = r.uniform(0.17, 0.25)
        c = lin(*(np.array([204, 180, 150]) * r.uniform(0.75, 1.15)))
        over = r.uniform(0.02, 0.16)
        s.box(WOOD, x0 - over, x1 + r.uniform(0.02, 0.16), y, y + hgt, 0.0, 0.03 + r.random() * 0.03, c, "k", r.normal(0, 0.05))
        y += hgt + r.uniform(0.02, 0.24)
    if r.random() < 0.45:
        c = lin(196, 172, 144)
        s.box(WOOD, (x0 + x1) / 2 - 0.1, (x0 + x1) / 2 + 0.1, y0 - 0.1, y1 + 0.1, 0.05, 0.085, c, "k", r.choice([-1, 1]) * 0.5)


def bricked_up(s, h, mat):
    x0, x1, y0, y1 = h
    s.rect(mat, x0, x1, y0, y1, -0.09, (0.82, 0.8, 0.8, 0.75))


def window_unit(s, x, y, r):
    """An air unit wedged in a sash."""
    c = lin(*(np.array([206, 200, 188]) * r.uniform(0.8, 1.0)))
    s.box(PAINT, x - 0.36, x + 0.36, y + 0.02, y + 0.48, -0.15, 0.42, c, "k")
    s.box(PAINT, x - 0.29, x + 0.29, y + 0.08, y + 0.42, 0.42, 0.425, lin(70, 68, 66), "k")
    for k in range(4):
        s.box(PAINT, x - 0.29, x + 0.29, y + 0.11 + k * 0.08, y + 0.135 + k * 0.08, 0.42, 0.44, c, "klr")
    s.box(PAINT, x - 0.3, x - 0.26, y - 0.3, y + 0.02, 0.0, 0.05, IRON)
    s.box(PAINT, x + 0.26, x + 0.3, y - 0.3, y + 0.02, 0.0, 0.05, IRON)


def door(s, x0, x1, y1, colour, r):
    s.box(STONE, x0 - 0.2, x1 + 0.2, y1, y1 + 0.25, -0.05, 0.05)
    s.box(STONE, x0 - 0.15, x1 + 0.15, -0.1, 0.14, -0.2, 0.42)
    s.box(PAINT, x0, x1, 0.14, y1, -0.2, -0.14, colour)
    for a, b in ((0.35, 1.05), (1.25, y1 - 0.2)):
        s.box(PAINT, x0 + 0.13, x1 - 0.13, a, b, -0.14, -0.12, colour, "k")
    s.box(PAINT, x1 - 0.17, x1 - 0.1, 1.08, 1.2, -0.14, -0.07, lin(150, 140, 120), "k")


def shutter(s, x0, x1, y0, y1, d, colour):
    n = max(int((y1 - y0) / 0.11), 2)
    a = s.at
    for k in range(n):
        b0, b1 = y0 + (y1 - y0) * k / n, y0 + (y1 - y0) * (k + 1) / n
        m = b0 + (b1 - b0) * 0.6
        for p, q, dp, dq, sh in ((b0, m, d, d + 0.03, 0.0), (m, b1, d + 0.03, d, 0.25)):
            uv = [(x0, -p), (x1, -p), (x1, -q), (x0, -q)]
            s.g.quad(PAINT, a(x0, p, dp), a(x1, p, dp), a(x1, q, dq), a(x0, q, dq), uv, colour[:3] + (1 - sh,))


def shop_front(s, x0, x1, top, name, r, awning=True, closed=0.25):
    """Painted timber shop front in the wall opening x0..x1, 0..top."""
    paint = SHOP_PAINT[name]
    if s.g.far:
        s.box(PAINT, x0 - 0.12, x1 + 0.12, top - 0.62, top + 0.1, -0.1, 0.16, paint, "k")
        s.rect(GLASS, x0, x1, 0.6, top - 0.6, -0.08)
        s.rect(PAINT, x0, x1, 0, 0.62, -0.02, paint)
        for x in np.linspace(x0, x1, 5):
            s.rect(PAINT, x - 0.12, x + 0.12, 0, top - 0.6, 0.02, paint)
        if awning:
            draw_awning(s, x0, x1, top - 0.55, 1.55, 0.72, COLOURS[name], r)
        return
    trim = tuple(np.array(paint[:3]) * 0.62) + (1.0,)
    w = x1 - x0
    s.box(PAINT, x0 - 0.12, x1 + 0.12, top - 0.62, top + 0.02, -0.1, 0.14, paint, "k")
    s.box(PAINT, x0 - 0.2, x1 + 0.2, top + 0.02, top + 0.14, -0.1, 0.27, trim, "k")
    s.box(PAINT, x0 + 0.25, x1 - 0.25, top - 0.52, top - 0.1, 0.14, 0.165, tuple(np.array(paint[:3]) * 0.8 + 0.03) + (1.0,), "k")
    s.box(PAINT, x0 - 0.12, x1 + 0.12, 0.0, 0.1, -0.1, 0.12, trim, "k")
    bays = max(int(round(w / 2.6)), 2)
    door_bay = r.integers(0, bays)
    edges = np.linspace(x0, x1, bays + 1)
    for e in edges:
        s.box(PAINT, e - 0.13, e + 0.13, 0.0, top - 0.6, -0.12, 0.1, paint, "ktb")
        s.box(PAINT, e - 0.17, e + 0.17, 0.0, 0.32, -0.12, 0.14, trim, "kb")
        s.box(PAINT, e - 0.17, e + 0.17, top - 0.76, top - 0.62, -0.12, 0.16, trim, "k")
    for k in range(bays):
        a, b = edges[k] + 0.13, edges[k + 1] - 0.13
        if k == door_bay:
            q = 0.85
            s.g.quad(PAINT, s.at(a, 0, 0), s.at(a + 0.25, 0, -q), s.at(a + 0.25, top - 0.6, -q), s.at(a, top - 0.6, 0), None, paint)
            s.g.quad(PAINT, s.at(b - 0.25, 0, -q), s.at(b, 0, 0), s.at(b, top - 0.6, 0), s.at(b - 0.25, top - 0.6, -q), None, paint)
            s.g.quad(STONE, s.at(a, 0.02, 0.1), s.at(b, 0.02, 0.1), s.at(b, 0.02, -q), s.at(a, 0.02, -q), None, dirty(0.3))
            s.rect(GLASS, a, b, 2.2, top - 0.6, -q + 0.02, (0.6, 0.6, 0.6, 1))
            m0, m1 = (a + b) / 2 - 0.5, (a + b) / 2 + 0.5
            s.box(PAINT, a + 0.2, b - 0.2, 0.02, 2.2, -q - 0.04, -q, trim)
            s.box(PAINT, m0, m1, 0.04, 2.1, -q, -q + 0.05, paint)
            s.rect(GLASS, m0 + 0.14, m1 - 0.14, 0.95, 1.95, -q + 0.06, (0.7, 0.7, 0.7, 1))
            continue
        if r.random() < closed:
            shutter(s, a, b, 0.1, top - 0.62, -0.02, lin(150, 146, 138))
            continue
        s.box(PAINT, a, b, 0.1, 0.62, -0.1, 0.02, paint, "k")
        s.box(PAINT, a + 0.15, b - 0.15, 0.2, 0.52, 0.02, 0.035, trim, "k")
        s.box(PAINT, a, b, 0.62, 0.70, -0.1, 0.07, trim, "k")
        s.rect(GLASS, a, b, 0.7, top - 0.6, -0.08, (0.9, 0.9, 0.95, 1))
        s.box(PAINT, a, b, top - 1.12, top - 1.06, -0.09, -0.03, paint, "k")
        m = (a + b) / 2
        s.box(PAINT, m - 0.025, m + 0.025, top - 1.1, top - 0.6, -0.09, -0.04, paint, "ktb")
        for _ in range(r.integers(0, 3)):  # old notices
            px, py = r.uniform(a + 0.2, b - 0.5), r.uniform(0.9, 1.7)
            s.rect(CLOTH, px, px + r.uniform(0.25, 0.45), py, py + r.uniform(0.3, 0.5), -0.07, lin(188, 180, 160), False)
    if awning:
        draw_awning(s, x0 + 0.05, x1 - 0.05, top - 0.55, 1.55, 0.72, COLOURS[name], r)


def draw_awning(s, x0, x1, y, out, drop, colour, r):
    if s.g.far:
        a = [s.at(x0, y - drop, out), s.at(x1, y - drop, out), s.at(x1, y, 0.14), s.at(x0, y, 0.14)]
        s.g.quad(CLOTH, *a, None, colour)
        s.g.quad(CLOTH, a[0] - UP * 0.25, a[1] - UP * 0.25, a[1], a[0], None, colour)
        return
    n = max(int((x1 - x0) / 0.55), 3)
    rows = 4
    xs = np.linspace(x0, x1, n + 1)
    sag = r.uniform(0.03, 0.09, n + 1)
    sag[::2] *= 0.2
    grid = []
    for j in range(rows + 1):
        t = j / rows
        row = [s.at(x, y - drop * t - sag[i] * np.sin(np.pi * t), 0.14 + (out - 0.14) * t) for i, x in enumerate(xs)]
        grid.append(row)
    under = tuple(np.array(colour[:3]) * 0.55) + (0.75,)
    for j in range(rows):
        for i in range(n):
            a, b, c, d = grid[j + 1][i], grid[j + 1][i + 1], grid[j][i + 1], grid[j][i]
            ln = (out ** 2 + drop ** 2) ** 0.5 / rows
            uv = [(xs[i], (j + 1) * ln), (xs[i + 1], (j + 1) * ln), (xs[i + 1], j * ln), (xs[i], j * ln)]
            s.g.quad(CLOTH, a, b, c, d, uv, colour)
            low = -0.012 * UP
            s.g.quad(CLOTH, d + low, c + low, b + low, a + low, uv, under)
    for i in range(n):  # scalloped valance
        for h in range(4):
            a, b = xs[i] + (xs[i + 1] - xs[i]) * h / 4, xs[i] + (xs[i + 1] - xs[i]) * (h + 1) / 4
            f0, f1 = 0.17 + 0.11 * np.sin(np.pi * h / 4), 0.17 + 0.11 * np.sin(np.pi * (h + 1) / 4)
            y1 = y - drop
            for d, sg in ((out, 1), (out - 0.012, -1)):
                p = [s.at(a, y1 - f0, d), s.at(b, y1 - f1, d), s.at(b, y1, d), s.at(a, y1, d)]
                s.g.quad(CLOTH, *(p if sg > 0 else [p[1], p[0], p[3], p[2]]), None, colour if sg > 0 else under)
    for x, sg in ((x0, -1), (x1, 1)):  # cheeks and arms
        tri = [s.at(x, y, 0.14), s.at(x, y - drop, 0.14), s.at(x, y - drop, out)]
        uv = [(0, 0), (0, 1), (1.2, 1)]
        s.g.tri(CLOTH, tri if sg < 0 else [tri[0], tri[2], tri[1]], uv if sg < 0 else [uv[0], uv[2], uv[1]], colour)
        s.g.tri(CLOTH, tri if sg > 0 else [tri[0], tri[2], tri[1]], uv, under)
        s.g.tube(PAINT, [s.at(x - sg * 0.05, y - drop, 0.1), s.at(x - sg * 0.05, y - drop - 0.01, out - 0.03)], 0.02, 5, IRON, False)
        s.g.tube(PAINT, [s.at(x - sg * 0.05, y - drop - 0.75, 0.05), s.at(x - sg * 0.05, y - drop - 0.02, out - 0.1)], 0.018, 5, IRON, False)


def fire_escape(s, x, floors, r):
    """floors: heights of the platforms, lowest first."""
    if s.g.far:
        for y in floors:
            s.box(PAINT, x - 1.95, x + 1.95, y - 0.07, y, 0.0, 1.05, IRON)
            s.box(PAINT, x - 1.95, x + 1.95, y + 0.9, y + 0.95, 1.0, 1.05, IRON)
        return
    w, out = 3.9, 1.05
    x0, x1 = x - w / 2, x + w / 2

    def bar(p, q, t=0.035, col=IRON):
        d = q - p
        ln = np.linalg.norm(d)
        z = unit(d)
        side = unit(np.cross(z, UP if abs(z[1]) < 0.9 else s.n))
        s.g.box(PAINT, (p + q) / 2, (t, t, ln), np.stack([side, np.cross(z, side), z], -1), col, "fk")

    for k, y in enumerate(floors):
        for d in np.linspace(0.08, out, 9):
            bar(s.at(x0, y, d), s.at(x1, y, d), 0.045)
        for a in (x0, x0 + w / 3, x1 - w / 3, x1):
            s.box(PAINT, a - 0.03, a + 0.03, y - 0.09, y - 0.02, 0.0, out, IRON)
            bar(s.at(a, y - 0.75, 0.02), s.at(a, y - 0.08, out * 0.8), 0.04)
        for h in (0.5, 0.95):
            bar(s.at(x0, y + h, out), s.at(x1, y + h, out), 0.04)
            bar(s.at(x0, y + h, 0.03), s.at(x0, y + h, out), 0.04)
            bar(s.at(x1, y + h, 0.03), s.at(x1, y + h, out), 0.04)
        for a in np.linspace(x0, x1, 12):
            bar(s.at(a, y, out), s.at(a, y + 0.95, out), 0.022)
        if k + 1 < len(floors):
            y2 = floors[k + 1]
            flip = k % 2 == 0
            a0, a1 = (x0 + 0.7, x1 - 0.9) if flip else (x1 - 0.7, x0 + 0.9)
            for d in (0.35, 0.8):
                bar(s.at(a0, y, d), s.at(a1, y2, d), 0.05)
                bar(s.at(a0, y + 0.85, d), s.at(a1, y2 + 0.85, d), 0.028)
            n = int((y2 - y) / 0.24)
            for i in range(1, n):
                t = i / n
                s.box(PAINT, a0 + (a1 - a0) * t - 0.1, a0 + (a1 - a0) * t + 0.1, y + (y2 - y) * t - 0.015,
                      y + (y2 - y) * t + 0.015, 0.35, 0.8, IRON, "")
    y = floors[0]
    a = x1 - 0.55
    foot = y - 2.4
    for q in (a - 0.2, a + 0.2):
        bar(s.at(q, foot, out - 0.1), s.at(q, y + 0.9, out - 0.1), 0.04)
    for h in np.arange(foot + 0.1, y, 0.3):
        bar(s.at(a - 0.2, h, out - 0.1), s.at(a + 0.2, h, out - 0.1), 0.028)


def ring(g, mat, w, d, profile, col=WHITE):
    """Sweep (outward, y) points round the building with mitred corners."""
    def corner(o):
        return [(-w / 2 - o, d / 2 + o), (w / 2 + o, d / 2 + o), (w / 2 + o, -d / 2 - o), (-w / 2 - o, -d / 2 - o)]
    run = 0.0
    for (o0, y0), (o1, y1) in zip(profile, profile[1:]):
        a, b = corner(o0), corner(o1)
        ln = np.hypot(o1 - o0, y1 - y0)
        for k in range(4):
            j = (k + 1) % 4
            p = [v3(a[k][0], y0, a[k][1]), v3(a[j][0], y0, a[j][1]), v3(b[j][0], y1, b[j][1]), v3(b[k][0], y1, b[k][1])]
            wide = np.linalg.norm(p[1] - p[0])
            uv = [(0, -run), (wide, -run), (wide, -run - ln), (0, -run - ln)]
            g.quad(mat, *p, uv=uv, col=col)
        run += ln


def cornice(g, w, d, y, size, brackets):
    k = size
    ring(g, STONE, w, d, [(0.0, y - 0.42 * k), (0.07 * k, y - 0.38 * k), (0.07 * k, y - 0.2 * k), (0.2 * k, y - 0.12 * k),
                          (0.42 * k, y - 0.05 * k), (0.48 * k, y), (0.48 * k, y + 0.13 * k), (0.0, y + 0.2 * k)])
    if not brackets:
        return
    for wide, deep, turn in ((w, d, 0), (d, w, np.pi / 2), (w, d, np.pi), (d, w, -np.pi / 2)):
        t = rot(UP, turn)
        n = int(wide / 0.75)
        for x in np.linspace(-wide / 2 + 0.2, wide / 2 - 0.2, n):
            c = t @ v3(x, y - 0.17 * k, deep / 2 + 0.17 * k)
            g.box(STONE, c, (0.13, 0.2 * k, 0.3 * k), t, dirty(0.15), "kt")


def parapet(g, mat, w, d, y0, y1, r, broken):
    """Wall top with coping stones, a few of them gone."""
    thick = 0.3
    ring(g, mat, w, d, [(0.0, y0), (0.0, y1)])
    ring(g, mat, w, d, [(-thick, y1), (-thick, y0 + 0.02)], dirty(0.25))
    ring(g, mat, w, d, [(0.0, y1), (-thick, y1)])
    for wide, deep, turn in ((w, d, 0), (d, w, np.pi / 2), (w, d, np.pi), (d, w, -np.pi / 2)):
        t = rot(UP, turn)
        n = 1 if g.far else max(int(wide / 1.25), 1)
        ln = (wide + 0.12) / n
        for k in range(n):
            if r.random() < broken and not g.far:
                continue
            x = -wide / 2 - 0.06 + ln * (k + 0.5)
            tw = t @ rot(UP, r.normal(0, 0.008)) @ rot((0, 0, 1), r.normal(0, 0.006))
            g.box(STONE, t @ v3(x, y1 + 0.07, deep / 2 - thick / 2), (ln - 0.02, 0.14, thick + 0.16), tw,
                  (0.94 + r.random() * 0.1,) * 3 + (1.0,))


def water_tank(g, at, r, size=1.0):
    x, y, z = at
    if g.far:
        q = 1.35 * size
        g.box(PAINT, (x, y + 0.75, z), (q * 1.3, 1.5, q * 1.3), None, IRON, "tb")
        g.lathe(WOOD, [(q, y + 1.5), (q * 0.95, y + 1.5 + 2.5 * size)], 12, (x, 0, z), lin(170, 116, 76))
        g.lathe(PAINT, [(q * 1.1, y + 1.45 + 2.5 * size), (0.0, y + 2.2 + 2.5 * size)], 12, (x, 0, z), lin(120, 96, 80))
        return
    rad, hgt, leg = 1.35 * size, 2.5 * size, 1.5
    corners = [v3(x + a * rad * 0.68, y, z + b * rad * 0.68) for a in (-1, 1) for b in (-1, 1)]
    for c in corners:
        g.box(PAINT, c + UP * leg / 2, (0.13, leg, 0.13), None, IRON, "tb")
        g.box(STONE, c + UP * 0.05, (0.4, 0.14, 0.4), None, WHITE, "b")
    for a, b in ((0, 1), (2, 3), (0, 2), (1, 3)):
        for lo, hi in ((0.15, leg - 0.1), (leg - 0.1, 0.15)):
            g.tube(PAINT, [corners[a] + UP * lo, corners[b] + UP * hi], 0.028, 4, IRON, False)
    g.box(WOOD, (x, y + leg, z), (rad * 1.9, 0.14, rad * 1.9), None, lin(150, 120, 92))
    b = y + leg + 0.07
    staves = 26
    for k in range(staves):
        a0, a1 = k / staves * 2 * np.pi, (k + 1) / staves * 2 * np.pi
        d0, d1 = v3(np.sin(a0), 0, np.cos(a0)), v3(np.sin(a1), 0, np.cos(a1))
        c = v3(x, b, z)
        tone = r.uniform(0.7, 1.12)
        col = lin(*(np.array([200, 144, 100]) * tone))
        o = r.random() * 5
        uv = [(o, 0.01), (o, 0.13), (o + hgt, 0.13), (o + hgt, 0.01)]
        g.quad(WOOD, c + d0 * rad, c + d1 * rad, c + d1 * rad * 0.95 + UP * hgt, c + d0 * rad * 0.95 + UP * hgt, uv, col)
    for h in np.linspace(0.18, hgt - 0.2, 6):
        q = rad * (1 - 0.05 * h / hgt)
        g.lathe(PAINT, [(q + 0.004, b + h - 0.03), (q + 0.02, b + h - 0.03), (q + 0.02, b + h + 0.03), (q + 0.004, b + h + 0.03)],
                staves, (x, 0, z), lin(120, 92, 74))
    top = b + hgt
    g.lathe(PAINT, [(rad * 0.9, top - 0.02), (rad * 1.12, top - 0.04), (rad * 1.12, top + 0.02), (0.1, top + 0.72), (0.0, top + 0.74)],
            20, (x, 0, z), lin(118, 98, 86))
    g.tube(PAINT, [v3(x + 0.3, y, z), v3(x + 0.3, y + leg, z)], 0.07, 6, IRON, False)


def air_unit(g, at, r, size=(1.5, 0.95, 1.2)):
    x, y, z = at
    t = rot(UP, r.normal(0, 0.05) + r.integers(0, 2) * np.pi / 2)
    c = lin(*(np.array([190, 186, 176]) * r.uniform(0.85, 1.05)))
    w, h, d = size
    p = v3(x, y, z)
    if g.far:
        g.box(PAINT, p + UP * (0.12 + h / 2), (w, h, d), t, c, "b")
        return
    for a in (-1, 1):
        g.box(WOOD, p + t @ v3(a * w * 0.32, 0.06, 0), (0.12, 0.12, d * 1.05), t, lin(140, 116, 92))
    g.box(PAINT, p + UP * (0.12 + h / 2), (w, h, d), t, c)
    top = 0.12 + h
    g.lathe(PAINT, [(0.46, top), (0.46, top + 0.09), (0.4, top + 0.09), (0.4, top + 0.02), (0.0, top + 0.02)], 14, p, lin(60, 58, 57))
    for k in range(3):
        g.box(PAINT, p + UP * (top + 0.085), (0.86, 0.015, 0.03), rot(UP, k * np.pi / 3), c)
    for k in range(6):  # louvres
        g.box(PAINT, p + t @ v3(0, 0.12 + h * (0.2 + 0.11 * k), d / 2 + 0.01), (w * 0.82, 0.03, 0.03), t, lin(96, 94, 90), "k")


def roof(g, w, d, y, plan, r):
    x, z = w / 2 - 0.3, d / 2 - 0.3
    g.quad("roof_felt", (-x, y, z), (x, y, z), (x, y, -z), (-x, y, -z), [(-x, z), (x, z), (x, -z), (-x, -z)])
    for item in plan:
        kind, a, b = item[:3]
        px, pz = a * (w / 2 - 1.6), b * (d / 2 - 1.6)
        if kind == "tank":
            water_tank(g, (px, y, pz), r, item[3] if len(item) > 3 else 1.0)
        elif kind == "ac":
            air_unit(g, (px, y, pz), r)
        elif kind == "hut":
            s = 2.4
            g.box(g.wall, (px, y + 1.15, pz), (s, 2.3, 3.0), None, WHITE, "b")
            g.box(STONE, (px, y + 2.36, pz), (s + 0.3, 0.14, 3.3))
            g.box(PAINT, (px, y + 1.0, pz + 1.51), (0.95, 2.0, 0.06), None, lin(96, 104, 98))
        elif kind == "stack":
            g.box(g.wall, (px, y + 0.9, pz), (0.75, 1.8, 1.4), None, WHITE, "b")
            g.box(STONE, (px, y + 1.84, pz), (0.95, 0.14, 1.6))
            for k in (-0.4, 0.05, 0.45):
                g.lathe(STONE, [(0.15, y + 1.9), (0.12, y + 2.4), (0.09, y + 2.4), (0.09, y + 2.2)], 8, (px, 0, pz + k), lin(230, 170, 140))
        elif kind == "light":
            g.box(PAINT, (px, y + 0.2, pz), (1.8, 0.4, 2.6), None, lin(120, 118, 112), "b")
            for sg in (-1, 1):
                t = rot((0, 0, 1), sg * 0.5)
                g.box(GLASS, v3(px - sg * 0.45, y + 0.62, pz), (1.02, 0.05, 2.5), t, (0.9, 1, 1, 1))
    if g.far:
        return
    for _ in range(3):
        px, pz = r.uniform(-0.8, 0.8) * x, r.uniform(-0.8, 0.8) * z
        g.tube(PAINT, [v3(px, y, pz), v3(px, y + r.uniform(0.4, 0.8), pz)], 0.06, 6, lin(120, 104, 92))
    for _ in range(5):  # stray planks and felt
        px, pz = r.uniform(-0.85, 0.85) * x, r.uniform(-0.85, 0.85) * z
        g.box(WOOD, (px, y + 0.03, pz), (r.uniform(0.8, 2.2), 0.05, 0.16), rot(UP, r.uniform(0, 3)), lin(150, 128, 104))


def building(spec, seed, far=False):
    """far: the same house with flat windows and plain ironwork, for the streets behind."""
    g = Geo(seed)
    g.far = far
    r = np.random.default_rng(seed)
    g.wall = spec["wall"]
    w, d, mat, floors = spec["w"], spec["d"], spec["wall"], spec["floors"]
    ground, storey = spec.get("ground", 3.9), spec.get("storey", 3.25)
    top = ground + storey * (floors - 1) + 0.25
    par = spec.get("parapet", 0.95)
    win_w, win_h = spec.get("window", (1.15, 1.85))
    style = spec.get("lintel", "flat")
    frame = spec.get("frame", FRAME)
    shop = spec.get("shop")
    band = spec.get("bands", False)
    sides = {
        "front": Side(g, (-w / 2, 0, d / 2), (1, 0, 0), w), "right": Side(g, (w / 2, 0, d / 2), (0, 0, -1), d),
        "back": Side(g, (w / 2, 0, -d / 2), (-1, 0, 0), w), "left": Side(g, (-w / 2, 0, -d / 2), (0, 0, 1), d),
    }
    for key, s in sides.items():
        front = key == "front"
        bays = spec.get("bays", 4) if key in ("front", "back") else spec.get("side_bays", 3)
        pitch = s.w / bays
        holes, jobs = [], []
        shop_here = shop and (front or key in spec.get("shop_sides", ()))
        if shop_here:
            a, b = (0.55, s.w - 0.55) if front else ((0.55, 5.2) if key == "right" else (s.w - 5.2, s.w - 0.55))
            holes.append((a, b, 0.0, ground - 0.35))
            jobs.append(("shop", holes[-1]))
        escape = spec.get("escape") if front or spec.get("escape_side") == key else None
        if spec.get("escape_side", "front") != key:
            escape = None
        for f in range(floors):
            y0 = (ground + storey * (f - 1) + 0.85) if f > 0 else 1.15
            for b in range(bays):
                x = pitch * (b + 0.5)
                if f == 0:
                    if shop_here and front:
                        continue
                    if shop_here and holes[0][0] - 0.9 < x < holes[0][1] + 0.9:
                        continue
                    if r.random() < 0.3 and win_w + 0.3 < pitch:
                        h = (x - 0.6, x + 0.6, 0.0, 2.45)
                        holes.append(h)
                        jobs.append(("door", h))
                        continue
                    if r.random() < 0.3:
                        continue
                elif not front and r.random() < spec.get("blank", 0.16):
                    continue
                h = (x - win_w / 2, x + win_w / 2, y0, y0 + (win_h if f else 1.6))
                holes.append(h)
                q = r.random()
                if q < spec.get("boards", 0.24) * (1.0 if f else 1.8):
                    jobs.append(("boards", h))
                elif q > 0.95:
                    jobs.append(("blind", h))
                else:
                    jobs.append(("sash", h))
        ledges = [top - 0.45]
        if band:
            ledges += [ground + storey * k - 0.05 for k in range(floors - 1)]
        wall(s, mat, top, holes, ledges)
        for kind, h in jobs:
            if kind == "shop":
                reveal(s, mat, h, 0.12)
                shop_front(s, h[0], h[1], h[3], shop, r, spec.get("awning", True), spec.get("closed", 0.2))
            elif kind == "door":
                reveal(s, mat, h, 0.2)
                door(s, h[0], h[1], h[3], [lin(110, 128, 104), lin(92, 104, 122), lin(150, 100, 70), lin(96, 88, 80)][r.integers(4)], r)
            else:
                if not far:
                    reveal(s, mat, h, 0.24)
                trim_opening(s, h, style)
                if kind == "sash":
                    sash(s, h, frame, r)
                    if not far and r.random() < spec.get("units", 0.1) and h[2] > 3:
                        window_unit(s, (h[0] + h[1]) / 2, h[2], r)
                elif kind == "boards":
                    boarded(s, h, r)
                else:
                    bricked_up(s, h, mat)
        if escape is not None and floors > 2:
            fire_escape(s, s.w * escape, [ground + storey * k + 0.55 for k in range(floors - 1)], r)
        if not far and (key in ("left", "right") or not shop):  # downpipe
            px = 0.35 if key == "left" else s.w - 0.4
            col = lin(86, 90, 84)
            s.g.tube(PAINT, [s.at(px, top - 0.3, 0.45), s.at(px, top - 0.75, 0.1), s.at(px, 0.35, 0.1), s.at(px, 0.15, 0.3)], 0.06, 6, col, False)
            for y in np.arange(1.2, top - 1, 2.2):
                s.box(PAINT, px - 0.1, px + 0.1, y, y + 0.07, 0.0, 0.17, col)
        if spec.get("quoins") and not far:
            y, k = 0.0, 0
            while y < top - 0.75:
                ln = 0.52 if k % 2 else 0.32
                s.box(STONE, -0.03, ln, y + 0.01, y + 0.35, -0.02, 0.03)
                s.box(STONE, s.w - (0.84 - ln), s.w + 0.03, y + 0.01, y + 0.35, -0.02, 0.03)
                y += 0.36
                k += 1
        elif spec.get("piers"):
            for x in (0.0, s.w - 0.45):
                s.box(mat, x, x + 0.45, 0.0, top - 0.42, -0.02, 0.09)
    if band:
        for k in range(floors - 1):
            y = ground + storey * k - 0.02
            ring(g, STONE, w, d, [(0.0, y - 0.02), (0.07, y), (0.1, y + 0.16), (0.0, y + 0.22)])
    ring(g, STONE, w, d, [(0.06, -0.1), (0.06, 0.28), (0.0, 0.34)], dirty(0.35))
    cornice(g, w, d, top, spec.get("cornice", 1.0), spec.get("brackets", True) and not far)
    parapet(g, mat, w, d, top + 0.1, top + par, r, spec.get("broken", 0.05))
    roof(g, w, d, top + 0.25, spec.get("roof", []), r)
    return g


SPECS = {
    "house_a": dict(w=13.0, d=13.0, floors=3, wall="brick_red", shop="red", shop_sides=("right",), bays=4, lintel="flat",
                    roof=[("tank", -0.3, -0.35), ("ac", 0.45, 0.3), ("ac", -0.5, 0.55), ("stack", 0.95, -0.8)]),
    "house_b": dict(w=12.0, d=12.0, floors=3, wall="brick_cream", shop="blue", shop_sides=("left", "right"), bays=3,
                    window=(1.3, 1.9), lintel="hood", bands=True, units=0.2, side_bays=3,
                    roof=[("ac", -0.55, 0.45), ("ac", 0.0, 0.1), ("ac", 0.65, 0.35), ("hut", 0.4, -0.7)]),
    "house_c": dict(w=12.5, d=13.0, floors=3, wall="plaster_flaking", shop="yellow", bays=3, window=(1.35, 1.9), lintel="flat",
                    frame=lin(150, 142, 128), escape=0.5, boards=0.2, closed=0.3,
                    roof=[("tank", 0.1, -0.5), ("ac", 0.6, 0.1), ("ac", -0.55, 0.5), ("light", -0.5, -0.4)]),
    "house_d": dict(w=14.0, d=13.0, floors=4, wall="brick_red", shop="red", bays=4, lintel="key", bands=True, escape=0.5,
                    side_bays=4, cornice=1.25, roof=[("ac", -0.5, 0.4), ("ac", 0.2, 0.55), ("hut", 0.6, -0.5)]),
    "house_e": dict(w=16.0, d=12.0, floors=4, wall="brick_dark", shop="blue", bays=5, lintel="flat", escape=0.5, quoins=True,
                    cornice=1.2, roof=[("ac", -0.7, 0.2), ("ac", -0.2, -0.3), ("ac", 0.3, 0.35), ("tank", 0.75, -0.5, 1.1)]),
    "house_f": dict(w=15.0, d=12.0, floors=2, wall="brick_cream", bays=5, lintel="flat", piers=True, boards=0.35, broken=0.12,
                    brackets=False, roof=[("tank", 0.05, -0.55), ("ac", -0.6, 0.35), ("ac", 0.5, 0.3)]),
    "house_g": dict(w=14.0, d=12.0, floors=2, wall="brick_red", shop="green", shop_sides=("left", "right"), bays=4, lintel="hood",
                    side_bays=3, roof=[("ac", -0.6, 0.5), ("ac", 0.2, 0.0), ("ac", 0.55, 0.45), ("light", -0.3, -0.6)]),
    "house_h": dict(w=11.5, d=12.0, floors=4, wall="plaster_mint", bays=3, lintel="flat", frame=lin(110, 108, 98), quoins=False,
                    boards=0.34, units=0.25, bands=True, roof=[("ac", 0.0, 0.4), ("ac", -0.6, -0.1), ("stack", 0.95, -0.4)]),
    "house_i": dict(w=13.0, d=12.0, floors=3, wall="plaster_ochre", shop="green", bays=4, lintel="key", quoins=True, piers=False,
                    side_bays=3, units=0.18, roof=[("tank", -0.55, -0.5), ("ac", 0.5, 0.45), ("ac", 0.55, -0.35)]),
}


def make_all():
    out = {name: building(spec, 100 + k * 7) for k, (name, spec) in enumerate(SPECS.items())}
    out.update({name + "_far": building(spec, 100 + k * 7, True) for k, (name, spec) in enumerate(SPECS.items())})
    return out
