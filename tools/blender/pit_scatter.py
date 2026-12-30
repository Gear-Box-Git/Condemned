"""Where loose rocks, dry grass and marker posts stand, as scatter.json for dressing.gd.
Worked out here because the heights of the ground are known here."""
import json
import os

import numpy as np

import pit_rocks
from pit_line import noise
from pit_terrain import RIM, ROAD, SEAM, TOPS, face, ground

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "maps", "blast_pit", "scatter.json")
# Kept clear: x, z, radius.
CLEAR = [(-10, 8, 11), (-14, 16, 8), (-46, -4, 11), (56.2, -5.3, 5), (51.7, 17, 5), (47, 39, 5), (43, 58, 11), (22, 6, 6)]


def level(x, z):
    """Height of open ground anywhere in the pit, or None on a face."""
    u, lat = RIM.project(np.array([x]), np.array([z]))
    q = -float(lat[0])
    if q < SEAM:
        return float(ground(np.array([x]), np.array([z]))[0])
    foot = [float(face(k, u)[0]) for k in range(4)]
    base = float(RIM.point(u)[0, 1])
    y = base
    for k in range(4):
        if TOPS[k] <= base + 0.3:
            continue
        if q > foot[k] + 3.4:
            y = TOPS[k]
        elif q > foot[k] - 1.2:
            return None
    return y


def far_from(x, z, path, reach):
    if any(np.hypot(x - a, z - b) < r for a, b, r in CLEAR):
        return False
    return np.hypot(path[:, 0] - x, path[:, 1] - z).min() > reach


def write():
    r = np.random.default_rng(77)
    w = pit_rocks.way()
    t = np.linspace(0, 1, 12)[:, None]
    path = np.vstack([a + (b - a) * t for a, b in zip(w, w[1:])])[:, [0, 2]]
    rocks, grass, posts = [], [], []

    def rock(x, y, z, size):
        rocks.append([int(r.integers(0, 7)), round(x, 2), round(y - size * 0.18, 2), round(z, 2), round(float(r.uniform(0, 6.28)), 2), round(size, 2)])

    # A broken line of stones either side of the road, as haul roads have.
    s = 0.0
    while s < ROAD.length:
        for side in (-1, 1):
            if r.random() < 0.72:
                at = ROAD.point(s + r.uniform(-0.8, 0.8), side * r.uniform(7.3, 8.3))
                gone = side > 0 and 14 < s < 50 or side > 0 and 172 < s < 192
                if not gone:
                    rock(at[0], at[1] + (0.3 if side > 0 and at[1] > 2 else 0.0), at[2], float(r.uniform(0.16, 0.46)))
        s += 1.9
    for k in range(int(ROAD.length / 13)):
        for side in (-1, 1):
            s = k * 13.1 + 4 * (side > 0)
            if side > 0 and (12 < s < 52 or 172 < s < 192):
                continue
            posts.append([round(s, 1), side])
    tries = 0
    while len(rocks) < 900 and tries < 9000:
        tries += 1
        x, z = r.uniform(-150, 150), r.uniform(-120, 115)
        _, lat = ROAD.project(np.array([x]), np.array([z]))
        lat = abs(float(lat[0]))
        if lat < 9.8:
            continue
        size = float(0.18 + r.random() ** 3.0 * (1.9 if lat > 15 else 0.35))
        y = level(x, z)
        if y is None or not far_from(x, z, path, 5.0 + size):
            continue
        # Most lie in drifts.
        if noise(x / 13, z / 13, 0, 5, 2) < -0.05 and r.random() < 0.7:
            continue
        rock(x, y, z, size)
    tries = 0
    while len(grass) < 1100 and tries < 20000:
        tries += 1
        x, z = r.uniform(-120, 120), r.uniform(-90, 95)
        _, lat = ROAD.project(np.array([x]), np.array([z]))
        if abs(float(lat[0])) < 8.6 or noise(x / 11, z / 11, 0, 6, 3) < 0.18:
            continue
        y = level(x, z)
        if y is None or not far_from(x, z, path, 3.6):
            continue
        grass.append([0 if r.random() < 0.985 else 1, round(x, 2), round(y - 0.02, 2), round(z, 2), round(float(r.uniform(0, 6.28)), 2), round(float(r.uniform(0.7, 1.5)), 2)])
    with open(OUT, "w") as f:
        json.dump({"about": "Written by tools/blender/pit_scatter.py", "rocks": rocks, "grass": grass, "posts": posts}, f, separators=(",", ":"))
    print("%d rocks, %d tufts, %d posts" % (len(rocks), len(grass), len(posts)))
