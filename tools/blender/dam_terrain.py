"""Spillway's valley: one height field round the road, cut where the flood changes it.
`land` stays for good. `meadow` ends up under deep water. `bank` carries the low road and
is washed away with it."""
import json
import os

import bpy
import numpy as np

from dam_line import FLOOD, LAKE, RIVER, WASHED, noise, road, smooth

ROAD = road()
FLOOR = -1.35
HALL = (46.0, -2.0)
PYLON = (-48.6, 6.6)
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "maps", "spillway", "scatter.json")


class Sheet:
    """An indexed mesh with smooth normals. Takes the place of a geo.Geo in geo.export()."""

    def __init__(self, p, tri, normal, colour, mat="meadow"):
        self.p, self.tri, self.n, self.c, self.mat = p, tri, normal, colour, mat

    def __len__(self):
        return len(self.tri)

    def to_object(self, name):
        used, tri = np.unique(self.tri, return_inverse=True)
        tri = tri.reshape(-1, 3)
        p, n, c = self.p[used], self.n[used], self.c[used]
        me = bpy.data.meshes.new(name)
        me.vertices.add(len(p))
        me.vertices.foreach_set("co", np.stack([p[:, 0], -p[:, 2], p[:, 1]], -1).ravel())
        me.loops.add(tri.size)
        me.loops.foreach_set("vertex_index", tri.ravel())
        me.polygons.add(len(tri))
        me.polygons.foreach_set("loop_start", np.arange(len(tri)) * 3)
        layer = me.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
        layer.data.foreach_set("color", c[tri.ravel()].ravel())
        me.color_attributes.active_color = layer
        me.color_attributes.render_color_index = 0
        me.uv_layers.new(name="UVMap").data.foreach_set("uv", np.stack([p[:, 0], 1 - p[:, 2]], -1)[tri.ravel()].ravel())
        me.materials.append(bpy.data.materials.get(self.mat) or bpy.data.materials.new(self.mat))
        me.update()
        me.polygons.foreach_set("use_smooth", np.ones(len(tri), bool))
        me.normals_split_custom_set_from_vertices(np.stack([n[:, 0], -n[:, 2], n[:, 1]], -1))
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        return ob


def soft(x, k):
    return k * np.logaddexp(0, x / k)


def river_x(z):
    """The outflow runs straight out under the road, then wanders."""
    return 9.0 * np.sin((np.maximum(z, 58.0) - 58.0) / 34.0)


def natural(x, z):
    """The valley before anyone built in it."""
    w = 44.0 + 17.0 * smooth(-22.0, 4.0, z) + 26.0 * smooth(40.0, 110.0, z) + 12.0 * smooth(-40.0, -90.0, z)
    w = w + 7.0 * noise(z / 60.0, np.sign(x) * 9.0, 3, 2)
    h = 0.37 * soft(np.abs(x) - w, 5.0)
    h = 46.0 * np.tanh(h / 46.0)
    rise = smooth(2.0, 14.0, h)
    y = FLOOR + h + rise * (3.2 * noise(x / 46.0, z / 46.0, 11, 4) + 0.8 * noise(x / 11.0, z / 11.0, 17, 3))
    y = y + 0.22 * noise(x / 13.0, z / 13.0, 21, 3)
    y = y + 34.0 * smooth(-150.0, -240.0, z) + 26.0 * smooth(190.0, 290.0, z) * smooth(8.0, 60.0, np.abs(x - river_x(z)))
    # Level ground for the turbine hall and the pylon's feet.
    for (cx, cz), hx, hz, level in ((HALL, 13.0, 8.5, -0.12), (PYLON, 4.6, 4.6, 0.35)):
        k = 1 - smooth(0.0, 7.0, np.maximum(np.maximum(np.abs(x - cx) - hx, np.abs(z - cz) - hz), 0))
        y = y * (1 - k) + level * k
    d = np.abs(x - river_x(z))
    bed = RIVER - 1.7 + 0.72 * np.maximum(d - 3.6, 0) + 0.3 * noise(x / 4.0, z / 4.0, 31, 2)
    bed = np.where(z < -13.0, 99.0, bed)
    return np.minimum(y, bed)


def ground(x, z):
    """Natural ground cut and filled so the road has a bed. On the crest there is a dam instead."""
    x, z = np.asarray(x, dtype=np.float64), np.asarray(z, dtype=np.float64)
    y = natural(x, z)
    # Beside the road its own height counts; further out, the nearest banks of all of it.
    p = ROAD.p[~((np.abs(ROAD.p[:, 0]) < 59.0) & (ROAD.p[:, 2] < 0))]
    fill, cut = np.full(x.shape, -99.0), np.full(x.shape, 999.0)
    for q in p:
        far = np.maximum(np.hypot(x - q[0], z - q[2]) - 8.6, 0)
        fill = np.maximum(fill, q[1] - 0.22 - far * 0.52)
        cut = np.minimum(cut, q[1] - 0.22 + far * 0.46)
    s, lat = ROAD.project(x, z)
    d = np.abs(lat)
    bed = ROAD.point(s)[..., 1] - 0.22
    dam = (np.abs(x) < 59.0) & (z < 0)
    k = np.where(dam, 1.0, smooth(8.6, 15.0, d))
    beyond = np.maximum(d - 8.6, 0)
    fill = (bed - beyond * 0.52) * (1 - k) + fill * k
    cut = (bed + beyond * 0.46) * (1 - k) + cut * k
    # Ragged earthworks, not a ruled slope.
    wob = 0.5 * noise(x / 7.0, z / 7.0, 41, 3) * smooth(9.0, 14.0, d)
    y = np.maximum(np.minimum(y, cut + wob), fill + wob)
    # The water still gets under the bridge.
    d = np.abs(x)
    bed = RIVER - 1.7 + 0.95 * np.maximum(d - 3.9, 0)
    return np.where((z > 15.0) & (z < 58.0), np.minimum(y, np.where(d < 6.9, bed, 99.0)), y)


def axis(lo, a, b, hi, fine):
    out = list(np.arange(a, b + 0.01, fine))
    for end, sign in ((lo, -1), (hi, 1)):
        at, step = (a, fine) if sign < 0 else (out[-1], fine)
        more = []
        while (at - end) * sign < 0:
            step = min(step * 1.16, 14.0)
            at += sign * step
            more.append(at)
        out = more[::-1] + out if sign < 0 else out + more
    return np.array(out)


def make():
    xs, zs = axis(-290, -106, 106, 290, 1.5), axis(-280, -34, 74, 330, 1.5)
    x, z = np.meshgrid(xs, zs)
    x, z = x.ravel(), z.ravel()
    y = ground(x, z)
    p = np.stack([x, y, z], -1)
    c = len(xs)
    i, j = np.mgrid[0:len(zs) - 1, 0:c - 1]
    a = (i * c + j).ravel()
    tri = np.concatenate([np.stack([a, a + c, a + 1], -1), np.stack([a + 1, a + c, a + c + 1], -1)])
    f = np.cross(p[tri[:, 1]] - p[tri[:, 0]], p[tri[:, 2]] - p[tri[:, 0]])
    n = np.zeros_like(p)
    for k in range(3):
        np.add.at(n, tri[:, k], f)
    n /= np.linalg.norm(n, axis=1)[:, None]
    _, lat = ROAD.project(x, z)
    shoulder = 1 - smooth(6.6, 10.0, np.abs(lat) + 1.4 * noise(x / 5, z / 5, 51, 3))
    shoulder = shoulder * ~((np.abs(x) < 59) & (z < 0))
    pad = 1 - smooth(0, 4, np.maximum(np.abs(x - HALL[0]) - 12, np.abs(z - HALL[1]) - 8) + noise(x / 4, z / 4, 57, 2) * 2)
    lakeside = np.exp(-np.maximum(y - LAKE, 0) / 0.7) * (z < -24)
    river = np.exp(-np.maximum(y - RIVER, 0) / 0.35) * (z > -24)
    wet = np.clip(np.where(z < -24, lakeside, river), 0, 1)
    # Red is bare earth and gravel, green is wet.
    col = np.stack([np.clip(np.maximum(shoulder, pad), 0, 1), wet, np.zeros_like(y), np.ones_like(y)], -1)
    mid = p[tri].mean(1)
    low = p[tri][:, :, 1].min(1) < FLOOD - 0.25
    downstream = mid[:, 2] > -20
    bank = (np.abs(mid[:, 0]) < WASHED) & (mid[:, 2] > 20) & (mid[:, 2] < 54)
    meadow = low & downstream & ~bank
    # Nothing is seen of the lake's floor or the ground under the dam.
    sunk = (p[tri][:, :, 1].max(1) < LAKE - 2.5) & (mid[:, 2] < -27)
    land = ~bank & ~meadow & ~sunk
    return {name: Sheet(p, tri[pick], n, col) for name, pick in (("land", land), ("meadow", meadow), ("bank", bank))}


def scatter():
    from scipy.interpolate import RegularGridInterpolator

    r = np.random.default_rng(41)
    gx, gz = np.arange(-204, 205, 1.5), np.arange(-194, 205, 1.5)
    look = RegularGridInterpolator((gx, gz), ground(*np.meshgrid(gx, gz, indexing="ij")))
    out = {"tree": [], "shrub": [], "grass": [], "rock": [], "reed": []}

    def ok(x, z, reach):
        s, lat = ROAD.project(np.array([x]), np.array([z]))
        if abs(lat[0]) < reach:
            return False
        if -34 < z < -9 and abs(x) < 62:  # the dam and its foot
            return False
        if abs(x - HALL[0]) < 14 and abs(z - HALL[1]) < 10 or np.hypot(x - PYLON[0], z - PYLON[1]) < 6:
            return False
        # Where the tower and the thrown roof come across.
        return not (-82 < x < -49 and 2 < z < 27) and not (58 < x < 84 and -8 < z < 26)

    def put(kind, x, z, size, sink=0.0, which=0):
        y = float(look((x, z)))
        out[kind].append([which, round(float(x), 2), round(y - sink, 2), round(float(z), 2), round(float(r.uniform(0, 6.283)), 2), round(float(size), 2)])
        return y

    def dry(x, z, over=0.4):
        y = float(look((x, z)))
        return y > (LAKE if z < -20 else RIVER) + over, y

    while len(out["tree"]) < 210:
        x, z = r.uniform(-200, 200), r.uniform(-190, 200)
        near = abs(x) < 100 and -40 < z < 75
        if (near and r.random() < 0.82) or not ok(x, z, 17.0) or noise(x / 40, z / 40, 61, 2) < (-0.05 if near else 0.02):
            continue
        good, y = dry(x, z, 1.0)
        if good and not (z > -20 and y < FLOOD + 0.8 and near and abs(x) < 34):
            put("tree", x, z, r.uniform(0.95, 1.6), 0.15, int(r.integers(0, 2)))
    while len(out["shrub"]) < 170:
        x, z = r.uniform(-130, 130), r.uniform(-90, 120)
        if ok(x, z, 11.0) and dry(x, z, 0.5)[0] and noise(x / 22, z / 22, 63, 2) > 0.05:
            put("shrub", x, z, r.uniform(0.6, 1.35), 0.1)
    n = 0
    while n < 5200:
        x, z = r.uniform(-112, 112), r.uniform(-32, 92)
        if r.random() < 0.25:  # verges
            q = ROAD.point(r.uniform(0, ROAD.length), r.choice([-1, 1]) * r.uniform(7.6, 13.0))
            x, z = q[0], q[2]
        if noise(x / 9, z / 9, 65, 3) < -0.1 or not ok(x, z, 7.4) or not dry(x, z, 0.25)[0]:
            continue
        put("grass", x, z, r.uniform(0.75, 1.7), 0.03, int(r.integers(0, 2)))
        n += 1
    for z in np.arange(-10, 120, 0.33):
        for side in (-1, 1):
            if r.random() < 0.5 and not 26 < z < 45:
                x = river_x(z) + side * r.uniform(5.2, 7.2)
                if dry(x, z, 0.02)[0]:
                    put("reed", x, z, r.uniform(1.2, 2.2), 0.05, int(r.integers(0, 2)))
    # Stone along the lake, where the road climbs beside it, and round the outflow.
    n = 0
    while n < 420:
        side = r.choice([-1, 1])
        x, z = side * r.uniform(58, 104), r.uniform(-44, -26)
        y = float(look((x, z)))
        if LAKE - 0.9 < y < LAKE + 1.0 and ok(x, z, 8.6):
            put("rock", x, z, r.uniform(0.35, 1.1), 0.15, int(r.integers(0, 5)))
            n += 1
    for k in range(110):
        z = r.uniform(-12, 24)
        put("rock", r.choice([-1, 1]) * r.uniform(4.6, 7.0), z, r.uniform(0.3, 0.9), 0.15, int(r.integers(0, 5)))
    with open(os.path.normpath(OUT), "w") as f:
        json.dump(out, f, separators=(",", ":"))
    print("scatter", {k: len(v) for k, v in out.items()})
