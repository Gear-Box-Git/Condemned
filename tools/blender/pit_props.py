"""Site gear, signs and small drops for the quarry. Signs show shapes, no words."""
import numpy as np

import pit_rocks
import town_props
from geo import Geo, UP, WHITE, lin, rot, unit, v3

PAINT = "painted_metal"
RED, AMBER, CREAM = lin(196, 46, 34), lin(226, 160, 36), lin(232, 224, 206)
STEEL, DARK = lin(142, 138, 132), lin(52, 50, 48)


def marker():
    """Road-edge post, white with a red head."""
    g = Geo(1)
    g.tube(PAINT, [(0, -0.2, 0), (0, 1.0, 0)], 0.065, 7, lin(226, 220, 208), False)
    g.tube(PAINT, [(0, 1.0, 0), (0, 1.32, 0)], 0.07, 7, RED)
    return g


def stake():
    """Fence stake on the edge over the road."""
    g = Geo(2)
    g.tube(PAINT, [(0, -0.3, 0), (0, 1.5, 0)], 0.05, 6, RED)
    g.box(PAINT, (0, 1.42, 0), (0.12, 0.16, 0.12), None, AMBER)
    return g


def tape():
    """One metre along +X, striped, sagging nowhere: stretch it between stakes."""
    g = Geo(3)
    for k in range(6):
        a, b = k / 6, (k + 1) / 6
        c = AMBER if k % 2 else DARK
        for y in (0.62, 1.18):
            q = [v3(a, y, 0), v3(b, y, 0), v3(b, y + 0.1, 0), v3(a, y + 0.1, 0)]
            g.quad(PAINT, *q, col=c)
            g.quad(PAINT, *q[::-1], col=c)
    return g


def lamp_tower():
    """Trailer with a mast and four floodlights, facing +Z."""
    g = Geo(4)
    g.box(PAINT, (0, 0.95, 0), (1.5, 1.0, 2.4), None, AMBER)
    g.box(PAINT, (0, 1.5, 0), (1.56, 0.1, 2.46), None, DARK)
    for k in range(6):
        g.box(PAINT, (0.76, 0.65 + k * 0.13, 0.4), (0.03, 0.05, 1.1), None, DARK)
    for x in (-0.85, 0.85):
        g.add(town_props.tyre(), (x - (0.1 if x > 0 else -0.1), 0.36, 0), rot((0, 0, 1), -np.pi / 2 if x > 0 else np.pi / 2))
        g.tube(PAINT, [(x, 0.6, 1.0), (x * 1.9, 0.05, 1.7)], 0.05, 5, DARK)
        g.tube(PAINT, [(x, 0.6, -1.0), (x * 1.9, 0.05, -1.7)], 0.05, 5, DARK)
    g.tube(PAINT, [(0, 1.5, -0.8), (0, 4.6, -0.8)], 0.11, 8, STEEL)
    g.tube(PAINT, [(0, 4.4, -0.8), (0, 7.6, -0.8)], 0.075, 8, STEEL)
    g.box(PAINT, (0, 7.6, -0.8), (2.3, 0.09, 0.09), None, STEEL)
    for x in (-0.95, -0.32, 0.32, 0.95):
        t = rot((1, 0, 0), 0.5)
        g.box(PAINT, (x, 7.45, -0.62), (0.5, 0.42, 0.2), t, DARK)
        g.box("glass_dark", v3(x, 7.45, -0.62) + t @ v3(0, 0, 0.11), (0.42, 0.34, 0.02), t)
    return g


def cabin():
    """Site office, 6 by 2.5 m, door and window toward +Z."""
    g = Geo(5)
    wall = lin(196, 190, 172)
    g.box(PAINT, (0, 1.65, 0), (6.0, 2.5, 2.5), None, wall)
    for k in range(20):
        for z in (-1.27, 1.27):
            g.box(PAINT, (-2.85 + k * 0.3, 1.65, z), (0.09, 2.4, 0.05), None, wall)
    for y in (0.38, 2.92):
        g.box(PAINT, (0, y, 0), (6.12, 0.16, 2.62), None, lin(70, 92, 96))
    g.box(PAINT, (-1.8, 1.45, 1.31), (0.95, 2.05, 0.06), None, lin(70, 92, 96))
    for x in (0.0, 1.8):
        g.box("glass_dark", (x, 1.85, 1.31), (1.25, 0.95, 0.04))
        g.box(PAINT, (x, 1.34, 1.36), (1.4, 0.08, 0.14), None, DARK)
        for k in range(4):
            g.box(PAINT, (x - 0.45 + k * 0.3, 1.85, 1.36), (0.03, 0.95, 0.03), None, DARK)
    for x in (-2.6, 0, 2.6):
        g.box("wood_boards", (x, 0.15, 0), (0.3, 0.3, 2.4), None, lin(150, 122, 92))
    for k in range(2):
        g.box("wood_boards", (-1.8, 0.11 + k * 0.16, 1.95 - k * 0.3), (1.1, 0.07, 0.32), None, lin(160, 132, 100))
    g.box(PAINT, (2.3, 3.2, -0.4), (0.9, 0.5, 0.7), None, STEEL)
    return g


def big_tyres():
    """Two of the truck's old tyres lying flat, one against them."""
    g = Geo(6)
    prof = [(0.85, 0.02), (1.3, 0.0), (1.6, 0.14), (1.6, 1.06), (1.3, 1.2), (0.85, 1.18), (0.85, 0.02)]
    t = Geo(7)
    t.lathe("rubber", prof, 26)
    for k in range(26):
        a = k / 26 * 2 * np.pi
        t.box("rubber", (np.sin(a) * 1.6, 0.6, np.cos(a) * 1.6), (0.17, 1.0, 0.1), rot(UP, a))
    g.add(t)
    g.add(t, (0.15, 1.2, -0.1), rot(UP, 0.7))
    g.add(t, (2.15, 0.25, 0.3), rot((0, 0, 1), 1.12))
    return g


def explosives():
    """Red crates on a pallet with a burst painted on each."""
    g = Geo(8)
    g.add(town_props.pallet())
    burst = [(np.sin(a) * r, np.cos(a) * r) for a, r in ((k * np.pi / 8, 0.2 if k % 2 == 0 else 0.1) for k in range(16))][::-1]
    for x, y, z, a in ((-0.3, 0.39, -0.02, 0.0), (0.32, 0.39, 0.03, 0.06), (0.02, 0.87, 0.0, -0.12)):
        c = Geo(9)
        c.box("wood_boards", (0, 0, 0), (0.58, 0.46, 0.72), None, lin(186, 60, 44))
        for sy in (-0.2, 0.2):
            c.box("wood_boards", (0, sy, 0), (0.62, 0.05, 0.76), None, lin(140, 44, 34))
        for s in (-1, 1):
            town_props._plate(c, [(q * s, w) for q, w in burst], 0.366 * s, CREAM)
        g.add(c, (x, y, z), rot(UP, a))
    return g


def cone():
    g = Geo(10)
    c = lin(214, 82, 34)
    g.box(PAINT, (0, 0.025, 0), (0.42, 0.05, 0.42), None, c)
    g.lathe(PAINT, [(0.15, 0.05), (0.105, 0.3)], 10, (0, 0, 0), c)
    g.lathe(PAINT, [(0.105, 0.3), (0.075, 0.46)], 10, (0, 0, 0), CREAM)
    g.lathe(PAINT, [(0.075, 0.46), (0.03, 0.7), (0.0, 0.7)], 10, (0, 0, 0), c)
    return g


def chock():
    g = Geo(11)
    w = 0.55
    a, b, c = v3(0, 0, -0.5), v3(0, 0, 0.5), v3(0, 0.62, 0.5)
    r = v3(w, 0, 0)
    g.quad(PAINT, a - r, a + r, c + r, c - r, None, AMBER)
    g.quad(PAINT, b + r, b - r, c - r, c + r, None, AMBER)
    g.tri(PAINT, [a + r, b + r, c + r], [(0, 0), (1, 0), (1, 1)], AMBER)
    g.tri(PAINT, [b - r, a - r, c - r], [(0, 0), (1, 0), (1, 1)], AMBER)
    return g


def drill():
    """Blast-hole rig on tracks: a tall mast at the front (+Z)."""
    g = Geo(12)
    for x in (-1.2, 1.2):
        g.box("rubber", (x, 0.5, 0), (0.6, 0.95, 4.4))
        for k in range(16):
            g.box("rust_metal", (x, 0.99, -2.05 + k * 0.273), (0.64, 0.06, 0.2))
    g.box(PAINT, (0, 1.2, 0), (2.2, 0.5, 3.8), None, DARK)
    g.box(PAINT, (0.3, 2.3, -0.7), (1.9, 1.7, 2.6), None, AMBER)
    g.box(PAINT, (-0.75, 2.4, 1.1), (1.1, 1.9, 1.1), None, AMBER)
    g.box("glass_dark", (-0.75, 2.75, 1.67), (0.95, 0.95, 0.04))
    for x in (-0.3, 0.3):
        for z in (2.2, 2.75):
            g.tube(PAINT, [(x, 0.4, z), (x, 10.6, z)], 0.06, 5, RED)
    for k in range(14):
        y = 0.6 + k * 0.72
        s = 1 if k % 2 else -1
        for z in (2.2, 2.75):
            g.tube(PAINT, [(-0.3 * s, y, z), (0.3 * s, y + 0.72, z)], 0.03, 4, RED, False)
        for x in (-0.3, 0.3):
            g.tube(PAINT, [(x, y, 2.2), (x, y + 0.72, 2.75)], 0.03, 4, RED, False)
    g.tube("rust_metal", [(0, 0.0, 2.48), (0, 9.4, 2.48)], 0.11, 8)
    g.box(PAINT, (0, 7.2, 2.48), (0.6, 0.9, 0.6), None, DARK)
    g.tube(PAINT, [(0, 1.5, 1.2), (0, 4.6, 2.2)], 0.1, 6, STEEL)
    return g


def _burst(r0, r1, n):
    return [(np.sin(k * np.pi / n) * (r0 if k % 2 == 0 else r1), np.cos(k * np.pi / n) * (r0 if k % 2 == 0 else r1)) for k in range(2 * n)][::-1]


town_props.ICONS.update({
    "sign_blast": (RED, [_burst(0.62, 0.3, 9)]),
    # A slope with two stones on their way down it.
    "sign_rocks": (lin(188, 120, 24), [
        [(-0.85, 0.5), (-0.85, -0.5), (0.5, -0.5)], [(0.0, 0.42), (0.26, 0.5), (0.36, 0.3), (0.2, 0.14), (-0.02, 0.2)][::-1],
        [(0.46, -0.02), (0.68, 0.06), (0.8, -0.14), (0.66, -0.3), (0.46, -0.24)][::-1]]),
    # The big truck, side on.
    "sign_truck": (lin(48, 82, 104), [
        [(-0.86, 0.36), (-0.6, -0.12), (0.34, -0.12), (0.3, 0.16), (0.66, 0.16), (0.66, 0.36)],
        [(0.4, -0.16), (0.78, -0.16), (0.78, 0.08), (0.4, 0.08)],
        town_props._round(-0.4, -0.32, 0.2), town_props._round(0.52, -0.32, 0.2)]),
})


def make():
    return {
        "yard": {"marker": marker(), "stake": stake(), "tape": tape(), "lamp_tower": lamp_tower(), "cabin": cabin(),
                 "big_tyres": big_tyres(), "explosives": explosives(), "cone": cone(), "chock": chock(), "drill": drill()},
        "drops": {"sign_blast": town_props.sign("sign_blast"), "sign_rocks": town_props.sign("sign_rocks"),
                  "sign_truck": town_props.sign("sign_truck"), "sign_post": town_props.sign_post(),
                  "drum": town_props.barrel(lin(186, 62, 40)), "stone": pit_rocks.boulder(990, (0.62, 0.5, 0.56))},
    }
