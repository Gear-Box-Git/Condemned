"""The dockside crane over the right bend: two leg frames, two girders, a trolley and the
propeller it was lifting. Origin on the ground under the middle of the span; the girders run
along Z. maps/breakers_beach/dock_crane.gd repeats these numbers."""
import numpy as np
from geo import Geo, UP, WHITE, lin, rot, unit, v3

PAINT = "painted_metal"
RUST = "ship_rust"
YELLOW = lin(226, 158, 38)
RED = lin(178, 44, 32)
DARK = lin(52, 50, 48)
BRONZE = lin(168, 124, 58)
HALF_X = 8.0
HIGH = 20.0
GIRDER = 59.0


def lattice(g, a, b, wa, wb, n, chord=0.11, web=0.055, up=UP, bow=None, col=YELLOW):
    """Four chords with zigzag webs from a to b; wa and wb are (half width, half depth)."""
    a, b = v3(*a), v3(*b)
    d = unit(b - a)
    s = unit(np.cross(d, up))
    u = np.cross(s, d)

    def node(k, sx, sy):
        t = k / n
        w = np.array(wa) * (1 - t) + np.array(wb) * t
        off = v3(0, 0, 0) if bow is None else bow(t)
        return a + (b - a) * t + s * sx * w[0] + u * sy * w[1] + off
    corner = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    r = g.r
    for sx, sy in corner:
        g.tube(PAINT, [node(k, sx, sy) for k in range(n + 1)], chord, 5, col, False)
    for f in range(4):
        p, q = corner[f], corner[(f + 1) % 4]
        for k in range(n):
            c = tuple(np.array(col[:3]) * r.uniform(0.75, 1.05)) + (r.uniform(0.7, 1.0),)
            e, h = (p, q) if (k + f) % 2 else (q, p)
            g.tube(PAINT, [node(k, *e), node(k + 1, *h)], web, 4, c, False)
            if k % 2 == 0:
                g.tube(PAINT, [node(k, *p), node(k, *q)], web, 4, c, False)
    g.tube(PAINT, [node(n, *corner[0]), node(n, *corner[1]), node(n, *corner[2]), node(n, *corner[3]), node(n, *corner[0])], web, 4, col, False)


def foot(g, x):
    g.box(RUST, (x, 0.12, 0), (2.4, 0.4, 2.4))
    g.box(PAINT, (x, 0.55, 0), (1.5, 0.7, 1.5), None, DARK)


def frame(broken=False):
    """Two legs side by side with ties between them. Origin on the ground between the feet."""
    g = Geo(41)
    for s in (-1, 1):
        x = s * HALF_X
        lattice(g, (x + s * 0.8, 0.6, 0), (x, HIGH - 1.0, 0), (0.85, 0.85), (0.6, 0.6), 13)
        foot(g, x + s * 0.8)
    lattice(g, (-HALF_X, 9.5, 0), (HALF_X, 9.5, 0), (0.45, 0.45), (0.45, 0.45), 10, 0.08, 0.045)
    if not broken:
        lattice(g, (-HALF_X, HIGH - 1.4, 0), (HALF_X, HIGH - 1.4, 0), (0.5, 0.5), (0.5, 0.5), 10, 0.09, 0.045)
        for s in (-1, 1):
            g.tube(PAINT, [(s * HALF_X, 10.0, 0), (0, HIGH - 1.6, 0)], 0.09, 5, YELLOW, False)
    return g


def leg_bent():
    """One leg off its foot, folded at a third of its height. Lies along +X from the origin."""
    g = Geo(42)

    def bow(t):
        return v3(0, 0.9 * max(0, 1 - abs(t - 0.36) / 0.3), 0.7 * np.sin(t * 3.0))
    lattice(g, (0, 0, 0), (18.6, 0, 0), (0.85, 0.8), (0.6, 0.55), 13, bow=bow)
    return g


def girder(bent=False):
    """Origin at the hinge over the sea-side legs, running along +Z."""
    g = Geo(43)

    def bow(t):
        if not bent:
            return v3(0, -0.12 * np.sin(np.pi * t), 0)
        k = max(0.0, (t - 0.62) / 0.38)
        return v3(0.7 * np.sin(np.pi * t), 1.0 * np.sin(np.pi * t) + 0.5 * k * k, 0)
    lattice(g, (0, 0, -4.0), (0, 0, GIRDER - 4.0), (0.6, 1.0), (0.6, 1.0), 30, 0.12, 0.06, bow=bow)
    if not bent:
        g.box(RUST, (0, 1.1, GIRDER / 2 - 4), (0.16, 0.14, GIRDER))
        # Walkway with a rail on the outside.
        for z in np.arange(-3, GIRDER - 5, 3.0):
            g.tube(PAINT, [(0.75, 1.0, z), (1.35, 1.0, z), (1.35, 2.0, z)], 0.03, 4, YELLOW, False)
        for y in (1.5, 2.0):
            g.tube(PAINT, [(1.35, y, -3), (1.35, y, GIRDER - 6)], 0.028, 4, YELLOW, False)
        g.box(RUST, (1.0, 1.0, GIRDER / 2 - 4.5), (0.6, 0.04, GIRDER - 3))
    return g


def tie():
    g = Geo(44)
    lattice(g, (-HALF_X, 0, 0), (HALF_X, 0, 0), (0.5, 0.7), (0.5, 0.7), 9, 0.09, 0.045)
    return g


def trolley():
    """Red machinery house on a beam that rolls along both girders. Origin at rail height."""
    g = Geo(45)
    for z in (-1.3, 1.3):
        g.box(PAINT, (0, 0.55, z), (2 * HALF_X + 1.2, 0.7, 0.3), None, YELLOW)
        for s in (-1, 1):
            c = Geo(1)
            c.lathe(RUST, [(0, -0.14), (0.38, -0.14), (0.38, 0.14), (0, 0.14)], 12, smooth=False)
            g.add(c, (s * HALF_X, 0.36, z), rot((0, 0, 1), np.pi / 2))
    for i in range(8):
        for z in (-1.56, 1.56):
            g.box(PAINT, (-4.4 + i * 1.26, 2.35, z), (0.12, 2.9, 0.1), None, RED)
    g.box(PAINT, (0, 2.35, 0), (10.0, 2.9, 3.05), None, RED)
    g.box(RUST, (0, 3.86, 0), (10.3, 0.14, 3.4), None, lin(190, 90, 70))
    for x in (-3.4, 0.2, 3.6):
        g.box("glass_dark", (x, 2.7, 1.54), (1.2, 0.9, 0.06))
        g.box("glass_dark", (x, 2.7, -1.54), (1.2, 0.9, 0.06))
    g.box(PAINT, (5.02, 1.9, 0.3), (0.06, 1.9, 0.9), None, DARK)
    c = Geo(2)
    c.lathe(RUST, [(0.0, -1.1), (0.7, -1.1), (0.7, -1.0), (0.45, -0.95), (0.45, 0.95), (0.7, 1.0), (0.7, 1.1), (0, 1.1)], 14, smooth=False)
    g.add(c, (0, 0.2, 0), rot((0, 0, 1), np.pi / 2))
    return g


def propeller():
    """Four-bladed ship's propeller, 5.4 m across, shaft along Z, origin at the hub."""
    g = Geo(46)
    hub = Geo(1)
    hub.lathe(PAINT, [(0.0, -0.75), (0.42, -0.75), (0.52, -0.3), (0.5, 0.35), (0.34, 0.75), (0.0, 0.98)], 18, col=BRONZE)
    g.add(hub, turn=rot((1, 0, 0), np.pi / 2))
    rows, cols = 9, 6
    for b in range(4):
        t = rot((0, 0, 1), b * np.pi / 2)
        grid = []
        for i in range(rows + 1):
            f = i / rows
            r = 0.42 + 2.28 * f
            chord = 1.75 * np.sin(np.pi * np.clip(0.16 + 0.80 * f, 0, 1)) ** 0.75 + 0.05
            pitch = np.arctan2(1.05, r + 0.25)
            line = []
            for j in range(cols + 1):
                c = (j / cols - 0.5) * chord + 0.22 * f * f
                line.append(t @ v3(c * np.cos(pitch), np.sqrt(max(r * r - (c * np.cos(pitch)) ** 2, 0.01)), c * np.sin(pitch) - 0.16 * f))
            grid.append(line)
        for i in range(rows):
            for j in range(cols):
                q = [grid[i][j], grid[i][j + 1], grid[i + 1][j + 1], grid[i + 1][j]]
                shade = tuple(np.array(BRONZE[:3]) * g.r.uniform(0.85, 1.1)) + (0.9,)
                uv = [(j * 0.25, -i * 0.25), (j * 0.25 + 0.25, -i * 0.25), (j * 0.25 + 0.25, -i * 0.25 - 0.25), (j * 0.25, -i * 0.25 - 0.25)]
                g.quad(PAINT, *q, uv=uv, col=shade)
                off = t @ v3(0, 0, -0.09)
                g.quad(PAINT, *[p + off for p in q[::-1]], uv=uv, col=shade)
        rim = [p[0] for p in grid] + grid[-1][1:] + [p[-1] for p in grid[::-1]][1:]
        g.tube(PAINT, [p + t @ v3(0, 0, -0.045) for p in rim], 0.065, 5, BRONZE, False)
    return g


def hook():
    """Hook block and the sling round the hub. Origin at the hub it holds."""
    g = Geo(47)
    g.box(PAINT, (0, 4.6, 0), (0.7, 1.0, 0.5), None, YELLOW)
    g.box(PAINT, (0, 4.6, 0), (0.72, 0.2, 0.52), None, DARK)
    for s in (-1, 1):
        g.tube(RUST, [(0, 4.1, 0), (s * 0.4, 2.0, 0.2), (s * 0.55, 0.2, 0.1)], 0.05, 5, DARK, False)
    return g


def make():
    cable = Geo(48)
    cable.tube(PAINT, [(0, 0, 0), (0, 1, 0)], 0.045, 5, lin(40, 38, 38), False)
    return {"frame": frame(), "frame_broken": frame(True), "leg_bent": leg_bent(), "girder": girder(), "girder_bent": girder(True),
            "tie": tie(), "trolley": trolley(), "propeller": propeller(), "hook": hook(), "cable": cable}
