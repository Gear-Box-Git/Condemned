"""What is worth stealing off a scrapped ship: her bell, copper cable, portholes and a small
spare propeller, each on a pallet's height of blocks. Origins on the ground."""
import numpy as np
from geo import Geo, UP, lin, rot, v3
import beach_crane

PAINT = "painted_metal"
BRASS = lin(206, 152, 58)
COPPER = lin(196, 98, 52)
GREEN = lin(92, 142, 118)
TIMBER = lin(200, 176, 140)


def blocks(g, w):
    for z in (-0.5, 0.5):
        g.box("wood_boards", (0, 0.12, z * w), (w * 1.5, 0.24, 0.22), None, TIMBER, "", 0)
    for x in (-0.55, -0.18, 0.18, 0.55):
        g.box("wood_boards", (x * w, 0.27, 0), (0.24, 0.07, w * 1.5), None, TIMBER, "", 2)


def bell():
    g = Geo(81)
    blocks(g, 1.1)
    out = [(0.70, 0.0), (0.66, 0.10), (0.52, 0.34), (0.44, 0.66), (0.40, 0.92), (0.30, 1.08), (0.0, 1.14)]
    g.lathe(PAINT, out, 28, (0, 0.42, 0), BRASS)
    g.lathe(PAINT, [(0.0, 0.05), (0.62, 0.05), (0.70, 0.0)], 28, (0, 0.42, 0), GREEN)
    for y, r in ((0.16, 0.65), (0.86, 0.425)):
        ring = [v3(np.cos(a) * r, 0.42 + y, np.sin(a) * r) for a in np.linspace(0, 2 * np.pi, 29)]
        g.tube(PAINT, ring, 0.025, 5, BRASS, False)
    loop = [v3(np.cos(a) * 0.17, 1.55 + np.sin(a) * 0.17, 0) for a in np.linspace(-0.4, np.pi + 0.4, 10)]
    g.tube(PAINT, loop, 0.05, 6, BRASS)
    return g


def coil():
    """A wound hank of stripped copper cable."""
    g = Geo(82)
    blocks(g, 1.1)
    r = g.r
    for layer in range(6):
        for k in range(4):
            rad = 0.46 + k * 0.105 + r.uniform(-0.015, 0.015)
            y = 0.37 + layer * 0.105
            lean = r.uniform(-0.03, 0.03)
            ring = [v3(np.cos(a) * rad, y + lean * np.cos(a), np.sin(a) * rad) for a in np.linspace(0, 2 * np.pi, 21)]
            c = tuple(np.array(COPPER[:3]) * r.uniform(0.75, 1.15)) + (0.9,)
            g.tube(PAINT, ring, 0.056, 6, c if (layer + k) % 7 else GREEN, False)
    for a in (0.3, 2.4, 4.5):
        d = v3(np.cos(a), 0, np.sin(a))
        g.tube(PAINT, [d * 0.38 + UP * 0.32, d * 0.38 + UP * 1.0, d * 0.86 + UP * 1.0, d * 0.86 + UP * 0.32], 0.02, 4,
               lin(60, 58, 54), False)
    g.tube(PAINT, [v3(0.8, 0.9, 0), v3(1.0, 0.75, 0.2), v3(1.15, 0.35, 0.5), v3(1.1, 0.06, 0.9)], 0.05, 6, COPPER)
    return g


def ports():
    """Brass portholes, stacked, one leaning on the rest."""
    g = Geo(83)
    blocks(g, 1.1)

    def port(at, turn):
        p = Geo(84)
        p.lathe(PAINT, [(0.36, 0.0), (0.56, 0.0), (0.58, 0.05), (0.50, 0.12), (0.38, 0.13), (0.36, 0.0)], 24, col=BRASS)
        p.lathe("glass_dark", [(0.37, 0.05), (0.0, 0.05)], 24)
        for k in range(8):
            a = k * np.pi / 4
            p.lathe(PAINT, [(0.035, 0.08), (0.03, 0.13), (0, 0.14)], 6, (np.cos(a) * 0.51, 0, np.sin(a) * 0.51), GREEN)
        g.add(p, at, turn)
    for i in range(4):
        port((0.05 * (i % 2), 0.32 + i * 0.14, 0.04 * (i % 3)), rot((0, 1, 0), i * 0.4))
    port((0.35, 0.80, 0.72), rot((1, 0, 0), 1.25))
    return g


def screw():
    """A launch's propeller lying on its hub."""
    g = Geo(85)
    blocks(g, 1.1)
    big = beach_crane.propeller()
    small = Geo(86)
    small.add(big, (0, 0, 0), rot((1, 0, 0), -np.pi / 2) * 0.36)
    g.add(small, (0, 0.6, 0), rot((0, 0, 1), 0.16))
    return g


def make():
    return {"bell": bell(), "coil": coil(), "ports": ports(), "screw": screw()}
