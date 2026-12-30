"""An abandoned airliner, invented, no airline: the parts it snaps into and what they look
like afterwards. Origin on the ground under the middle, nose toward -Z, fuselage axis 4.5 m up."""
import numpy as np
from geo import Geo, UP, WHITE, lin, rot, unit, v3
from air_kit import BLACK, GLASS, PAINT, RUST, STEEL, Tube, ragged, sheet

AXIS = 4.5
R = 2.85
NOSE, TAIL = -23.0, 23.0
CELL = 0.5
# The tunnel's axis over the road and how far it has sagged; the ramp's length and height.
TUNNEL_Y, SQUASH = 1.75, 0.03
RAMP, RISE = 14.6, 1.75
ROWS = int((TAIL - NOSE) / CELL)
COLS = 44
# Where it breaks: the part that becomes the tunnel lies between the last two.
BREAK_A, BREAK_B = -8.0, 11.0
SKIN = lin(232, 226, 214)
BLUE = lin(48, 98, 128)
GREY = lin(172, 170, 164)
LINING = lin(196, 176, 140)
RIB = lin(150, 138, 104)
SEAT = lin(66, 104, 116)
PROFILE = [(-23.0, 0.18, -0.85), (-22.6, 0.85, -0.78), (-21.8, 1.5, -0.6), (-20.6, 2.1, -0.36), (-19.0, 2.55, -0.14), (-17.0, 2.8, -0.03),
           (-15.5, R, 0.0), (10.5, R, 0.0), (14.0, 2.45, 0.32), (18.0, 1.6, 0.95), (21.5, 0.75, 1.5), (23.0, 0.32, 1.75)]


def ring(z):
    zs = [p[0] for p in PROFILE]
    return np.interp(z, zs, [p[1] for p in PROFILE]), np.interp(z, zs, [p[2] for p in PROFILE])


def body(centre=AXIS, squash=0.0):
    def at(row, a, inner):
        z = NOSE + row * CELL
        r, y = ring(z)
        r = max(r - (0.13 if inner else 0.0), 0.02)
        s, c = np.sin(a), np.cos(a)
        return v3(s * r * (1 + squash * 0.4), centre + y + c * r * (1 - squash), z), (z, a * R)
    return at


def look(i, j):
    z = NOSE + (i + 0.5) * CELL
    deg = abs((j + 0.5) / COLS * 360.0 - 360.0 * (j >= COLS / 2))
    clean = 1.0 if i % 6 else 0.82  # a dirty seam at every sixth frame
    if -21.6 < z < -20.4 and 22 < deg < 74 and not 44 < deg < 49:
        return GLASS, (0.5, 0.5, 0.52, 1)
    if 90 < deg < 116:
        return PAINT, tuple(BLUE[:3]) + (clean,)
    if deg > 130:
        return PAINT, tuple(GREY[:3]) + (clean * 0.85,)
    return PAINT, tuple(SKIN[:3]) + (clean,)


def on_skin(z, deg, out=0.0):
    r, y = ring(z)
    a = np.radians(deg)
    return v3(np.sin(a) * (r + out), y + np.cos(a) * (r + out), z)


def windows(g, z0, z1, centre=AXIS, inside=False):
    for z in np.arange(-15.5, 11.5, 0.95):
        if not z0 + 0.5 < z < z1 - 0.5:
            continue
        for s in (-1, 1):
            deg = s * 76.0
            t = rot((0, 0, 1), -np.radians(deg) + np.pi / 2 * s)
            g.box(GLASS, on_skin(z, deg, 0.0) + UP * centre, (0.06, 0.44, 0.3), t, (0.45, 0.45, 0.48, 1))
            if inside:
                # The low sun comes through the far side.
                g.box(PAINT, on_skin(z, deg, -0.15) + UP * centre, (0.03, 0.46, 0.32), t, (2.6, 1.9, 1.2, 1) if s > 0 else (1.2, 1.1, 1.0, 1))


def door(g, z, s, centre=AXIS):
    for dz, dy0, dy1 in ((-0.5, 58, 100), (0.5, 58, 100)):
        for d in np.arange(dy0, dy1, 6):
            p = on_skin(z + dz, s * (d + 3), 0.012) + UP * centre
            g.box(PAINT, p, (0.03, 0.3, 0.035), rot((0, 0, 1), -np.radians(s * (d + 3)) + np.pi / 2 * s), (0.12, 0.11, 0.11, 1))
    for d in (58, 100):
        p = on_skin(z, s * d, 0.012) + UP * centre
        g.box(PAINT, p, (0.03, 0.035, 1.0), rot((0, 0, 1), -np.radians(s * d) + np.pi / 2 * s), (0.12, 0.11, 0.11, 1))


def ribs(g, z0, z1, arc, centre, squash):
    """Frames and stringers seen from inside. `arc` is degrees each side of the top."""
    at = body(centre, squash)

    def p(z, deg, lift):
        q, _ = at((z - NOSE) / CELL, np.radians(deg), True)
        mid = v3(0, centre, z)
        return q + unit(mid - q) * lift

    n = 26
    for z in np.arange(z0, z1 + 0.1, 1.0):
        degs = np.linspace(-arc, arc, n + 1)
        for a, b in zip(degs, degs[1:]):
            q = [p(z - 0.05, a, 0.0), p(z - 0.05, b, 0.0), p(z - 0.05, b, 0.16), p(z - 0.05, a, 0.16)]
            k = [w + v3(0, 0, 0.1) for w in q]
            g.quad(PAINT, *q, col=RIB)
            g.quad(PAINT, *k[::-1], col=RIB)
            g.quad(PAINT, q[3], q[2], k[2], k[3], col=RIB)
    for deg in np.linspace(-arc + 6, arc - 6, 13):
        g.tube(PAINT, [p(z, deg, 0.03) for z in np.linspace(z0 + 0.2, z1 - 0.2, 5)], 0.035, 4, LINING, False)


# Wings and tail


def slab(g, root, tip, thick0, thick1, cols, mat=PAINT):
    """A tapering aerofoil between two chords, each (leading, trailing) as points. `cols` is
    top, bottom and trailing-edge colour."""
    prof = [(0.0, 0.0), (0.05, 0.36), (0.2, 0.5), (0.45, 0.48), (0.75, 0.25), (1.0, 0.03)]
    rows = 10
    pts = {}
    for i in range(rows + 1):
        f = i / rows
        lead, trail = root[0] + (tip[0] - root[0]) * f, root[1] + (tip[1] - root[1]) * f
        span = unit(tip[0] - root[0])
        up = unit(np.cross(trail - lead, span))
        if up[1] + up[0] * 1e-3 < 0:
            up = -up
        th = thick0 + (thick1 - thick0) * f
        for k, (x, y) in enumerate(prof):
            pts[i, k, 0] = lead + (trail - lead) * x + up * y * th
            pts[i, k, 1] = lead + (trail - lead) * x - up * y * th
    mid = (root[0] + root[1] + tip[0] + tip[1]) / 4

    def face(a, b, c, d, col, uv=None):
        q = [a, b, c, d]
        f = np.cross(c - a, d - b)
        if f.dot((a + b + c + d) / 4 - mid - unit(tip[0] - root[0]) * ((a + c) / 2 - mid).dot(unit(tip[0] - root[0]))) < 0:
            q = q[::-1]
        g.quad(mat, *q, col=col)

    for side in (0, 1):
        for i in range(rows):
            for k in range(len(prof) - 1):
                c = cols[side]
                if side == 0 and k == 4:
                    c = tuple(np.array(c[:3]) * 0.82) + (0.9,)  # flaps
                if k == 0:
                    c = STEEL
                face(pts[i, k, side], pts[i + 1, k, side], pts[i + 1, k + 1, side], pts[i, k + 1, side], c)
    for i in (0, rows):
        for k in range(len(prof) - 1):
            a, b, c, d = pts[i, k, 0], pts[i, k + 1, 0], pts[i, k + 1, 1], pts[i, k, 1]
            out = root[0] - tip[0] if i == 0 else tip[0] - root[0]
            q = [a, b, c, d]
            if np.cross(c - a, d - b).dot(out) < 0:
                q = q[::-1]
            g.quad(mat, *q, col=(0.10, 0.09, 0.08, 1) if i == 0 else BLUE)
    return pts


WING_ROOT = (v3(2.2, 2.85, -6.2), v3(2.2, 2.75, 1.2))
WING_TIP = (v3(17.0, 4.2, 1.4), v3(17.0, 4.15, 4.0))


def wing(s):
    m = v3(s, 1, 1)
    g = Geo(21)
    slab(g, [p * m for p in WING_ROOT], [p * m for p in WING_TIP], 0.95, 0.24, (SKIN, GREY))
    a, b = WING_TIP[0] * m, WING_TIP[1] * m
    slab(g, [a + v3(0, 0.05, 0.5), b], [a + v3(s * 0.7, 1.7, 2.0), b + v3(s * 0.7, 1.7, 0.4)], 0.16, 0.08, (BLUE, BLUE))
    pod = Geo(22)
    pod.lathe(PAINT, [(0.0, -1.3), (0.15, -1.0), (0.2, -0.3), (0.1, 0.5), (0.0, 0.7)], 8, (0, 0, 0), GREY)
    for x in (5.0, 8.4, 11.8):
        f = (x - 2.2) / 14.8
        t = (WING_ROOT[1] + (WING_TIP[1] - WING_ROOT[1]) * f) * m
        g.add(pod, t + v3(0, -0.12, -0.2), rot((1, 0, 0), np.pi / 2))
    return g


def ramp():
    """The left wing after it has landed, laid out for the road: tip at z = 0, torn root at
    z = -14.6, top rising from the ground to RISE. The map drives cars over exactly this top."""
    g = Geo(23)
    n = 16
    r = np.random.default_rng(6)

    def edge(z):
        f = -z / RAMP
        return -(1.35 + 2.15 * f), 1.35 + 2.15 * f

    def top(x, z):
        return ramp_top(x, z)

    rows = [-RAMP * k / n for k in range(n + 1)]
    fr = [0.0, 0.08, 0.3, 0.55, 0.8, 1.0]
    P = {}
    for i, z in enumerate(rows):
        x0, x1 = edge(z)
        for k, f in enumerate(fr):
            x = x0 + (x1 - x0) * f
            zz = z + (r.uniform(-0.5, 0.25) if i == n else 0.0)
            P[i, k] = v3(x, top(x, zz), zz)
    for i in range(n):
        for k in range(len(fr) - 1):
            c = STEEL if k == 0 else (tuple(np.array(SKIN[:3]) * 0.82) + (0.9,) if k == 4 else SKIN)
            a, b, c1, d = P[i, k], P[i, k + 1], P[i + 1, k + 1], P[i + 1, k]
            g.quad(PAINT, a, b, c1, d, uv=[(p[2], p[0]) for p in (a, b, c1, d)], col=c)
        for k, s in ((0, -1), (len(fr) - 1, 1)):  # thickness, then the dark under it
            a, b = P[i, k], P[i + 1, k]
            lo = lambda p: v3(p[0] - s * 0.12, max(p[1] - 0.45, -0.03), p[2])
            q = [a, b, lo(b), lo(a)]
            g.quad(PAINT, *(q if s < 0 else q[::-1])[::-1], col=STEEL if s < 0 else GREY)
            g.quad(PAINT, *(q if s < 0 else q[::-1]), col=(0.1, 0.1, 0.1, 1))
    # Torn root: spars, broken ribs, hoses, and the box it is propped on.
    x0, x1 = edge(-RAMP)
    for k in range(9):
        x = x0 + (x1 - x0) * (k + 0.5) / 9
        h = top(x, -RAMP)
        g.box(PAINT, (x, h / 2 - 0.05, -RAMP + 0.35), (0.08, h - 0.1, 0.5), rot((0, 1, 0), r.normal(0, 0.3)), RIB)
        if k % 2:
            g.tube(RUST, [v3(x, h - 0.2, -RAMP + 0.1), v3(x + r.normal(0, 0.2), h - 0.4, -RAMP - 0.5), v3(x + r.normal(0, 0.4), 0.2, -RAMP - 0.8)], 0.04, 5, WHITE, False)
    for x in (x0 + 0.9, 0.0, x1 - 0.9):
        g.box(RUST, (x, 0.75, -RAMP + 1.2), (0.3, 1.5, 1.2))
    g.box(PAINT, (0, 0.55, -RAMP + 1.5), (x1 - x0 - 0.6, 1.1, 0.5), None, BLACK)
    for z in (-3.2, -6.4, -9.6, -12.4):  # skin joints
        a, b = edge(z)
        for k in range(6):
            u0, u1 = a + (b - a) * k / 6, a + (b - a) * (k + 1) / 6
            p, q = v3(u0, top(u0, z) + 0.006, z), v3(u1, top(u1, z) + 0.006, z)
            g.quad(PAINT, p + v3(0, 0, 0.03), q + v3(0, 0, 0.03), q - v3(0, 0, 0.03), p - v3(0, 0, 0.03), col=(0.16, 0.15, 0.14, 1))
    return g


def ramp_top(x, z):
    """Keep in step with Airliner.ramp_top()."""
    f = np.clip(-z / RAMP, 0, 1.1)
    return 0.03 + RISE * f ** 1.15 + 0.14 * np.sin(np.clip(x / 3.5, -1, 1) * np.pi / 2 + np.pi / 2) * min(f * 3, 1)


def engine():
    """Nacelle about its own axis (Z), intake toward -Z. Radius 1.3."""
    g = Geo(24)
    t = rot((1, 0, 0), np.pi / 2)
    n = Geo(25)
    # Turned about Y, then laid down: +Y becomes +Z.
    n.lathe(PAINT, [(1.12, -2.3), (1.24, -2.36), (1.3, -2.2), (1.32, -1.2), (1.28, 0.4), (1.08, 1.7), (0.98, 1.95)], 22, (0, 0, 0), BLUE)
    n.lathe(PAINT, [(1.255, -2.35), (1.315, -2.2), (1.33, -1.95)], 22, (0, 0, 0), STEEL)
    n.lathe(PAINT, [(0.98, 1.95), (0.9, 1.9), (1.05, -1.4), (1.12, -2.3)], 22, (0, 0, 0), (0.05, 0.05, 0.05, 1))
    n.lathe(PAINT, [(1.05, -1.4), (0.0, -1.4)], 22, (0, 0, 0), (0.09, 0.09, 0.09, 1), False)
    n.lathe(PAINT, [(0.0, -1.95), (0.16, -1.85), (0.3, -1.5), (0.3, -1.38)], 12, (0, 0, 0), STEEL)
    n.lathe(PAINT, [(0.62, 1.9), (0.5, 2.6), (0.12, 3.0), (0.0, 3.0)], 14, (0, 0, 0), lin(120, 104, 88))
    for k in range(18):
        a = k / 18 * 2 * np.pi
        d, s = v3(np.sin(a), 0, np.cos(a)), v3(np.cos(a), 0, -np.sin(a))
        p = [d * 0.28 - s * 0.05 + UP * -1.62, d * 1.04 - s * 0.16 + UP * -1.7, d * 1.04 + s * 0.12 + UP * -1.45, d * 0.28 + s * 0.05 + UP * -1.45]
        n.quad(PAINT, *p, col=lin(120, 118, 114))
        n.quad(PAINT, *p[::-1], col=lin(70, 68, 66))
    g.add(n, (0, 0, 0), t)
    return g


def gear(x, z, wheels, top):
    g = Geo(26)
    g.tube(PAINT, [(x, top, z), (x, 0.55, z)], 0.13, 8, STEEL)
    g.tube(PAINT, [(x, top - 0.2, z + 1.0), (x, 1.0, z)], 0.07, 6, STEEL)
    for dx in (-0.36, 0.36):
        for dz in wheels:
            w = Geo(27)
            w.lathe(PAINT, [(0.28, -0.17), (0.48, -0.18), (0.55, -0.1), (0.55, 0.1), (0.48, 0.18), (0.28, 0.17)], 16, (0, 0, 0), BLACK)
            w.lathe(PAINT, [(0.0, -0.06), (0.28, -0.12)], 12, (0, 0, 0), GREY)
            w.lathe(PAINT, [(0.28, 0.12), (0.0, 0.06)], 12, (0, 0, 0), GREY)
            g.add(w, (x + dx, 0.5, z + dz), rot((0, 0, 1), np.pi / 2))
    if len(wheels) > 1:
        g.box(PAINT, (x, 0.5, z), (0.2, 0.2, 1.4), None, STEEL)
    return g


def fin():
    g = Geo(28)
    slab(g, (v3(0, AXIS + 2.4, 12.4), v3(0, AXIS + 2.0, 20.6)), (v3(0, AXIS + 9.0, 19.4), v3(0, AXIS + 9.0, 23.0)), 0.5, 0.2, (BLUE, BLUE))
    return g


def tailplane(s):
    """Laid out round its own root, so it can lie flat on the grass."""
    g = Geo(28)
    slab(g, (v3(0, 0, -2.2), v3(0, 0, 2.2)), (v3(s * 6.3, 0.5, 1.6), v3(s * 6.3, 0.5, 3.6)), 0.34, 0.14, (SKIN, GREY))
    return g


def seats(n):
    """A row of n seats torn from its rails, facing -Z."""
    g = Geo(29)
    w = 0.5
    for k in range(n):
        x = (k - (n - 1) / 2) * w
        g.box("cloth", (x, 0.45, 0), (0.45, 0.13, 0.46), None, SEAT)
        g.box("cloth", (x, 0.86, 0.27), (0.44, 0.78, 0.12), rot((1, 0, 0), 0.16), SEAT)
        g.box("cloth", (x, 1.2, 0.33), (0.36, 0.16, 0.13), rot((1, 0, 0), 0.16), lin(214, 206, 190))
    for x in np.arange(n + 1) * w - n * w / 2:
        g.box(PAINT, (x, 0.62, 0.02), (0.05, 0.05, 0.42), None, STEEL)
    for x in (-(n - 1) * w / 2, (n - 1) * w / 2):
        g.box(PAINT, (x, 0.2, 0), (0.04, 0.4, 0.4), None, STEEL)
    return g


def case(colour):
    g = Geo(30)
    g.box("cloth", (0, 0.13, 0), (0.46, 0.25, 0.68), None, colour)
    g.box(PAINT, (0, 0.13, 0.36), (0.2, 0.05, 0.05), None, BLACK)
    for z in (-0.18, 0.18):
        g.box("cloth", (0, 0.13, z), (0.47, 0.26, 0.03), None, lin(60, 48, 38))
    return g


def make():
    r = np.random.default_rng(14)
    end = lambda z, amp: int(round((z - NOSE) / CELL)) + ragged(r, COLS, amp, CELL)
    whole = Tube(ROWS, COLS, body(), 8, 0.34)
    whole.cut(["nose", "mid", "tail"], [end(BREAK_A, 0.8), end(BREAK_B, 0.9), ROWS])
    out = {}
    torn, dark = lin(190, 186, 176), tuple(np.array(LINING[:3]) * 0.5) + (0.75,)
    for part in ("nose", "mid", "tail"):
        g = Geo(41)
        whole.build(g, part, look, dark, torn)
        out[part] = g
    windows(out["nose"], -16.5, BREAK_A - 0.8)
    windows(out["mid"], BREAK_A + 0.6, BREAK_B)
    for s in (-1, 1):
        door(out["nose"], -17.4, s)
        door(out["tail"], 12.6, s)
    ribs(out["nose"], -11.0, -8.0, 170, AXIS, 0.0)
    ribs(out["tail"], 11.0, 13.0, 170, AXIS, 0.0)
    # Belly fairing between the wings.
    out["mid"].box(PAINT, (0, 1.95, -2.5), (4.2, 0.9, 7.4), None, GREY)
    out["tail"].add(fin())
    out["plane_l"], out["plane_r"] = tailplane(-1), tailplane(1)
    out["wing_l"] = wing(-1)
    out["wing_r"] = wing(1)
    out["engine"] = engine()
    pylon = Geo(33)
    pylon.box(PAINT, (0, 0, 0), (0.24, 1.0, 2.2), rot((1, 0, 0), -0.1), GREY)
    out["pylon"] = pylon
    out["gear_nose"] = gear(0, -17.5, (0,), 2.6)
    g = gear(-3.2, 0.2, (-0.6, 0.6), 2.9)
    g.add(gear(3.2, 0.2, (-0.6, 0.6), 2.9))
    out["gear_main"] = g
    # The tunnel: the same middle, sunk to the road, its belly gone.
    low = Tube(ROWS, COLS, body(TUNNEL_Y, SQUASH), 9, 0.4)
    low.own = whole.own.copy()
    for i, j in zip(*np.where(low.own == "mid")):
        deg = abs((j + 0.5) / COLS * 360.0 - 360.0 * (j >= COLS / 2))
        z = NOSE + (i + 0.5) * CELL
        # Torn back at the way in and the way out, roughly at road level along the sides.
        front = max(0.0, (z - (BREAK_B - 3.0)) / 3.0) + max(0.0, ((BREAK_A + 2.0) - z) / 2.0)
        if deg > 137 - 16 * front + 5 * np.sin(z * 1.9 + (j > COLS / 2)):
            low.own[i, j] = "gone"
    # A hole blown in the roof lets a shaft of light in.
    for i, j in zip(*np.where(low.own == "mid")):
        deg = (j + 0.5) / COLS * 360.0
        deg -= 360.0 * (deg > 180)
        z = NOSE + (i + 0.5) * CELL
        if np.hypot((deg - 24) / 17, (z - 3.5) / 1.5) + r.random() * 0.3 < 1:
            low.own[i, j] = "gone"
    g = Geo(42)
    low.build(g, "mid", look, tuple(LINING[:3]) + (0.9,), torn)
    ribs(g, BREAK_A + 1.0, BREAK_B - 0.6, 122, TUNNEL_Y, SQUASH)
    at = body(TUNNEL_Y, SQUASH)
    for z in np.arange(-15.5, 11.5, 0.95):
        if BREAK_A + 1.2 < z < BREAK_B - 1.0:
            for s in (-1, 1):
                for inside, col in ((False, (0.45, 0.45, 0.48, 1)), (True, (2.4, 1.8, 1.15, 1) if s > 0 else (1.2, 1.1, 1.0, 1))):
                    p, _ = at((z - NOSE) / CELL, np.radians(s * 76.0), inside)
                    t = rot((0, 0, 1), -np.radians(s * 76.0) + np.pi / 2 * s)
                    g.box(GLASS if not inside else PAINT, p, (0.06, 0.44, 0.3), t, col)
    # Cables and lining hanging from the roof, well above any car.
    for k in range(9):
        z, d = r.uniform(BREAK_A + 1.5, BREAK_B - 1.5), r.uniform(-50, 50)
        p, _ = at((z - NOSE) / CELL, np.radians(d), True)
        g.tube(PAINT, [p, p + v3(r.normal(0, 0.2), -0.5, r.normal(0, 0.3)), p + v3(r.normal(0, 0.3), -r.uniform(0.7, 1.0), r.normal(0, 0.5))], 0.02, 4, BLACK, False)
    out["tunnel"] = g
    out["ramp"] = ramp()
    out["seats_2"] = seats(2)
    out["seats_3"] = seats(3)
    out["case_a"] = case(lin(150, 58, 44))
    out["case_b"] = case(lin(66, 84, 104))
    out["case_c"] = case(lin(150, 118, 74))
    back = lin(120, 104, 74)
    out["skin_0"] = sheet(2.6, 1.7, 1, SKIN, back, 0.9)
    out["skin_1"] = sheet(1.8, 1.4, 2, BLUE, back, 0.7)
    out["skin_2"] = sheet(1.1, 0.8, 3, SKIN, back, 0.5, 4)
    out["skin_3"] = sheet(0.55, 0.4, 4, SKIN, back, 0.3, 3)
    out["skin_4"] = sheet(0.5, 0.36, 5, BLUE, back, 0.3, 3)
    # Floor beams and a bulkhead, for the heap beside the tunnel.
    f = Geo(46)
    for k in range(6):
        f.box(PAINT, (0, 0.1, -1.5 + k * 0.6), (3.4, 0.16, 0.08), rot(UP, r.normal(0, 0.05)), RIB)
    for x in (-1.2, 0.0, 1.2):
        f.box(PAINT, (x, 0.22, 0), (0.09, 0.08, 3.6), None, STEEL)
    f.box(PAINT, (0.5, 0.27, 0.3), (1.7, 0.03, 2.2), rot(UP, 0.08), lin(120, 112, 100))
    out["floor"] = f
    return out

