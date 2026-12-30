"""Palms, scrap, sheds and signs for Breaker's Beach."""
import numpy as np
from geo import Geo, UP, WHITE, lin, rot, unit, v3
import town_props

PAINT = "painted_metal"
RUST = "ship_rust"


def palm(seed, height, lean, fronds=17):
    g = Geo(seed)
    r = np.random.default_rng(seed)
    pts, rad = [], []
    n = 15
    for k in range(n + 1):
        t = k / n
        pts.append(v3(lean * t * t * height * 0.32, -0.3 + (height + 0.3) * t, 0.05 * np.sin(t * 5)))
        rad.append(0.30 * (1 - t) ** 3 + 0.17 - 0.04 * t)
    # Leaf scars ring the trunk.
    fine, frad = [], []
    for k in range(n * 4 + 1):
        t = k / 4
        i = min(int(t), n - 1)
        fine.append(pts[i] + (pts[i + 1] - pts[i]) * (t - i))
        frad.append((rad[i] + (rad[i + 1] - rad[i]) * (t - i)) * (1.07 if k % 2 else 0.95))
    g.tube("bark", fine, frad, 9, lin(214, 196, 172), False)
    top = pts[-1]
    for k in range(5):
        a = k * 1.26 + 0.3
        g.lathe("bark", [(0, -0.15), (0.13, -0.08), (0.15, 0.03), (0.09, 0.13), (0, 0.16)], 8,
                top + v3(np.cos(a) * 0.25, -0.18, np.sin(a) * 0.25), lin(150, 128, 70))
    for k in range(fronds + 5):
        dead = k >= fronds
        a = k * 2.399 + r.uniform(-0.2, 0.2)
        out = v3(np.cos(a), 0, np.sin(a))
        rise = -1.0 if dead else 1.05 - 1.35 * (k / fronds) + r.uniform(-0.1, 0.1)
        ln = r.uniform(3.1, 4.0) * (0.75 if dead else 1.0)
        p = top + out * 0.1 + UP * 0.05
        d = unit(out + UP * rise)
        seg = 11
        spine = [p]
        for i in range(seg):
            d = unit(d - UP * (0.13 + 0.016 * i) * (0.6 if dead else 1.0))
            p = p + d * ln / seg
            spine.append(p)
        side = unit(np.cross(out, UP))
        green = np.array([0.085, 0.16, 0.035]) * r.uniform(0.75, 1.25)
        tone = np.array([0.23, 0.15, 0.065]) if dead else green + np.array([0.10, 0.06, 0.0]) * r.random() * (k / fronds)
        for i in range(seg):
            g.quad("grass", spine[i] - side * 0.025, spine[i] + side * 0.025, spine[i + 1] + side * 0.015, spine[i + 1] - side * 0.015,
                   [(0, 0.3), (0, 0.3), (0, 0.4), (0, 0.4)], tuple(np.array([0.24, 0.24, 0.08])) + (1,), [UP] * 4)
            if i == 0:
                continue
            fwd = unit(spine[i + 1] - spine[i])
            nn = np.cross(side, fwd)
            nn = nn if nn[1] > 0 else -nn
            t = i / seg
            wide = 0.85 * np.sin(np.pi * min(0.18 + 0.80 * t, 1)) ** 0.6 * (0.6 if dead else 1.0)
            for s in (-1, 1):
                for h in range(2):
                    q = spine[i] + (spine[i + 1] - spine[i]) * h * 0.5
                    droop = r.uniform(0.25, 0.5) + (0.5 if dead else 0)
                    tip = q + side * s * wide * r.uniform(0.85, 1.1) + fwd * wide * 0.55 - UP * wide * droop
                    mid = q + side * s * wide * 0.5 + fwd * wide * 0.2 - UP * wide * droop * 0.25
                    c = tone * r.uniform(0.7, 1.25)
                    w = fwd * 0.055
                    nr = [unit(nn + side * s * 0.3)] * 4
                    c0, c1 = tuple(c * 0.7) + (1,), tuple(c) + (1,)
                    g.quad("grass", q - w * 0.6, q + w * 0.6, mid + w, mid - w, [(0, 0.4), (0, 0.4), (0, 0.7), (0, 0.7)], [c0, c0, c1, c1], nr)
                    g.tri("grass", [mid - w, mid + w, tip], [(0, 0.7), (0, 0.7), (0, 1)], c1, nr[:3])
    return g


def plate(seed, w, h, curl):
    """A torn sheet of hull, lying about flat."""
    g = Geo(seed)
    r = np.random.default_rng(seed)
    n, m = 6, 4
    edge = lambda: r.uniform(-0.055, 0.055) * h
    grid = []
    for j in range(m + 1):
        row = []
        for i in range(n + 1):
            x = (i / n - 0.5) * w + (edge() if i in (0, n) else 0)
            z = (j / m - 0.5) * h + (edge() if j in (0, m) else 0)
            y = curl * (x / w) ** 2 * 1.6 + 0.10 * np.sin(x * 2.1 + z) + r.normal(0, 0.015) + 0.05
            if i == n and j == m:
                y += 0.35 * curl + 0.12
            row.append(v3(x, y, z))
        grid.append(row)
    mat = [RUST, "ship_red", "ship_black"][seed % 3]
    for j in range(m):
        for i in range(n):
            q = [grid[j + 1][i], grid[j + 1][i + 1], grid[j][i + 1], grid[j][i]]
            uv = [(p[0], p[2]) for p in q]
            g.quad(mat, *q, uv=uv)
            g.quad(RUST, *[p - UP * 0.03 for p in q[::-1]], uv=uv[::-1], col=(0.6, 0.55, 0.5, 1))
    for x in np.arange(-w / 2 + 0.35, w / 2, 0.8):
        if r.random() < 0.55:
            i = int(np.clip((x / w + 0.5) * n, 0, n - 1))
            a, b = grid[0][i], grid[m][i]
            g.box(RUST, (a + b) / 2 + UP * 0.09, (0.05, 0.16, h * 0.9), rot((1, 0, 0), -np.arctan2(b[1] - a[1], h)), (0.7, 0.6, 0.55, 1))
    return g


def heap():
    """Offcuts dragged into a pile, 7 m across, solid enough to steer round."""
    g = Geo(60)
    r = np.random.default_rng(60)
    for k in range(15):
        p = plate(61 + k, r.uniform(1.8, 3.4), r.uniform(1.2, 2.2), r.uniform(0, 0.5))
        a, q = r.uniform(0, 2 * np.pi), 2.6 * r.random() ** 0.6
        t = rot(UP, r.uniform(0, 6.3)) @ rot((1, 0, 0), r.normal(0, 0.35)) @ rot((0, 0, 1), r.normal(0, 0.35))
        g.add(p, (np.cos(a) * q, 0.05 + (2.6 - q) * 0.5 * r.uniform(0.5, 1), np.sin(a) * q), t)
    for k in range(16):
        a = r.uniform(0, 2 * np.pi)
        c = v3(np.cos(a) * 1.6, r.uniform(0.3, 1.3), np.sin(a) * 1.6)
        d = unit(v3(r.normal(), r.normal(0, 0.35), r.normal())) * r.uniform(0.9, 2.2)
        if k % 2:
            g.tube(RUST, [c - d, c + d * 0.2 + UP * 0.1, c + d], 0.09, 6)
        else:
            t = np.stack([unit(d), unit(np.cross(UP, d)), unit(np.cross(d, np.cross(UP, d)))], 1)
            g.box(RUST, c, (np.linalg.norm(d) * 2, 0.06, 0.3), t)
            g.box(RUST, c, (np.linalg.norm(d) * 2, 0.3, 0.06), t)
    return g


def shed(colour, seed):
    """Corrugated workshop, 9 by 6 m, open along +Z."""
    g = Geo(seed)
    r = np.random.default_rng(seed)

    def sheet(a, b, c, d, n, tone):
        a, b, c, d = v3(*a), v3(*b), v3(*c), v3(*d)
        nrm = unit(np.cross(b - a, d - a))
        for k in range(n):
            shade = tuple(np.array(tone[:3]) * r.uniform(0.75, 1.1)) if k % 6 == 0 else shade
            f0, f1 = k / n, (k + 1) / n
            o0, o1 = nrm * 0.05 * (k % 2), nrm * 0.05 * ((k + 1) % 2)
            q = [a + (b - a) * f0 + o0, a + (b - a) * f1 + o1, d + (c - d) * f1 + o1, d + (c - d) * f0 + o0]
            g.quad(PAINT, *q, col=shade + (0.8,))
            g.quad(RUST, *[p - nrm * 0.02 for p in q[::-1]], col=(0.4, 0.36, 0.34, 1))
    shade = tuple(colour[:3])
    sheet((4.5, 0, -3), (-4.5, 0, -3), (-4.5, 3.4, -3), (4.5, 3.4, -3), 54, colour)
    sheet((-4.5, 0, -3), (-4.5, 0, 3), (-4.5, 2.7, 3), (-4.5, 3.4, -3), 36, colour)
    sheet((4.5, 0, 3), (4.5, 0, -3), (4.5, 3.4, -3), (4.5, 2.7, 3), 36, colour)
    sheet((-4.9, 2.65, 3.7), (4.9, 2.65, 3.7), (4.9, 3.6, -3.4), (-4.9, 3.6, -3.4), 58, lin(190, 178, 160))
    for x in (-4.4, -1.5, 1.5, 4.4):
        g.box("wood_boards", (x, 1.35, 3.0), (0.16, 2.75, 0.16))
    g.box("wood_boards", (0, 0.9, -2.3), (6.0, 0.08, 0.9))
    for x in (-2.8, 0, 2.8):
        g.box("wood_boards", (x, 0.45, -2.3), (0.1, 0.9, 0.8))
    g.quad("sand", v3(-4.4, 0.03, 3), v3(4.4, 0.03, 3), v3(4.4, 0.03, -3), v3(-4.4, 0.03, -3), None, (0, 0.3, 0, 1))
    return g


def container(colour, seed):
    """Site store, 6 by 2.4 m."""
    g = Geo(seed)
    g.box(PAINT, (0, 1.3, 0), (5.9, 2.4, 2.3), None, colour)
    for s in (-1, 1):
        for x in np.arange(-2.7, 2.8, 0.42):
            g.box(PAINT, (x, 1.3, s * 1.17), (0.2, 2.2, 0.06), None, colour)
        for x in (-2.95, 2.95):
            g.box(PAINT, (x, 1.3, s * 1.14), (0.16, 2.6, 0.16), None, colour)
        for y in (0.1, 2.52):
            g.box(PAINT, (0, y, s * 1.14), (6.0, 0.16, 0.16), None, colour)
    for z in (-0.55, 0.55):
        g.box(PAINT, (2.97, 1.3, z), (0.06, 2.3, 1.02), None, colour)
        for q in (-0.25, 0.25):
            g.tube(RUST, [(3.03, 0.2, z + q), (3.03, 2.4, z + q)], 0.03, 5)
    return g


def bottles():
    """Rack of cutting gas."""
    g = Geo(80)
    for i in range(4):
        for j in range(2):
            c = [lin(40, 70, 110), lin(120, 40, 34)][(i + j) % 2]
            g.lathe(PAINT, [(0.13, 0.0), (0.13, 1.25), (0.09, 1.4), (0.04, 1.45), (0.04, 1.6), (0, 1.6)], 10, (i * 0.31 - 0.46, 0.06, j * 0.31), c)
    g.box(RUST, (0, 0.03, 0.15), (1.5, 0.06, 0.9))
    for z in (-0.17, 0.48):
        g.box(RUST, (0, 0.9, z), (1.4, 0.06, 0.04))
    return g


def anchor():
    """Stockless anchor lying on the sand with a few links of chain."""
    g = Geo(81)
    g.box(RUST, (0, 0.35, 0), (0.34, 0.3, 2.6))
    g.box(RUST, (0, 0.35, 1.35), (1.7, 0.55, 0.5))
    for s in (-1, 1):
        g.box(RUST, (s * 0.85, 0.45, 0.65), (0.34, 0.26, 1.5), rot(UP, s * 0.2))
    r = np.random.default_rng(3)
    p = v3(0, 0.12, -1.45)
    a = np.pi * 1.5
    for k in range(16):
        a += r.normal(0, 0.28)
        d = v3(np.cos(a), 0, np.sin(a))
        s = np.cross(d, UP) if k % 2 else UP
        ring = [p + d * (np.cos(t) * 0.22) + s * (np.sin(t) * 0.12) for t in np.linspace(0, 2 * np.pi, 9)]
        g.tube(RUST, [q + UP * (0.06 if k % 2 == 0 else 0) for q in ring], 0.045, 5, WHITE, False)
        p = p + d * 0.32
    return g


def drum():
    return town_props.barrel(lin(38, 104, 122))


round_ = town_props._round
town_props.ICONS.update({
    "sign_anchor": (lin(24, 78, 96), [[(-0.05, -0.35), (0.05, -0.35), (0.05, 0.42), (-0.05, 0.42)], [(-0.24, 0.24), (0.24, 0.24), (0.24, 0.33), (-0.24, 0.33)],
                                      round_(0.0, 0.5, 0.11),
                                      [(-0.52, -0.16), (-0.40, -0.40), (0.0, -0.60), (0.40, -0.40), (0.52, -0.16), (0.34, -0.26), (0.0, -0.40), (-0.34, -0.26)]]),
    "sign_fish": (lin(196, 84, 34), [[(-0.42, 0.0), (-0.2, -0.24), (0.2, -0.26), (0.55, -0.02), (0.2, 0.24), (-0.2, 0.22)],
                                     [(-0.36, 0.0), (-0.72, -0.27), (-0.72, 0.27)]]),
    "sign_flame": (lin(170, 34, 30), [[(-0.3, -0.5), (0.3, -0.5), (0.42, -0.12), (0.2, 0.14), (0.12, 0.6), (-0.12, 0.26), (-0.24, 0.3), (-0.42, -0.1)]]),
})


def make():
    return {
        "palms": {"palm_a": palm(1, 8.6, 0.55), "palm_b": palm(2, 6.6, -0.8), "palm_c": palm(3, 10.2, 0.25, 19)},
        "scrap": {"plate_a": plate(3, 2.4, 1.6, 0.15), "plate_b": plate(4, 1.7, 1.5, 0.45), "plate_c": plate(5, 3.0, 1.9, 0.25),
                  "plate_d": plate(6, 1.1, 0.8, 0.3), "chip": plate(9, 0.55, 0.4, 0.1), "heap": heap(), "anchor": anchor()},
        "yard": {"shed_a": shed(lin(120, 152, 150), 70), "shed_b": shed(lin(182, 120, 76), 71), "store_red": container(lin(150, 52, 36), 72),
                 "store_blue": container(lin(52, 92, 112), 73), "bottles": bottles()},
        "drops": {"sign_anchor": town_props.sign("sign_anchor"), "sign_fish": town_props.sign("sign_fish"),
                  "sign_flame": town_props.sign("sign_flame"), "sign_post": town_props.sign_post(), "drum": drum()},
    }
