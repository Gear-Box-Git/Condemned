"""Builds the weapons: /opt/tools/bpy/bin/python tools/blender/build_weapons.py
Everything here is original. One file, one node per thing, forward is -Z. Held weapons have their
origin where they bolt to the car; loose things have it in their middle."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import geo  # noqa: E402  (loads bpy, which bmesh needs)
import bmesh  # noqa: E402
import numpy as np  # noqa: E402
from geo import Geo, lin, rot, v3  # noqa: E402

RES = "assets/weapons/weapons.glb"
PAINT, RUST, WOOD = "painted_metal", "rust_metal", "wood_boards"
X, Y, Z = v3(1, 0, 0), v3(0, 1, 0), v3(0, 0, 1)
FWD = rot(X, -np.pi / 2)  # turns a lathe (which grows up) to grow along -Z
SIDE = rot(Z, -np.pi / 2)  # ... along +X
IRON = lin(62, 64, 66)
DARK = lin(34, 35, 37)
STEEL = lin(150, 152, 150)
YELLOW = lin(226, 158, 22)
BLACK = lin(24, 24, 25)
RED = lin(176, 34, 22)
COPPER = lin(196, 104, 52)
OLIVE = lin(92, 98, 62)


def turned(g, mat, profile, seg, at, turn, col, smooth=True):
    """A lathe laid along another axis."""
    part = Geo(3)
    part.lathe(mat, profile, seg, (0, 0, 0), col, smooth)
    g.add(part, at, turn)


def bolts(g, at, radius, count, size, turn, col=STEEL):
    for k in range(count):
        a = 2 * np.pi * k / count
        p = v3(np.cos(a) * radius, 0, np.sin(a) * radius)
        turned(g, PAINT, [(size, 0), (size, size * 0.7), (size * 0.6, size), (0, size)], 6,
               v3(*at) + turn @ p, turn, col)


def rivet_gun():
    """A riveter's air gun grown up: fat barrel, coil of rivets on the left, air bottle on the right."""
    g = Geo(1)
    g.lathe(PAINT, [(0.24, 0), (0.24, 0.05), (0.1, 0.08), (0.09, 0.2), (0.0, 0.2)], 14, (0, 0, 0), DARK)
    g.box(PAINT, (0, 0.33, 0.1), (0.26, 0.28, 0.72), None, YELLOW)
    g.box(PAINT, (0, 0.485, 0.12), (0.17, 0.05, 0.5), None, DARK)
    g.box(PAINT, (0, 0.33, 0.48), (0.2, 0.2, 0.1), None, DARK)
    turned(g, PAINT, [(0.115, 0), (0.115, 0.1), (0.08, 0.13), (0.08, 0.5), (0.125, 0.53), (0.125, 0.66),
                      (0.075, 0.7), (0.045, 0.7), (0.045, 0.6), (0, 0.6)], 14, (0, 0.34, -0.26), FWD, IRON)
    for k in range(5):
        turned(g, PAINT, [(0.08, 0), (0.105, 0.0), (0.105, 0.025), (0.08, 0.025)], 14, (0, 0.34, -0.42 - k * 0.07), FWD, STEEL)
    turned(g, PAINT, [(0, 0), (0.22, 0), (0.24, 0.03), (0.24, 0.16), (0.22, 0.19), (0, 0.19)], 18,
           (-0.33, 0.3, 0.05), SIDE, OLIVE)
    bolts(g, (-0.33, 0.3, 0.05), 0.15, 6, 0.022, rot(Z, np.pi / 2))
    turned(g, PAINT, [(0, 0), (0.07, 0.02), (0.1, 0.08), (0.1, 0.56), (0.06, 0.64), (0.03, 0.7), (0, 0.7)], 12,
           (0.26, 0.28, 0.44), FWD, RED)
    hose = [v3(0.26, 0.28, -0.24), v3(0.27, 0.34, -0.36), v3(0.2, 0.42, -0.36), v3(0.1, 0.42, -0.24)]
    g.tube(PAINT, hose, 0.022, 6, BLACK)
    return g


def stick():
    """Three sticks, two straps and a clock. Lies on the road."""
    g = Geo(2)
    for x, y in ((-0.13, 0.0), (0.13, 0.0), (0.0, 0.2)):
        turned(g, PAINT, [(0, 0), (0.115, 0), (0.122, 0.02), (0.122, 0.7), (0.115, 0.72), (0, 0.72)], 12,
               (x, y, 0.36), FWD, RED)
        g.tube(PAINT, [v3(x, y, -0.36), v3(x * 0.7, y + 0.05, -0.44), v3(0, 0.16, -0.42)], 0.013, 5, lin(214, 196, 150))
    for z in (-0.2, 0.2):
        ring = [v3(-0.13, -0.128, z), v3(0.13, -0.128, z), v3(0.245, -0.03, z), v3(0.1, 0.29, z), v3(-0.1, 0.29, z),
                v3(-0.245, -0.03, z), v3(-0.13, -0.128, z)]
        g.tube(PAINT, ring, 0.018, 4, BLACK, False)
    g.box(PAINT, (0, 0.35, 0.0), (0.2, 0.07, 0.26), None, DARK)
    turned(g, PAINT, [(0.075, 0), (0.075, 0.03), (0.06, 0.03), (0, 0.025)], 14, (0, 0.385, 0.02), np.eye(3), lin(235, 226, 200))
    return g


def dynamite_rack():
    g = Geo(4)
    g.box(WOOD, (0, 0.05, 0), (0.86, 0.06, 0.78))
    for z in (-0.38, 0.38):
        g.box(WOOD, (0, 0.2, z), (0.9, 0.22, 0.04))
    for x in (-0.43, 0.43):
        g.box(WOOD, (x, 0.2, 0), (0.04, 0.22, 0.74))
        for z in (-0.38, 0.38):
            g.box(PAINT, (x, 0.2, z), (0.07, 0.26, 0.07), None, DARK)
    return g


def ball():
    """Radius 0.55. The band and lug are where the chain takes hold (+Y)."""
    g = Geo(5)
    n = 14
    ring = [(0.55 * np.sin(np.pi * k / n), -0.55 * np.cos(np.pi * k / n)) for k in range(n + 1)]
    g.lathe(RUST, ring, 26, (0, 0, 0), (0.62, 0.6, 0.6, 1))
    g.lathe(PAINT, [(0.545, -0.07), (0.585, -0.055), (0.585, 0.055), (0.545, 0.07)], 26, (0, 0, 0), IRON)
    for k in range(10):
        a = 2 * np.pi * k / 10
        turned(g, PAINT, [(0.05, 0), (0.05, 0.03), (0.03, 0.05), (0, 0.05)], 6, (np.sin(a) * 0.575, 0, np.cos(a) * 0.575),
               rot(Y, a) @ rot(X, np.pi / 2), STEEL)
    g.lathe(PAINT, [(0.2, 0.5), (0.2, 0.55), (0.12, 0.6), (0.0, 0.6)], 12, (0, 0, 0), IRON)
    loop = [v3(np.cos(a) * 0.12, 0.68 + np.sin(a) * 0.12, 0) for a in np.linspace(0, 2 * np.pi, 13)]
    g.tube(PAINT, loop, 0.036, 7, STEEL, False)
    return g


def link():
    """0.34 long, along Z."""
    g = Geo(6)
    pts = []
    for a in np.linspace(0, 2 * np.pi, 13):
        pts.append(v3(np.sin(a) * 0.085, 0, np.cos(a) * 0.085 + np.sign(np.round(np.cos(a), 6)) * 0.075))
    g.tube(PAINT, pts, 0.03, 6, IRON, False)
    return g


def winch():
    """Bolts to the tail; the chain leaves toward +Z."""
    g = Geo(7)
    g.box(PAINT, (0, 0, 0.03), (0.9, 0.2, 0.07), None, DARK)
    for x in (-0.24, 0.24):
        g.box(PAINT, (x, 0.04, 0.18), (0.05, 0.34, 0.3), None, YELLOW)
    turned(g, PAINT, [(0.0, 0), (0.12, 0), (0.12, 0.03), (0.075, 0.05), (0.075, 0.39), (0.12, 0.41), (0.12, 0.44), (0, 0.44)],
           12, (-0.22, 0.05, 0.2), SIDE, IRON)
    for k in range(6):
        turned(g, PAINT, [(0.07, 0), (0.105, 0.02), (0.07, 0.045)], 10, (-0.15 + k * 0.05, 0.05, 0.2), SIDE, STEEL)
    return g


def magnet():
    """A scrapyard lifting magnet on a stub mast, its face to the front."""
    g = Geo(8)
    g.lathe(PAINT, [(0.26, 0), (0.26, 0.05), (0.12, 0.09), (0.1, 0.42), (0, 0.42)], 14, (0, 0, 0), DARK)
    g.box(PAINT, (0, 0.46, 0.2), (0.24, 0.24, 0.42), None, YELLOW)
    at = (0, 0.5, 0.0)
    turned(g, PAINT, [(0, 0), (0.3, 0), (0.34, 0.05), (0.56, 0.1), (0.6, 0.14), (0.6, 0.32), (0.56, 0.34), (0.5, 0.34),
                      (0.5, 0.28), (0.24, 0.28), (0.24, 0.35), (0, 0.35)], 28, at, FWD, YELLOW, False)
    turned(g, PAINT, [(0.24, 0.0), (0.5, 0.0)][::-1], 28, (0, 0.5, -0.3), FWD, COPPER)
    for r in (0.29, 0.35, 0.41, 0.47):
        pts = [v3(np.cos(a) * r, 0.5 + np.sin(a) * r, -0.3) for a in np.linspace(0, 2 * np.pi, 25)]
        g.tube(PAINT, pts, 0.028, 5, COPPER, False)
    for k in range(8):
        a = 2 * np.pi * (k + 0.5) / 8
        g.box(PAINT, (np.cos(a) * 0.602, 0.5 + np.sin(a) * 0.602, -0.23), (0.02, 0.24, 0.17), rot(Z, a), BLACK)
    for x in (-0.16, 0.16):
        g.tube(PAINT, [v3(x, 0.42, 0.38), v3(x * 1.6, 0.2, 0.36), v3(x * 1.5, 0.04, 0.12)], 0.03, 6, BLACK)
    return g


def mixer():
    """A small drum mixer leaning back, with a chute over the tail."""
    g = Geo(9)
    g.box(PAINT, (0, 0.04, 0), (0.7, 0.08, 0.9), None, DARK)
    for x in (-0.33, 0.33):
        g.tube(PAINT, [v3(x, 0.05, -0.35), v3(x, 0.55, 0.0), v3(x, 0.05, 0.35)], 0.035, 7, YELLOW)
    lean = rot(X, np.pi * 0.36)
    drum = [(0, -0.42), (0.2, -0.42), (0.4, -0.2), (0.43, -0.12), (0.43, 0.1), (0.4, 0.18), (0.2, 0.46), (0.2, 0.5),
            (0.16, 0.5), (0.13, 0.3), (0, 0.3)]
    turned(g, PAINT, drum, 20, (0, 0.55, 0), lean, lin(196, 98, 34))
    turned(g, PAINT, [(0.43, -0.03), (0.47, -0.03), (0.47, 0.03), (0.43, 0.03)], 20, (0, 0.55, 0), lean, DARK, False)
    turned(g, "concrete", [(0.165, 0.505), (0.12, 0.51), (0, 0.5)], 12, (0, 0.55, 0), lean, (0.8, 0.8, 0.8, 1))
    for x in (-0.17, 0.17):
        g.box(PAINT, (x, 0.5, 0.78), (0.03, 0.14, 0.7), rot(X, 0.5), STEEL)
    g.box(PAINT, (0, 0.44, 0.78), (0.34, 0.03, 0.7), rot(X, 0.5), STEEL)
    g.box("concrete", (0, 0.47, 0.76), (0.24, 0.03, 0.62), rot(X, 0.5), (0.8, 0.8, 0.8, 1))
    return g


def breaker_frame():
    """Bolts across the nose. The ram slides out along -Z."""
    g = Geo(10)
    g.box(PAINT, (0, 0, -0.06), (1.5, 0.16, 0.14), None, DARK)
    for x in (-0.55, 0.55):
        g.box(PAINT, (x, 0.02, -0.02), (0.12, 0.42, 0.18), None, YELLOW)
    turned(g, PAINT, [(0, 0), (0.17, 0), (0.17, 0.36), (0.14, 0.4), (0, 0.4)], 16, (0, 0.02, 0.08), FWD, YELLOW)
    bolts(g, (0, 0.02, -0.31), 0.14, 8, 0.02, FWD)
    for x in (-0.24, 0.24):
        g.tube(PAINT, [v3(x * 0.4, 0.16, 0.02), v3(x, 0.24, 0.02), v3(x * 2.2, 0.22, 0.02)], 0.026, 6, BLACK)
    return g


def breaker_rod():
    """One metre of polished rod, stretched to reach from the cylinder to the head."""
    g = Geo(13)
    turned(g, PAINT, [(0.085, 0), (0.085, 1.0)], 14, (0, 0.02, 0), FWD, lin(205, 208, 210))
    return g


def breaker_ram():
    """The head. Its face is at z = -0.62."""
    g = Geo(11)
    g.box(PAINT, (0, 0.02, -0.42), (0.98, 0.46, 0.12), None, DARK)
    for k in range(6):
        g.box(PAINT, (-0.42 + k * 0.168, 0.02, -0.487), (0.075, 0.5, 0.02), rot(Z, 0.42), YELLOW if k % 2 == 0 else BLACK)
    for x in (-0.36, -0.12, 0.12, 0.36):
        for y in (-0.1, 0.14):
            turned(g, PAINT, [(0.075, 0), (0.07, 0.05), (0.02, 0.13), (0, 0.13)], 10, (x, y, -0.49), FWD, STEEL)
    return g


def pallet():
    """What a pick-up stands on: a scrap steel plate with a hazard edge, flat enough to drive over."""
    g = Geo(12)
    g.lathe(PAINT, [(0.82, 0.0), (0.76, 0.05), (0.62, 0.055)], 8, (0, 0, 0), YELLOW, False)
    g.lathe(RUST, [(0.62, 0.05), (0.0, 0.05)], 8, (0, 0, 0), (0.7, 0.7, 0.7, 1), False)
    for k in range(8):
        a = 2 * np.pi * (k + 0.5) / 8
        g.box(PAINT, (np.sin(a) * 0.68, 0.052, np.cos(a) * 0.68), (0.13, 0.012, 0.13), rot(Y, a + 0.5), BLACK)
    return g


def scrap(seed):
    """Bent sheet with a torn edge."""
    g = Geo(seed)
    r = np.random.default_rng(seed)
    n, w, d = 5, r.uniform(0.6, 0.85), r.uniform(0.4, 0.6)
    bend = r.uniform(0.5, 1.1)
    rows = []
    for k in range(n + 1):
        t = k / n - 0.5
        a = t * bend * 2
        c = v3(np.sin(a) * w / (bend * 2), 0.16 * (1 - np.cos(a)) / bend, 0)
        rows.append((c + Z * (-d / 2 + r.uniform(-0.06, 0.06)), c + Z * (d / 2 + r.uniform(-0.06, 0.06))))
    col = [lin(118, 126, 120), lin(150, 70, 44), lin(92, 104, 122)][seed % 3]
    for (a, b), (c, e) in zip(rows, rows[1:]):
        g.quad(RUST if seed % 2 else PAINT, b, e, c, a, None, col)
        g.quad(RUST, a - Y * 0.015, c - Y * 0.015, e - Y * 0.015, b - Y * 0.015, None, (0.7, 0.7, 0.7, 1))
    return g


def chunk(seed, mat, size, col):
    """A broken lump: the hull of a few random points."""
    g = Geo(seed)
    r = np.random.default_rng(seed)
    bm = bmesh.new()
    for _ in range(13):
        p = r.normal(0, 1, 3)
        p = p / np.linalg.norm(p) * v3(1, 0.7, 0.85) * r.uniform(0.75, 1.0) * size
        bm.verts.new(p)
    out = bmesh.ops.convex_hull(bm, input=bm.verts[:])
    bmesh.ops.delete(bm, geom=[e for e in out["geom_interior"] if isinstance(e, bmesh.types.BMVert)], context="VERTS")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    g.add_bmesh(bm, mat, col)
    bm.free()
    return g


def slab(seed, size):
    """A corner of torn-up road."""
    return chunk(seed, "concrete", size, lin(96, 96, 100))


def main():
    out = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", RES))
    geo.export(out, {
        "rivet_gun": rivet_gun(), "stick": stick(), "dynamite_rack": dynamite_rack(), "ball": ball(), "link": link(),
        "winch": winch(), "magnet": magnet(), "mixer": mixer(), "breaker_frame": breaker_frame(),
        "breaker_ram": breaker_ram(), "breaker_rod": breaker_rod(), "slab": slab(41, 0.3), "pallet": pallet(), "scrap_a": scrap(21), "scrap_b": scrap(22), "scrap_c": scrap(24),
        "chunk_a": chunk(31, "rubble", 0.42, geo.WHITE), "chunk_b": chunk(32, "concrete", 0.36, geo.WHITE),
        "chunk_c": chunk(33, "rubble", 0.3, geo.WHITE),
    }, RES)


if __name__ == "__main__":
    main()
