"""Boulders, scree and the landslide's plan. Besides rocks.glb this writes layout.json:
where each boulder stands before the slide and where it ends up, and the way down the scree.
Nothing in it is random at play time."""
import json
import os

import bmesh
import numpy as np

import pit_terrain
from geo import Geo, WHITE, rot, unit, v3
from pit_line import noise, smooth
from pit_terrain import ROAD, Sheet, ground, lattice, shade

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "maps", "blast_pit", "layout.json")
BENCH = 21.0
# Boulders stop at these edges of the lane: metres of lap, side they lie on, metres across.
ISLANDS = [(37.5, 46.5, -1, -0.7), (51.5, 60.5, 1, 0.7), (67.0, 76.5, -1, -0.7)]
# Down the scree: distance and metres across while on the road, then places on the ground.
WAY = [(28.0, 2.6), (32.0, 4.0), (35.5, 5.6), (39.5, 8.0)]
FREE = [(-19.0, -31.6, 8.1), (-9.0, -24.2, 5.4), (3.0, -17.5, 2.7), (15.0, -12.0, 0.9), (27.0, -8.5, 0.15),
        (38.0, -5.6, 0.0), (49.0, -1.0, 0.0), (57.5, 6.2, 0.0), (61.8, 13.6, 0.3)]
BACK = [(185.5, 2.6), (193.0, 0.4)]


def boulder(seed, size, parts=2, bevel=0.05):
    """Angular broken rock about `size` (half extents) metres."""
    r = np.random.default_rng(seed)
    g = Geo(seed)
    size = np.asarray(size, dtype=np.float64)
    for k in range(parts):
        scale = 1.0 if k == 0 else r.uniform(0.5, 0.72)
        at = v3(0, 0, 0) if k == 0 else unit(r.normal(0, 1, 3) * (1, 0.5, 1)) * size * 0.48
        bm = bmesh.new()
        pts = np.array([unit(q) for q in r.normal(0, 1, (15, 3))]) * r.uniform(0.82, 1.08, (15, 1))
        turn = rot(r.normal(0, 1, 3), r.uniform(0, 0.5))
        for q in pts:
            bm.verts.new(tuple(at + turn @ (q * size * scale)))
        res = bmesh.ops.convex_hull(bm, input=bm.verts[:])
        loose = [v for v in bm.verts if not v.link_faces]
        bmesh.ops.delete(bm, geom=loose, context="VERTS")
        bmesh.ops.dissolve_limit(bm, angle_limit=0.16, verts=bm.verts[:], edges=bm.edges[:])
        if bevel:
            bmesh.ops.bevel(bm, geom=bm.edges[:], offset=float(size.mean() * bevel), segments=1, affect="EDGES", clamp_overlap=True)
        # Nothing broken is quite flat.
        if parts > 1:
            bmesh.ops.triangulate(bm, faces=bm.faces[:])
            for v in bm.verts:
                q = np.array(v.co)
                d = noise(q[0] * 0.9 + seed, q[1] * 1.7, q[2] * 0.9, seed, 2)
                v.co = tuple(q * (1 + 0.05 * float(d)))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        tone = r.uniform(0.86, 1.06)
        g.add_bmesh(bm, "boulder", (tone, tone * 0.985, tone * 0.97, 1.0))
        bm.free()
    return g


def way():
    """The branch as points: on the road, down the scree, over the floor, back to the road."""
    pts = [ROAD.point(s, lat) for s, lat in WAY]
    pts += [v3(x, max(y, float(ground(x, z))), z) for x, z, y in FREE]
    pts += [ROAD.point(s, lat) for s, lat in BACK]
    return np.array(pts)


def scree_top(x, z):
    """Height of the poured rock at places on the ground, and how far each is from the way down."""
    pts = way()[1:9]
    t = np.linspace(0, 1, 40)
    path = np.vstack([a + (b - a) * t[:, None] for a, b in zip(pts, pts[1:])])
    d = np.hypot(x[:, None] - path[None, :, 0], z[:, None] - path[None, :, 2])
    spread = 4.4 + 1.2 * noise(x / 5, z / 5, 0, 91, 2)[:, None]
    y = (path[None, :, 1] - 0.62 * np.maximum(d - spread, 0)).max(1)
    off = d.min(1)
    side = smooth(3.4, 6.5, off)
    y = y - 0.9 * np.maximum(off - 10.0, 0)
    y = y + side * (0.55 * noise(x / 1.9, z / 1.9, 0, 92, 3) + 0.2) + 0.05 * noise(x / 1.3, z / 1.3, 0, 93, 2)
    s, lat = ROAD.project(x, z)
    deck = ROAD.point(s)[:, 1]
    # Meets the road flush, and never lies on it.
    y = np.where(lat < 9.5, np.minimum(y, deck + 0.02 + 0.10 * side), y)
    return np.where(lat < 6.8, deck - 0.4, y), side, lat


def scree():
    """A ramp of broken rock poured down the drop, smooth enough to drive in the middle."""
    xs, zs = np.arange(-46, 34, 0.9), np.arange(-44, 2, 0.9)
    x, z = np.meshgrid(xs, zs)
    x, z = x.ravel(), z.ravel()
    y, side, lat = scree_top(x, z)
    under = pit_terrain.floor_height(x, z)
    show = (y > under - 1.6) & (lat > 5.6)
    tri = lattice(len(zs), len(xs), flip=True)
    tri = tri[show[tri].all(1)]
    near = np.clip(0.45 + 0.6 * side, 0, 1)
    return Sheet(np.stack([x, y, z], -1), np.stack([x, z], -1), tri, "pit_ground", shade(x, z, near))


def lane(s):
    """Middle of the way through the boulder field."""
    lo, hi = np.full(np.shape(s), -6.0), np.full(np.shape(s), 6.0)
    for a, b, side, edge in ISLANDS:
        w = smooth(a - 5, a - 1, s) * (1 - smooth(b + 1, b + 5, s))
        if side < 0:
            lo = lo + (edge - lo) * w
        else:
            hi = hi + (edge - hi) * w
    return lo, hi


def rubble():
    """Broken stone over the ledge: a skin in the lane, heaped under the boulders."""
    s, lat = np.arange(33.0, 82.5, 0.65), np.arange(-9.9, 9.61, 0.65)
    ss, ll = np.meshgrid(s, lat, indexing="ij")
    lo, hi = lane(ss)
    p = ROAD.point(ss, ll)
    out = np.maximum(lo - ll, ll - hi)
    ends = smooth(33.0, 37.0, ss) * (1 - smooth(78.0, 82.3, ss))
    deep = smooth(-0.2, 2.6, out) * ends
    n = noise(p[..., 0] / 1.7, p[..., 2] / 1.7, 0, 81, 3)
    crown = 0.08 * np.clip(1 - np.abs(ll) / 6.6, 0, 1)
    p[..., 1] += crown + deep * (0.6 + 0.45 * n) + ends * 0.05 * (1 + noise(p[..., 0] / 0.9, p[..., 2] / 0.9, 0, 82, 2)) - 0.09 * (1 - ends) - 0.02
    p[..., 1] += 2.0 * smooth(-7.4, -9.9, ll) * ends
    # The drop side falls away, and the way down starts at s = 38.
    gate = smooth(28, 36, ss) * (1 - smooth(46.5, 50.5, ss))
    p[..., 1] -= smooth(7.0, 9.6, ll) * (0.5 + 0.8 * gate) + 0.25 * gate * smooth(5.0, 7.0, ll) + 1.6 * smooth(7.9, 9.4, ll) * (1 - gate)
    near = np.clip(0.42 + 0.7 * deep, 0, 1)
    return Sheet(p.reshape(-1, 3), np.stack([p[..., 0], p[..., 2]], -1).reshape(-1, 2),
                 lattice(len(s), len(lat)), "pit_ground", shade(p[..., 0], p[..., 2], near).reshape(-1, 4))


def rests(r):
    """[place, radius, kind] of every big boulder once it is down."""
    out = []
    for a, b, side, edge in ISLANDS:
        rows = [(edge + side * 1.5, 1.35, 3), (edge + side * 3.8, 2.4, 3), (edge + side * 5.6, 1.5, 3), (edge + side * 7.6, 2.3, 2)]
        for across, size, count in rows:
            for k in range(count):
                rad = size * r.uniform(0.82, 1.12)
                s = a + 1.2 + (b - a - 2.4) * (k + 0.5) / count + r.uniform(-0.4, 0.4)
                lat = across + r.uniform(-0.3, 0.3)
                # The front row may touch the lane's edge but not cross it.
                lat = side * max(side * lat, side * edge + rad * 1.06)
                p = ROAD.point(s, lat)
                out.append([p + v3(0, rad * r.uniform(0.55, 0.8) + (0.5 if size == 1.5 else 0.0), 0), rad, "road"])
    path = way()[4:10]
    for k in range(15):
        i = r.integers(0, len(path) - 1)
        t = r.random()
        q = path[i] * (1 - t) + path[i + 1] * t
        d = unit((path[i + 1] - path[i]) * (1, 0, 1))
        side = -1 if k % 2 else 1
        rad = r.uniform(0.9, 2.2)
        q = q + np.cross(d, v3(0, 1, 0)) * side * (4.3 + rad + r.uniform(0, 3.0))
        s, lat = ROAD.project(q[0], q[2])
        if lat < 10.5:
            continue
        x, z = np.array([q[0]]), np.array([q[2]])
        over = max(float(scree_top(x, z)[0][0]), float(ground(x, z)[0]))
        out.append([v3(q[0], over + rad * 0.45, q[2]), rad, "scree"])
    return out


def homes(r, count):
    """Stacked on the bench over the road, three high."""
    out = []
    for y, us, qs in ((0, np.arange(36, 77, 5.0), (12.6, 17.2, 21.8)), (3.2, np.arange(39, 74, 5.2), (13.6, 18.6)),
                      (6.4, np.arange(43, 70, 5.6), (15.0, 19.6)), (9.4, np.arange(49, 64, 5.8), (17.0,))):
        for u in us:
            for q in qs:
                out.append((u + r.uniform(-0.6, 0.6), q + r.uniform(-0.5, 0.5), y))
    return out[:count] if len(out) > count else out


def slide():
    r = np.random.default_rng(5150)
    down = rests(r)
    slots = homes(r, 999)
    models, plan, placed = {}, [], []
    free = list(range(len(slots)))
    # Those that travel furthest come from the front and the top.
    order = sorted(range(len(down)), key=lambda i: -ROAD.project(down[i][0][0], down[i][0][2])[1])
    chosen = []
    for i in order:
        p, rad, kind = down[i]
        s = float(ROAD.project(p[0], p[2])[0])
        best = min(free, key=lambda k: abs(slots[k][0] - s) * 0.5 + slots[k][1] * 0.8 - slots[k][2] * 0.4)
        free.remove(best)
        chosen.append((slots[best], i))
    # Set down from the bottom up, each on whatever is already there.
    for (u, q, y), i in sorted(chosen, key=lambda c: c[0][2]):
        p, rad, kind = down[i]
        name = "b_%02d" % len(plan)
        models[name] = boulder(700 + i, rad * r.uniform(0.86, 1.14, 3) * (1.05, 0.88, 1.0))
        home = ROAD.point(u, -q)
        high = BENCH + rad * 0.62
        for other, size in placed:
            reach, apart = (rad + size) * 0.80, np.hypot(home[0] - other[0], home[2] - other[2])
            if apart < reach:
                high = max(high, other[1] + np.sqrt(reach**2 - apart**2))
        home[1] = high
        placed.append((home, rad))
        axis = ROAD.t[int(u) % len(ROAD.t)]
        plan.append(dict(
            name=name, radius=round(rad, 3), home=[round(float(c), 3) for c in home], rest=[round(float(c), 3) for c in p],
            yaw=round(float(r.uniform(0, 6.28)), 3), axis=[round(float(c), 3) for c in unit(axis + r.normal(0, 0.25, 3))],
            turns=round(float(r.uniform(3.5, 7.5)), 2), start=round(0.35 + (q - 12) * 0.13 + float(r.uniform(0, 0.45)), 3), kind=kind))
    # What is left of the stack never moves.
    stay = []
    for k in free:
        u, q, y = slots[k]
        if y > 1 or q < 14:
            continue
        home = ROAD.point(u, -q - 2.5)
        stay.append([round(float(home[0]), 2), round(BENCH + 0.8, 2), round(float(home[2]), 2), round(float(r.uniform(1.8, 3.2)), 2)])
    branch = [[round(float(c), 2) for c in p] for p in way()]
    with open(OUT, "w") as f:
        json.dump({"about": "Written by tools/blender/pit_rocks.py", "way_down": branch,
                   "islands": [list(i) for i in ISLANDS], "boulders": plan, "stay": stay}, f, indent=1)
    print("%d boulders move, %d stay" % (len(plan), len(stay)))
    return models


def make():
    import pit_scatter
    pit_scatter.write()
    out = slide()
    out["scree"] = scree()
    out["rubble"] = rubble()
    for k in range(7):
        r = np.random.default_rng(900 + k)
        out["rock_%d" % k] = boulder(900 + k, r.uniform(0.75, 1.2, 3) * (1.1, 0.72, 1.0))
    for k in range(4):
        r = np.random.default_rng(930 + k)
        out["chip_%d" % k] = boulder(930 + k, r.uniform(0.7, 1.3, 3) * (0.24, 0.15, 0.2), 1, 0)
    return out
