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
RUSTY = lin(122, 78, 54)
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


def saw_frame():
    """The cut-off saw's body and guard. The disc turns about X at (0, 0.42, -0.5)."""
    g = Geo(51)
    g.lathe(PAINT, [(0.24, 0), (0.24, 0.05), (0.11, 0.09), (0.1, 0.24), (0, 0.24)], 14, (0, 0, 0), DARK)
    g.box(PAINT, (0, 0.38, 0.28), (0.42, 0.34, 0.5), None, lin(214, 88, 24))
    g.box(PAINT, (0, 0.58, 0.28), (0.3, 0.08, 0.36), None, DARK)
    for k in range(5):
        g.box(PAINT, (0.215, 0.38, 0.12 + k * 0.08), (0.02, 0.22, 0.03), None, DARK)
    for x in (-0.13, 0.13):
        g.box(PAINT, (x, 0.42, -0.2), (0.05, 0.12, 0.7), None, STEEL)
    for k in range(7):
        a = np.pi * (0.12 + 0.13 * k)
        g.box(PAINT, (0, 0.42 + np.sin(a) * 0.52, -0.5 + np.cos(a) * 0.52), (0.2, 0.05, 0.24), rot(X, -a + np.pi / 2), YELLOW)
    g.tube(PAINT, [v3(0.12, 0.5, 0.5), v3(0.12, 0.72, 0.56), v3(-0.12, 0.72, 0.56), v3(-0.12, 0.5, 0.5)], 0.028, 6, BLACK)
    return g


def saw_disc():
    """Radius 0.46, axis along X. Diamond segments round the rim."""
    g = Geo(52)
    at = (-0.03, 0, 0)
    turned(g, PAINT, [(0, 0), (0.41, 0), (0.41, 0.06), (0, 0.06)], 28, at, SIDE, STEEL, False)
    turned(g, PAINT, [(0, -0.03), (0.13, -0.03), (0.13, 0.09), (0, 0.09)], 14, at, SIDE, RED, False)
    for k in range(16):
        a = 2 * np.pi * k / 16
        g.box(PAINT, (0, np.cos(a) * 0.43, np.sin(a) * 0.43), (0.085, 0.07, 0.13), rot(X, a), DARK if k % 2 else COPPER)
    for k in range(6):
        a = 2 * np.pi * k / 6
        turned(g, PAINT, [(0, -0.004), (0.045, -0.004), (0.045, 0.064), (0, 0.064)], 8,
               (-0.03, np.cos(a) * 0.27, np.sin(a) * 0.27), SIDE, BLACK, False)
    return g


def hook_gun():
    """A tow winch with a spring gun on top."""
    g = Geo(53)
    g.lathe(PAINT, [(0.25, 0), (0.25, 0.05), (0.12, 0.08), (0.1, 0.2), (0, 0.2)], 14, (0, 0, 0), DARK)
    for x in (-0.25, 0.25):
        g.box(PAINT, (x, 0.32, 0.2), (0.05, 0.36, 0.46), None, YELLOW)
    turned(g, PAINT, [(0.0, 0), (0.2, 0), (0.2, 0.03), (0.13, 0.04), (0.13, 0.4), (0.2, 0.41), (0.2, 0.44), (0, 0.44)],
           16, (-0.22, 0.34, 0.24), SIDE, IRON)
    for k in range(9):
        turned(g, PAINT, [(0.12, 0), (0.165, 0.018), (0.12, 0.036)], 14, (-0.17 + k * 0.037, 0.34, 0.24), SIDE, STEEL)
    turned(g, PAINT, [(0.1, 0), (0.1, 0.55), (0.13, 0.57), (0.13, 0.66), (0.08, 0.66), (0.08, 0.5), (0, 0.5)], 14,
           (0, 0.36, 0.0), FWD, lin(48, 92, 128))
    for x in (-0.13, 0.13):
        g.tube(PAINT, [v3(x, 0.36, 0.0), v3(x * 1.3, 0.36, -0.3), v3(x, 0.36, -0.58)], 0.018, 5, STEEL)
    return g


def hook():
    """Three barbs, pointing to -Z; the cable is tied on at the origin."""
    g = Geo(54)
    turned(g, PAINT, [(0, 0), (0.05, 0), (0.05, 0.42), (0.085, 0.46), (0, 0.66)], 10, (0, 0, 0), FWD, STEEL)
    for k in range(3):
        t = rot(Z, 2 * np.pi * k / 3)
        pts = [v3(0, 0.03, -0.42), v3(0, 0.17, -0.44), v3(0, 0.27, -0.34), v3(0, 0.29, -0.18)]
        g.tube(PAINT, [t @ p for p in pts], [0.036, 0.036, 0.03, 0.008], 6, YELLOW)
    loop = [v3(np.cos(a) * 0.075, 0, 0.06 + np.sin(a) * 0.075) for a in np.linspace(0, 2 * np.pi, 11)]
    g.tube(PAINT, loop, 0.022, 6, IRON, False)
    return g


def thumper():
    """The engine, bellows and guide of a soil tamper."""
    g = Geo(55)
    g.box(PAINT, (0, 0.03, 0), (0.66, 0.06, 0.66), None, DARK)
    g.lathe(PAINT, [(0.2, 0.06), (0.24, 0.1), (0.18, 0.14), (0.24, 0.18), (0.18, 0.22), (0.24, 0.26), (0.18, 0.3),
                    (0.24, 0.34), (0.18, 0.38)], 16, (0, 0, 0), BLACK)
    g.box(PAINT, (0, 0.53, 0), (0.42, 0.3, 0.42), None, lin(206, 52, 30))
    g.lathe(PAINT, [(0.13, 0.68), (0.15, 0.7), (0.15, 0.82), (0.1, 0.86), (0, 0.86)], 14, (0, 0, 0), STEEL)
    turned(g, PAINT, [(0, 0), (0.07, 0), (0.07, 0.2), (0.04, 0.22), (0, 0.22)], 10, (0.2, 0.56, 0.06), SIDE, RUSTY)
    for x in (-0.29, 0.29):
        g.tube(PAINT, [v3(x, 0.06, 0.26), v3(x, 0.74, 0.26), v3(x, 0.8, 0.0), v3(x, 0.74, -0.26), v3(x, 0.06, -0.26)],
               0.028, 7, YELLOW)
    return g


def thumper_foot():
    """What it strikes the road with. Lies under the car; its face is at y = 0."""
    g = Geo(56)
    g.box(PAINT, (0, 0.05, 0), (1.0, 0.1, 1.2), None, STEEL)
    for z in (-0.62, 0.62):
        g.box(PAINT, (0, 0.11, z), (1.0, 0.06, 0.16), rot(X, 0.6 if z < 0 else -0.6), STEEL)
    turned(g, PAINT, [(0.12, 0.1), (0.09, 0.14), (0.09, 0.5), (0, 0.5)], 12, (0, 0, 0), np.eye(3), IRON)
    return g


def tipper():
    """A small skip leaning back on a ram. Its lip is over the tail (+Z)."""
    g = Geo(57)
    g.box(PAINT, (0, 0.04, 0), (0.8, 0.08, 0.9), None, DARK)
    t = rot(X, 0.42)
    o = v3(0, 0.42, 0.05)
    col = lin(58, 98, 74)
    g.box(PAINT, o + t @ v3(0, -0.18, 0), (0.92, 0.05, 1.0), t, col)
    for x in (-0.46, 0.46):
        g.box(PAINT, o + t @ v3(x, 0.02, -0.02), (0.05, 0.42, 1.0), t, col)
        for z in (-0.3, 0.0, 0.3):
            g.box(PAINT, o + t @ v3(x * 1.07, 0.02, z), (0.04, 0.4, 0.06), t, lin(44, 74, 56))
    g.box(PAINT, o + t @ v3(0, 0.02, -0.5), (0.92, 0.42, 0.05), t, col)
    g.tube(PAINT, [v3(0, 0.08, -0.3), v3(0, 0.36, -0.36)], 0.06, 8, STEEL)
    return g


def block(seed=61):
    """A building block with a corner gone, 0.52 long."""
    g = Geo(seed)
    col = (0.86, 0.84, 0.8, 1)
    for z, w in ((-0.21, 0.09), (0.0, 0.08), (0.21, 0.09)):
        g.box("concrete", (0, 0, z), (0.26, 0.26, w), None, col)
    for x in (-0.1, 0.1):
        g.box("concrete", (x, 0, 0), (0.06, 0.26, 0.5), None, col)
    g.add(chunk(62, "concrete", 0.13, col), (0.08, 0.1, 0.24))
    return g


def cage_hoop():
    """One hoop over a car: 1 wide each way of the middle and 1 high, stretched to fit in the game."""
    g = Geo(58)
    pts = [v3(-1, -0.1, 0), v3(-1.02, 0.45, 0), v3(-0.9, 0.82, 0), v3(-0.62, 1, 0), v3(0.62, 1, 0), v3(0.9, 0.82, 0),
           v3(1.02, 0.45, 0), v3(1, -0.1, 0)]
    g.tube(PAINT, pts, 0.05, 8, YELLOW)
    for x in (-1, 1):
        g.box(PAINT, (x, -0.08, 0), (0.1, 0.12, 0.34), None, DARK)
    for p in (pts[2], pts[5]):
        g.box(PAINT, p, (0.16, 0.13, 0.16), None, BLACK)
    return g


def cage_rail():
    """Joins the hoops, 1 long, centred, along Z."""
    g = Geo(59)
    g.tube(PAINT, [v3(0, 0, -0.5), v3(0, 0, 0.5)], 0.04, 8, YELLOW)
    return g


def girder_mount():
    """Sleeve across the sills that the beam slides through."""
    g = Geo(60)
    for x in (-1, 1):
        g.box(PAINT, (x * 0.98, 0, 0), (0.18, 0.4, 0.56), None, YELLOW)
        for z in (-0.2, 0.2):
            for y in (-0.13, 0.13):
                turned(g, PAINT, [(0.03, 0), (0.03, 0.02), (0, 0.025)], 6, (x * 1.07, y, z), SIDE if x > 0 else rot(Z, np.pi / 2), STEEL)
    return g


def girder():
    """One arm of an I-beam from the origin out to +X, 1.9 long, its end torn."""
    g = Geo(63)
    col = lin(150, 58, 38)
    for y in (-0.13, 0.13):
        g.box(PAINT, (0.95, y, 0), (1.9, 0.045, 0.3), None, col)
    g.box(PAINT, (0.95, 0, 0), (1.9, 0.24, 0.045), None, col)
    for x in (0.5, 1.1, 1.7):
        g.box(PAINT, (x, 0, 0), (0.03, 0.23, 0.27), None, col)
    for k in range(3):
        g.box(PAINT, (1.55 + k * 0.13, 0.155, 0), (0.06, 0.01, 0.31), rot(Y, 0.5), YELLOW)
        g.box(PAINT, (1.55 + k * 0.13, 0, 0.026), (0.06, 0.2, 0.01), rot(Z, 0.5), YELLOW)
    return g


def rocket():
    """A demolition charge with a motor strapped to it, 1.7 long, flying to -Z."""
    g = Geo(64)
    turned(g, PAINT, [(0, 0), (0.12, 0), (0.17, 0.1), (0.13, 0.16), (0.13, 0.5)], 14, (0, 0, 0.85), FWD, IRON)
    turned(g, PAINT, [(0.13, 0), (0.27, 0.06), (0.27, 0.72), (0.2, 0.76), (0.2, 0.84), (0.09, 0.9), (0.07, 1.16), (0, 1.18)],
           16, (0, 0, 0.35), FWD, RED)
    for k in range(3):
        turned(g, PAINT, [(0.275, 0), (0.285, 0.01), (0.285, 0.08), (0.275, 0.09)], 16, (0, 0, 0.22 - k * 0.22), FWD, YELLOW if k % 2 == 0 else BLACK)
    for k in range(3):
        t = rot(Z, 2 * np.pi * k / 3)
        g.box(PAINT, t @ v3(0, 0.27, 0.62), (0.035, 0.3, 0.34), t @ rot(X, 0.35), YELLOW)
    return g


def slab(seed, size):
    """A corner of torn-up road."""
    return chunk(seed, "concrete", size, lin(96, 96, 100))


def main():
    out = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", RES))
    geo.export(out, {
        "rivet_gun": rivet_gun(), "stick": stick(), "dynamite_rack": dynamite_rack(), "ball": ball(), "link": link(),
        "winch": winch(), "magnet": magnet(), "mixer": mixer(), "breaker_frame": breaker_frame(),
        "breaker_ram": breaker_ram(), "breaker_rod": breaker_rod(), "slab": slab(41, 0.3),
        "saw_frame": saw_frame(), "saw_disc": saw_disc(), "hook_gun": hook_gun(), "hook": hook(), "thumper": thumper(),
        "thumper_foot": thumper_foot(), "tipper": tipper(), "block": block(), "cage_hoop": cage_hoop(),
        "cage_rail": cage_rail(), "girder_mount": girder_mount(), "girder": girder(), "rocket": rocket(),
        "pallet": pallet(), "scrap_a": scrap(21), "scrap_b": scrap(22), "scrap_c": scrap(24),
        "chunk_a": chunk(31, "rubble", 0.42, geo.WHITE), "chunk_b": chunk(32, "concrete", 0.36, geo.WHITE),
        "chunk_c": chunk(33, "rubble", 0.3, geo.WHITE),
    }, RES)


if __name__ == "__main__":
    main()
