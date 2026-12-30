"""The rest of the airport: terminal, hangars, lamps, ground vehicles, boards that drop."""
import numpy as np
from geo import Geo, UP, WHITE, lin, rot, unit, v3
from air_kit import BLACK, CONCRETE, GLASS, PAINT, RUST, STEEL
import town_props

PALE = lin(222, 210, 192)
YELLOW, RED, BLUE = lin(214, 156, 40), lin(176, 50, 34), lin(52, 98, 124)
DOOR = lin(158, 122, 98)
GLOW = (1.0, 0.62, 0.26, 1.0)


def corrugated(g, a, b, c, d, pitch=0.3, deep=0.045, col=WHITE, mat=PAINT):
    """A ribbed sheet: ribs run from a-b to d-c."""
    a, b, c, d = [np.asarray(p, dtype=np.float64) for p in (a, b, c, d)]
    n = max(int(np.linalg.norm(b - a) / pitch), 1) * 2
    out = unit(np.cross(b - a, d - a))
    long = np.linalg.norm(d - a)
    for k in range(n):
        f, h = k / n, (k + 1) / n
        u, w = out * deep * (k % 2), out * deep * ((k + 1) % 2)
        p = [a + (b - a) * f + u, a + (b - a) * h + w, d + (c - d) * h + w, d + (c - d) * f + u]
        x0, x1 = np.linalg.norm(b - a) * f, np.linalg.norm(b - a) * h
        g.quad(mat, *p, uv=[(x0, 0), (x1, 0), (x1, -long), (x0, -long)], col=col)


def hangar(seed, open_by, tone):
    """Round roof 22 m wide and 24 m long, doors at +Z, one of them stuck part open."""
    g = Geo(seed)
    r = np.random.default_rng(seed)
    half, high, deep = 11.0, 9.4, 24.0
    n, bays = 18, 8

    def arch(k, grow=0.0):
        a = np.pi * k / n
        return v3(-np.cos(a) * (half + grow), np.sin(a) ** 0.86 * (high + grow), 0)

    for bay in range(bays):
        z0, z1 = deep / 2 - deep * bay / bays, deep / 2 - deep * (bay + 1) / bays
        for k in range(n):
            if r.random() < 0.05 and 3 < k < n - 3:
                continue  # sheet gone
            c = np.array(tone[:3]) * r.uniform(0.86, 1.08)
            p, q = arch(k), arch(k + 1)
            w = v3(0, 0, 1)
            corrugated(g, p + w * z0, p + w * z1, q + w * z1, q + w * z0, 0.38, 0.05, tuple(c) + (0.7 if k in (0, n - 1) else 1.0,), RUST if r.random() < 0.12 else PAINT)
        for k in range(n):  # hoops outside, as in the picture, and the dark within
            p, q = arch(k, 0.06), arch(k + 1, 0.06)
            g.tube(PAINT, [p + v3(0, 0, z0), q + v3(0, 0, z0)], 0.09, 4, PALE, False)
            a, b = arch(k, -0.12), arch(k + 1, -0.12)
            g.quad(PAINT, b + v3(0, 0, z0), b + v3(0, 0, z1), a + v3(0, 0, z1), a + v3(0, 0, z0), col=(0.10, 0.075, 0.06, 1))
    for z, s in ((deep / 2, 1), (-deep / 2, -1)):
        door = 5.6 if s > 0 else 0.0
        for k in range(n):
            p, q = arch(k) + v3(0, 0, z), arch(k + 1) + v3(0, 0, z)
            if s > 0:
                p0, q0 = v3(p[0], door, z), v3(q[0], door, z)
                if max(p[1], q[1]) < door:
                    p0, q0 = p, q
                    continue
                p0[1], q0[1] = min(p[1], door), min(q[1], door)
                corrugated(g, p0, q0, q, p, 0.3, 0.04, DOOR)
            else:
                corrugated(g, v3(q[0], 0, z), v3(p[0], 0, z), p, q, 0.3, 0.04, DOOR)
    z = deep / 2 + 0.1
    g.box(RUST, (0, 5.65, z), (20.4, 0.35, 0.35))
    g.box(PAINT, (0, 0.03, 0), (21.6, 0.06, deep), None, lin(120, 108, 96))
    # Six leaves: two pushed back, one off its rail.
    leaf = 20.0 / 6
    for k, x in enumerate((-8.35, -7.6, -5.0 - open_by, 5.0 + open_by * 0.4, 7.7, 8.35)):
        lean = 0.10 if k == 3 else 0.0
        t = rot((0, 0, 1), lean)
        c = v3(x, 2.75 - abs(lean) * 1.5, z + 0.1 * (k % 2))
        w = v3(leaf / 2, 0, 0)
        h = v3(0, 2.7, 0)
        shade = np.array(DOOR[:3]) * r.uniform(0.7, 1.35)
        corrugated(g, c + t @ (-w - h), c + t @ (w - h), c + t @ (w + h), c + t @ (-w + h), 0.24, 0.05, tuple(shade) + (0.85,), RUST if k == 4 else PAINT)
        corrugated(g, c + t @ (w - h), c + t @ (-w - h), c + t @ (-w + h), c + t @ (w + h), 0.24, 0.02, (0.12, 0.09, 0.07, 1))
        for yy in (-2.6, 0.0, 2.6):
            g.box(RUST, c + t @ v3(0, yy, 0.07), (leaf, 0.12, 0.08), t)
    return g


def terminal():
    """Two storeys, 52 by 14 m, a glass front toward +Z under a deep flat roof."""
    g = Geo(5)
    r = np.random.default_rng(5)
    w, d, h = 52.0, 14.0, 8.4
    for y, th in ((0.5, 1.0), (4.4, 0.7), (h, 0.9)):
        g.box(CONCRETE, (0, y, 0), (w, th, d), None, PALE)
    g.box(CONCRETE, (0, h + 0.55, 1.0), (w + 3.0, 0.5, d + 4.2), None, lin(232, 220, 204))
    g.box("roof_felt", (0, h + 0.82, 1.0), (w + 2.2, 0.06, d + 3.4))
    g.box(CONCRETE, (0, h / 2, -d / 2 + 0.2), (w, h, 0.4), None, PALE)
    for x in (-w / 2 + 0.2, w / 2 - 0.2):
        g.box(CONCRETE, (x, h / 2, 0), (0.4, h, d), None, PALE)
    g.box(PAINT, (0, h / 2, -1.5), (w - 1, h, 0.1), None, (0.05, 0.045, 0.045, 1))
    n = 26
    for k in range(n + 1):
        x = -w / 2 + 0.4 + (w - 0.8) * k / n
        g.box(PAINT, (x, h / 2, d / 2 - 0.45), (0.14, h - 0.6, 0.28), None, lin(196, 178, 156))
        if k % 6 == 0:
            g.box(CONCRETE, (x, h / 2 + 0.2, d / 2 + 1.6), (0.5, h + 0.2, 0.5), None, PALE)
        if k == n:
            break
        x1 = x + (w - 0.8) / n
        for y0, y1 in ((1.0, 4.05), (4.75, 7.95)):
            kind = r.random()
            z = d / 2 - 0.45
            if kind < 0.16:
                if y0 < 2:
                    g.box("wood_boards", ((x + x1) / 2, (y0 + y1) / 2, z), (x1 - x, y1 - y0, 0.06), None, lin(176, 140, 104))
                continue
            s = r.uniform(0.5, 0.95)
            col = (s, s, s, 1)
            if kind > 0.94:
                col = (s * 2.4, s * 1.5, s * 0.8, 1)  # last of the sun in one pane
            top = y1 if kind > 0.3 else y0 + (y1 - y0) * r.uniform(0.15, 0.5)
            top2 = y1 if kind > 0.3 else y0 + (y1 - y0) * r.uniform(0.15, 0.7)
            g.quad(GLASS, v3(x, y0, z), v3(x1, y0, z), v3(x1, top2, z), v3(x, top, z), col=col)
            g.box(PAINT, ((x + x1) / 2, (y0 + y1) / 2, z + 0.02), (x1 - x, 0.09, 0.12), None, lin(196, 178, 156))
    for x in (-18, -7, 6, 17):
        g.box(PAINT, (x, h + 1.5, -1), (3.0, 1.4, 2.2), None, lin(190, 180, 166))
        g.lathe(PAINT, [(0.7, 0.0), (0.7, 0.3), (0.0, 0.3)], 12, (x, h + 2.2, -1), lin(120, 112, 102), False)
    # Letters gone from the roof sign, only the frame and three blank panels are left.
    for k in range(9):
        g.tube(PAINT, [(-12 + k * 3, h + 0.8, 7.0), (-12 + k * 3, h + 3.0, 7.0)], 0.05, 4, STEEL, False)
    for y in (h + 1.2, h + 2.9):
        g.tube(PAINT, [(-12, y, 7.0), (12, y, 7.0)], 0.05, 4, STEEL, False)
    for x, tilt in ((-9.0, 0.0), (1.5, 0.06), (7.4, -0.25)):
        g.box(PAINT, (x, h + 2.05, 7.08), (2.3, 1.5, 0.08), rot((0, 0, 1), tilt), BLUE)
    return g


def pier():
    """A boarding bridge on wheels, its end hanging open. Runs along Z, 13 m."""
    g = Geo(6)
    for s, c in ((-1, PALE), (1, PALE)):
        corrugated(g, *((v3(-1.4, 3.4, -6.5), v3(-1.4, 3.4, 6.5), v3(-1.4, 6.0, 6.5), v3(-1.4, 6.0, -6.5)) if s < 0 else
                        (v3(1.4, 3.4, 6.5), v3(1.4, 3.4, -6.5), v3(1.4, 6.0, -6.5), v3(1.4, 6.0, 6.5))), 0.5, 0.05, c)
    g.box(PAINT, (0, 6.05, 0), (3.0, 0.16, 13.2), None, lin(206, 192, 172))
    g.box(PAINT, (0, 3.35, 0), (3.0, 0.2, 13.2), None, STEEL)
    g.box(PAINT, (0, 4.7, 6.45), (2.7, 2.5, 0.05), None, BLACK)
    for x in (-1.2, 1.2):
        g.tube(PAINT, [(x, 0.4, 4.5), (x, 3.3, 4.5)], 0.14, 8, YELLOW)
        g.box(PAINT, (x, 0.35, 4.5), (0.35, 0.7, 0.9), None, BLACK)
    g.box(CONCRETE, (0, 1.7, -5.8), (1.6, 3.4, 1.0), None, PALE)
    return g


def lamp():
    """Runway edge light: a stub, a cage, a small warm glass."""
    g = Geo(7)
    g.lathe(PAINT, [(0.14, 0.0), (0.14, 0.05), (0.05, 0.08), (0.05, 0.28), (0.09, 0.3), (0.09, 0.34)], 8, (0, 0, 0), YELLOW, False)
    g.lathe("bulb", [(0.085, 0.34), (0.095, 0.42), (0.05, 0.5), (0.0, 0.52)], 8, (0, 0, 0), GLOW)
    return g


def approach():
    """A row of approach lights on a frangible frame, 4.4 m wide."""
    g = Geo(8)
    for x in (-1.8, 1.8):
        g.tube(PAINT, [(x, 0, 0), (x, 1.2, 0)], 0.05, 5, lin(196, 84, 36), False)
    g.box(PAINT, (0, 1.2, 0), (4.4, 0.08, 0.08), None, lin(196, 84, 36))
    for k in range(5):
        g.lathe("bulb", [(0.06, 0.0), (0.13, 0.06), (0.11, 0.16), (0.0, 0.2)], 8, (-2 + k, 1.24, 0), GLOW)
    return g


def windsock():
    g = Geo(9)
    g.tube(PAINT, [(0, 0, 0), (0, 6.2, 0)], [0.09, 0.05], 7, lin(214, 206, 190), False)
    rows = [(0.0, 0.46, 0.0), (0.8, 0.42, -0.10), (1.6, 0.36, -0.35), (2.4, 0.29, -0.8), (3.1, 0.22, -1.4)]
    n = 10
    for k, ((x0, r0, y0), (x1, r1, y1)) in enumerate(zip(rows, rows[1:])):
        c = lin(206, 92, 36) if k % 2 == 0 else lin(226, 216, 198)
        for j in range(n):
            a, b = j / n * 2 * np.pi, (j + 1) / n * 2 * np.pi
            p = [v3(x, 6.0 + y + np.cos(t) * r, np.sin(t) * r) for x, r, y, t in ((x0, r0, y0, a), (x0, r0, y0, b), (x1, r1, y1, b), (x1, r1, y1, a))]
            g.quad("canvas", *p, col=c)
            g.quad("canvas", *p[::-1], col=tuple(np.array(c[:3]) * 0.6) + (1,))
    return g


def _wheel(g, x, z, r=0.42, w=0.28):
    k = Geo(1)
    k.lathe(PAINT, [(0.0, -w / 2), (r * 0.5, -w / 2), (r * 0.9, -w / 2), (r, -w * 0.3), (r, w * 0.3), (r * 0.9, w / 2), (r * 0.5, w / 2), (0.0, w / 2)], 14, (0, 0, 0), BLACK, False)
    k.lathe(PAINT, [(0.0, -w * 0.56), (r * 0.5, -w * 0.52)], 10, (0, 0, 0), STEEL)
    k.lathe(PAINT, [(r * 0.5, w * 0.52), (0.0, w * 0.56)], 10, (0, 0, 0), STEEL)
    g.add(k, (x, r, z), rot((0, 0, 1), np.pi / 2))


def _cab(g, z, colour, wide=2.2):
    """Forward-control lorry cab facing -Z, front at z."""
    g.box(PAINT, (0, 1.05, z + 0.85), (wide, 0.9, 1.7), None, colour)
    g.box(PAINT, (0, 1.95, z + 0.95), (wide - 0.1, 0.95, 1.5), None, colour)
    g.box(PAINT, (0, 2.46, z + 0.95), (wide, 0.09, 1.6), None, lin(200, 190, 176))
    g.box(GLASS, (0, 1.98, z + 0.18), (wide - 0.3, 0.7, 0.06), None, (0.5, 0.5, 0.52, 1))
    for s in (-1, 1):
        g.box(GLASS, (s * (wide / 2 - 0.04), 1.98, z + 0.85), (0.06, 0.62, 0.9), None, (0.5, 0.5, 0.52, 1))
        g.box(GLASS, (s * 0.75, 0.95, z - 0.02), (0.28, 0.2, 0.05), None, (1.9, 1.8, 1.6, 1))
    g.box(RUST, (0, 0.62, z), (wide, 0.2, 0.16))


def bowser():
    """Fuel lorry, flat tyres. Faces -Z, 7.6 m."""
    g = Geo(10)
    _cab(g, -3.8, YELLOW)
    g.box(PAINT, (0, 0.75, 0.6), (1.0, 0.22, 6.2), None, BLACK)
    t = Geo(11)
    t.lathe(PAINT, [(0.0, -2.5), (0.7, -2.45), (1.05, -2.25), (1.05, 2.25), (0.7, 2.45), (0.0, 2.5)], 20, (0, 0, 0), PALE)
    for y in (-1.5, 0.0, 1.5):
        t.lathe(PAINT, [(1.05, y - 0.04), (1.08, y - 0.04), (1.08, y + 0.04), (1.05, y + 0.04)], 20, (0, 0, 0), RED, False)
    g.add(t, (0, 1.95, 1.1), rot((1, 0, 0), np.pi / 2))
    g.box(PAINT, (0, 3.03, 1.1), (0.6, 0.06, 4.2), None, STEEL)
    for z in (-2.7, 1.6, 2.7):
        for x in (-0.95, 0.95):
            _wheel(g, x, z)
    return g


def stairs():
    """Boarding steps on a lorry bed, rising toward -Z to 3.4 m."""
    g = Geo(12)
    _cab(g, -3.2, lin(196, 188, 174), 2.0)
    g.box(PAINT, (0, 0.75, 0.3), (1.9, 0.2, 6.2), None, STEEL)
    n = 13
    for k in range(n):
        f = k / n
        g.box(PAINT, (0, 0.95 + f * 2.6, 3.2 - f * 4.6), (1.5, 0.05, 0.36), None, STEEL)
    for s in (-0.8, 0.8):
        a, b = v3(s, 0.85, 3.3), v3(s, 3.45, -1.4)
        g.tube(PAINT, [a, b, b + v3(0, 0, -1.3)], 0.07, 5, BLUE, False)
        g.tube(PAINT, [a + UP, b + UP, b + v3(0, 1.0, -1.3)], 0.035, 5, YELLOW, False)
        for f in np.linspace(0, 1, 6):
            p = a + (b - a) * f
            g.tube(PAINT, [p, p + UP], 0.025, 4, YELLOW, False)
        g.tube(PAINT, [v3(s, 0.8, -1.2), b], 0.05, 5, STEEL, False)
    g.box(PAINT, (0, 3.5, -2.05), (1.7, 0.08, 1.3), None, STEEL)
    for z in (-2.2, 2.0):
        for x in (-0.85, 0.85):
            _wheel(g, x, z, 0.38)
    return g


def trolley():
    """Baggage trolley, origin at its middle on the ground, 2.6 by 1.4 m."""
    g = Geo(13)
    g.box(PAINT, (0, 0.42, 0), (1.4, 0.09, 2.6), None, YELLOW)
    for z in (-1.26, 1.26):
        for x in (-0.66, 0.66):
            g.tube(PAINT, [(x, 0.45, z), (x, 1.35, z)], 0.03, 5, STEEL, False)
        for y in (0.8, 1.35):
            g.tube(PAINT, [(-0.66, y, z), (0.66, y, z)], 0.03, 5, STEEL, False)
    g.tube(PAINT, [(0, 0.4, -1.3), (0, 0.35, -2.0)], 0.04, 5, STEEL)
    r = np.random.default_rng(3)
    for k, c in enumerate((RED, BLUE, lin(150, 118, 74), lin(84, 70, 58), lin(120, 124, 96))):
        g.box("cloth", (r.uniform(-0.25, 0.25), 0.6 + 0.26 * (k // 3), -0.8 + (k % 3) * 0.75), (0.75, 0.25, 0.5), rot(UP, r.normal(0, 0.25)), c)
    for z in (-0.85, 0.85):
        for x in (-0.55, 0.55):
            _wheel(g, x, z, 0.2, 0.12)
    return g


def hulk():
    """A stripped two-seater with a bent propeller and one wing down. Faces -Z."""
    g = Geo(14)
    from air_liner import slab
    white, red = lin(222, 214, 200), lin(170, 58, 40)
    rows = [(0.0, -2.9, 1.15), (0.42, -2.8, 1.15), (0.55, -2.2, 1.18), (0.62, -1.0, 1.25), (0.6, 0.6, 1.3), (0.4, 2.2, 1.3), (0.14, 4.1, 1.42), (0.0, 4.2, 1.42)]
    n = 14
    for (r0, z0, y0), (r1, z1, y1) in zip(rows, rows[1:]):
        for k in range(n):
            a, b = k / n * 2 * np.pi, (k + 1) / n * 2 * np.pi
            p = [v3(np.sin(t) * r, y + np.cos(t) * r * 1.1, z) for t, r, y, z in ((a, r0, y0, z0), (b, r0, y0, z0), (b, r1, y1, z1), (a, r1, y1, z1))]
            g.quad(PAINT, *p, col=red if 0.25 < (k % 7) / 7 < 0.5 else white)
    g.box(GLASS, (0, 2.0, -0.35), (0.98, 0.5, 1.5), rot((1, 0, 0), -0.08), (0.5, 0.5, 0.52, 1))
    g.box(PAINT, (0, 2.3, -0.2), (1.1, 0.08, 1.4), None, white)
    slab(g, (v3(0.4, 2.3, -0.9), v3(0.4, 2.3, 0.6)), (v3(5.2, 2.5, -0.8), v3(5.2, 2.5, 0.5)), 0.22, 0.16, (white, lin(170, 162, 150)))
    slab(g, (v3(-0.4, 2.3, -0.9), v3(-0.4, 2.3, 0.6)), (v3(-5.0, 0.5, -0.5), v3(-5.0, 0.5, 0.8)), 0.22, 0.16, (white, lin(170, 162, 150)))
    slab(g, (v3(0, 1.5, 3.2), v3(0, 1.5, 4.3)), (v3(0, 2.9, 3.8), v3(0, 2.9, 4.5)), 0.12, 0.08, (red, red))
    for s in (-1, 1):
        slab(g, (v3(s * 0.1, 1.45, 3.3), v3(s * 0.1, 1.45, 4.2)), (v3(s * 1.6, 1.5, 3.5), v3(s * 1.6, 1.5, 4.2)), 0.1, 0.07, (white, white))
        g.tube(PAINT, [(s * 0.4, 0.9, -0.6), (s * 1.0, 0.3, -0.5)], 0.05, 5, STEEL, False)
        _wheel(g, s * 1.05, -0.5, 0.26, 0.14)
    _wheel(g, 0, -2.2, 0.22, 0.12)
    for a, bend in ((0.5, 0.0), (0.5 + np.pi, 0.5)):
        d = v3(np.sin(a), np.cos(a), 0)
        g.tube(PAINT, [v3(0, 1.15, -2.95), v3(0, 1.15, -2.95) + d * 0.6, v3(0, 1.15, -2.95 + bend) + d * 1.0], 0.05, 5, BLACK)
    return g


def fence():
    """Perimeter fence, 6 m: posts, two rails and a mesh of wires with a barbed top."""
    g = Geo(15)
    c = lin(140, 128, 114)
    for x in (-3.0, 0.0):
        g.tube(CONCRETE, [(x, 0, 0), (x, 2.1, 0), (x, 2.5, 0.3)], 0.06, 5, PALE, False)
    for y in (0.15, 0.6, 1.05, 1.5, 2.0):
        g.tube(PAINT, [(-3, y, 0), (0, y - 0.03, 0), (3, y, 0)], 0.012, 3, c, False)
    for y, z in ((2.2, 0.1), (2.35, 0.2), (2.5, 0.3)):
        g.tube(PAINT, [(-3, y, z), (0, y, z), (3, y, z)], 0.012, 3, c, False)
    for x in np.arange(-2.8, 3.0, 0.4):
        g.tube(PAINT, [(x, 0.1, 0), (x, 2.0, 0)], 0.009, 3, c, False)
    return g


def _arrow(x, s):
    return [(x - 0.5 * s, -0.1), (x + 0.05 * s, -0.1), (x + 0.05 * s, -0.34), (x + 0.55 * s, 0.0), (x + 0.05 * s, 0.34), (x + 0.05 * s, 0.1), (x - 0.5 * s, 0.1)][::1 if s > 0 else -1]


town_props.ICONS.update({
    # Bed, plane shape and case: what an airport points at, in our own plain shapes.
    "sign_plane": (lin(196, 140, 34), [[(-0.08, 0.6), (0.08, 0.6), (0.1, 0.16), (0.7, -0.14), (0.7, -0.28), (0.1, -0.1), (0.07, -0.42), (0.26, -0.56),
                                        (0.26, -0.64), (-0.26, -0.64), (-0.26, -0.56), (-0.07, -0.42), (-0.1, -0.1), (-0.7, -0.28), (-0.7, -0.14), (-0.1, 0.16)][::-1]]),
    "sign_case": (lin(44, 78, 112), [[(-0.6, -0.45), (0.6, -0.45), (0.6, 0.22), (-0.6, 0.22)], [(-0.24, 0.26), (0.24, 0.26), (0.24, 0.48), (-0.24, 0.48)]]),
    "sign_arrow": (lin(150, 52, 38), [_arrow(0.0, 1)]),
})


def make():
    return {
        "terminal": {"terminal": terminal(), "pier": pier()},
        "hangars": {"hangar_a": hangar(16, 1.6, lin(188, 164, 146)), "hangar_b": hangar(17, 0.2, lin(176, 146, 130))},
        "yard": {"lamp": lamp(), "approach": approach(), "windsock": windsock(), "bowser": bowser(), "stairs": stairs(),
                 "hulk": hulk(), "fence": fence()},
        "drops": {"sign_plane": town_props.sign("sign_plane"), "sign_case": town_props.sign("sign_case"),
                  "sign_arrow": town_props.sign("sign_arrow"), "sign_post": town_props.sign_post(),
                  "drum": town_props.barrel(RED), "trolley": trolley()},
    }
