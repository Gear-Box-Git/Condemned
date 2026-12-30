"""The pit itself: floor, road ledge, benches and blasted faces, all built round the road.
Going outward the ground steps up at FACE(k) metres from the rim line to TOPS[k]."""
import bpy
import numpy as np

import pit_line
from pit_line import blocks, noise, smooth

TOPS = [10.0, 21.0, 31.0, 41.0]
LEDGE = 9.0  # where the high road's inner edge drops to the floor
SEAM = 9.4  # the floor grid ends and the benches begin
ROAD = pit_line.road()
RIM = pit_line.rim()


class Sheet:
    """An indexed mesh with smooth normals, for ground too big to build face by face.
    Takes the place of a geo.Geo in geo.export()."""

    def __init__(self, p, uv, tri, mat, col=None, sharp=False):
        self.p, self.uv, self.tri, self.mat = np.asarray(p), np.asarray(uv), np.asarray(tri), mat
        self.col = np.ones((len(self.p), 4)) if col is None else col
        self.sharp = sharp

    def __len__(self):
        return len(self.tri)

    def normals(self):
        a, b, c = [self.p[self.tri[:, k]] for k in range(3)]
        f = np.cross(b - a, c - a)
        n = np.zeros_like(self.p)
        for k in range(3):
            np.add.at(n, self.tri[:, k], f)
        return n / np.maximum(np.linalg.norm(n, axis=1), 1e-9)[:, None]

    def to_object(self, name):
        used = np.unique(self.tri)
        new = np.zeros(len(self.p), int)
        new[used] = np.arange(len(used))
        n, p, uv, col, tri = self.normals()[used], self.p[used], self.uv[used], self.col[used], new[self.tri]
        me = bpy.data.meshes.new(name)
        me.vertices.add(len(p))
        me.vertices.foreach_set("co", np.stack([p[:, 0], -p[:, 2], p[:, 1]], -1).ravel())
        me.loops.add(tri.size)
        me.loops.foreach_set("vertex_index", tri.ravel())
        me.polygons.add(len(tri))
        me.polygons.foreach_set("loop_start", np.arange(len(tri)) * 3)
        me.uv_layers.new(name="UVMap").data.foreach_set("uv", np.stack([uv[:, 0], 1 - uv[:, 1]], -1)[tri.ravel()].ravel())
        layer = me.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
        layer.data.foreach_set("color", col[tri.ravel()].ravel())
        me.color_attributes.active_color = layer
        me.color_attributes.render_color_index = 0
        me.materials.append(bpy.data.materials.get(self.mat) or bpy.data.materials.new(self.mat))
        me.update()
        if not self.sharp:
            me.polygons.foreach_set("use_smooth", np.ones(len(tri), bool))
            me.normals_split_custom_set_from_vertices(np.stack([n[:, 0], -n[:, 2], n[:, 1]], -1))
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        return ob


def lattice(rows, cols, wrap=False, flip=False):
    """Triangles of a rows by cols grid of points."""
    i, j = np.mgrid[0:rows - 1, 0:cols if wrap else cols - 1]
    a, b = i * cols + j, i * cols + (j + 1) % cols
    c, d = a + cols, b + cols
    t = np.concatenate([np.stack([a, b, c], -1).reshape(-1, 3), np.stack([b, d, c], -1).reshape(-1, 3)])
    return t[:, ::-1] if flip else t


def climb(u):
    """How high the road is beside the rim at u, 0 to 1."""
    return RIM.point(u)[..., 1] / pit_line.TOP


def face(k, u):
    """Metres outward from the rim line to the foot of face k."""
    c = climb(u)
    p = RIM.point(u)
    north = np.clip(-RIM.right(u)[..., 2] * -1.0, 0, 1)
    wob = noise(p[..., 0] / 24, p[..., 2] / 24, 0, 40 + k, 3)
    fine = noise(p[..., 0] / 6, p[..., 2] / 6, 0, 50 + k, 2)
    ledge = smooth(0.35, 0.97, c)
    # A bay in the south-east for the conveyor's spoil heap.
    bay = np.exp(-((p[..., 0] - 44.0) / 22.0) ** 2) * smooth(0, 20, p[..., 2])
    f1 = 25.0 - 12.0 * smooth(0.0, 0.7, c) + 2.2 * wob + 17.0 * bay
    f2 = 11.0 * bay + (45.0 * (1 - ledge) + 10.0 * ledge) + wob * (1 - ledge) * 3.0 + (0.4 + 0.5 * wob) * ledge
    f3 = f2 + 17.0 + 4.0 * ledge * north + 3.0 * wob
    f4 = f3 + 17.0 + 3.5 * wob
    return [f1, f2, f3, f4][k] + 0.7 * fine * (1 - ledge if k == 1 else 1.0)


def floor_height(x, z):
    """Of the ground inside the rim, road bed included."""
    s, lat = ROAD.project(x, z)
    r = ROAD.point(s)[..., 1]
    rough = noise(x / 7, z / 7, 0, 11, 3) * 0.16 * smooth(9, 16, np.abs(lat)) + noise(x / 30, z / 30, 0, 12, 2) * 0.2 * smooth(12, 24, np.abs(lat))
    # Where the drop is sheer the grid hides well behind the rock face.
    sheer = smooth(0.8, 2.2, r)
    down = LEDGE + 1.1 - 1.7 * sheer
    width = 1.2 + 9.0 * (1 - smooth(0.6, 3.0, r))
    inner = r * (1 - smooth(down - (width - 1.2) * 0.4, down + width, lat))
    y = np.where(lat > 0, inner, r) + rough * (1 - smooth(0.5, 3, r) * (np.abs(lat) < 12))
    bed = 0.25 * (1 - smooth(6.6, 7.5, np.abs(lat)))
    return y - bed


def ground(x, z):
    """Without the road bed: what a thing standing there rests on."""
    x, z = np.asarray(x, dtype=np.float64), np.asarray(z, dtype=np.float64)
    _, lat = ROAD.project(x, z)
    return floor_height(x, z) + 0.25 * (1 - smooth(6.6, 7.5, np.abs(lat)))


def shade(x, z, near):
    """Vertex colour for pit_ground: red is loose rock, 1 for none; green darkens."""
    loose = 1 - np.clip(near, 0, 1)
    return np.stack([loose, 1 - 0.25 * np.clip(near, 0, 1), np.ones_like(loose), np.ones_like(loose)], -1)


def floor():
    xs, zs = np.arange(-96, 90, 1.15), np.arange(-60, 62, 1.15)
    x, z = np.meshgrid(xs, zs)
    x, z = x.ravel(), z.ravel()
    y = floor_height(x, z)
    s, lat = ROAD.project(x, z)
    r = ROAD.point(s)[:, 1]
    near = np.exp(-np.maximum(lat - LEDGE - 1, 0) / 2.5) * (lat > LEDGE) * smooth(1, 4, r)
    y = y + near * 0.5 * (0.6 + noise(x / 2.2, z / 2.2, 0, 14, 2))
    out = -RIM.project(x, z)[1]
    t = lattice(len(zs), len(xs), flip=True)
    t = t[(out[t].min(1) < SEAM)]
    return Sheet(np.stack([x, y, z], -1), np.stack([x, z], -1), t, "pit_ground", shade(x, z, near))


def ring(n):
    return np.arange(n) / n * RIM.length


def benches():
    """Flat ground between the faces, and the desert past the last one."""
    out = []
    n = 420
    u = ring(n)
    foot = [face(k, u) for k in range(4)]
    base = RIM.point(u)[:, 1]
    spans = [(np.full(n, SEAM - 1.2), foot[0] + 1.6, base, 6)]
    spans += [(foot[k] + 0.6 + (TOPS[k] - np.minimum(base, TOPS[k])) * 0.1, foot[k + 1] + 1.6, np.full(n, TOPS[k]), 9) for k in range(3)]
    spans.append((foot[3] + 1.6, foot[3] + 420.0, np.full(n, TOPS[3]), 14))
    for k, (a, b, y0, rows) in enumerate(spans):
        t = np.linspace(0, 1, rows)[:, None] ** (3.0 if k == 4 else 1.0)
        q = a + (np.maximum(b, a + 0.05) - a) * t
        p = RIM.point(np.tile(u, (rows, 1)), -q)
        x, z = p[..., 0], p[..., 2]
        edge = np.minimum(q - a, 6) / 6 * np.minimum(b - q, 3) / 3
        y = y0 + noise(x / 6, z / 6, 0, 20 + k, 3) * 0.35 * np.clip(edge, 0, 1)
        near = np.exp(-np.maximum(b - 1.6 - q, 0) / 2.6) * (k < 4)
        y = y + near * 0.9 * np.clip(0.55 + noise(x / 2.5, z / 2.5, 0, 26, 2), 0, 2) * (1 if k else smooth(11, 13, foot[0]))
        if k == 0:
            y = np.where(foot[1] < foot[0], y0, y)
        if k == 4:
            y = y + noise(x / 60, z / 60, 0, 30, 3) * 9 * smooth(10, 120, q - a)
        s = Sheet(np.stack([x, y, z], -1).reshape(-1, 3), np.stack([x, z], -1).reshape(-1, 2),
                  lattice(rows, n, wrap=True), "pit_ground", shade(x, z, near).reshape(-1, 4))
        keep = (b - a > 0.3) if k < 4 else np.ones(n, bool)
        col = s.tri % n
        s.tri = s.tri[keep[col].all(1)]
        out.append(s)
    return out


def rock_face(at, bottom, top, seed, step=1.0):
    """A blasted face. at(u, q) puts q metres into the rock; bottom and top are heights."""
    cols, high = len(bottom), top - bottom
    rows = max(int(np.ceil(high.max() / step)) + 1, 3)
    u = np.arange(cols) * step
    t = np.linspace(0, 1, rows)[:, None]
    y = bottom + (top - bottom) * t
    uu = np.tile(u, (rows, 1))
    big = np.clip(high / 5.0, 0.12, 1.0)
    bump = 0.95 * blocks(uu, y, seed) + 0.55 * blocks(uu, y, seed + 40, (1.1, 0.8)) + 0.55 * noise(uu / 5, y / 6, 0, seed + 3, 3)
    q = high * t * 0.12 - bump * big * (1 - 0.55 * smooth(0.85, 1, t))
    q = q - 0.9 * big * np.exp(-(y - bottom) / 0.7)
    lip = np.stack([q[-1] + 1.4, q[-1] + 3.2])
    q = np.vstack([q, lip])
    y = np.vstack([y, y[-1:] + 0.05, y[-1:] - 0.25])
    p = at(np.tile(np.arange(cols), (rows + 2, 1)), q)
    p[..., 1] = y
    p[0, :, 1] -= 0.5
    uv = np.stack([np.tile(u, (rows + 2, 1)), -y - noise(uu[0] / 40, u * 0, 0, 3, 1) * 1.2], -1)
    uv[-2:, :, 1] = uv[-3, :, 1] - np.array([[1.4], [3.2]])
    dirt = np.clip(0.9 * np.exp(-(y - bottom) / 1.1), 0, 1) * 0.35
    col = np.ones(p.shape[:2] + (4,))
    col[..., 3] = 1 - dirt
    return p, uv, col, high


def faces():
    out = {}
    for k in range(4):
        n = int((RIM.length + 6.28 * [22, 40, 58, 76][k]) / (1.0 if k < 2 else 1.5))
        u = ring(n)
        f = face(k, u)
        ground_y = RIM.point(u)[:, 1]
        low = np.minimum(ground_y, 10.0) if k == 0 else np.full(n, TOPS[k - 1])
        if k == 1:
            low = np.maximum(low, ground_y)
        step = (RIM.length + 6.28 * [22, 40, 58, 76][k]) / n
        p, uv, col, high = rock_face(lambda i, q: RIM.point(u[i], -(f[i] + q)), low, np.full(n, TOPS[k]), 60 + k * 7, step)
        t = lattice(len(p), n, wrap=True, flip=False)
        # The join would smear the texture right across one strip, so give it its own points.
        last = (t % n == n - 1).any(1) & (t % n == 0).any(1)
        keep = (high > 0.5)[t % n].all(1) & ~last
        out["face_%d" % k] = _strip(p, uv, col, t[keep])
        out["join_%d" % k] = _join(p, uv, col, n, step, high)
    s = np.arange(0, ROAD.length, 1.0)
    r = ROAD.point(s)[:, 1]
    p, uv, col, high = rock_face(
        lambda i, q: ROAD.point(s[i], LEDGE + 1.2 + 0.5 * noise(s[i] / 9, s[i] * 0, 0, 13, 2) - q), r * 0, np.maximum(r, 0.01), 95)
    t = lattice(len(p), len(s), wrap=True)
    seam = (t % len(s) == len(s) - 1).any(1) & (t % len(s) == 0).any(1)
    keep = (high > 1.4)[t % len(s)].all(1)
    out["ledge"] = _strip(p, uv, col, t[keep & ~seam])
    out["ledge_join"] = _join(p, uv, col, len(s), 1.0, high)
    return out


def _strip(p, uv, col, t):
    return Sheet(p.reshape(-1, 3), uv.reshape(-1, 2), t, "strata", col.reshape(-1, 4))


def _join(p, uv, col, n, step, high, flip=False):
    """The last column to the first."""
    pick = [n - 2, n - 1, 0, 1]
    q, w, c = p[:, pick], uv[:, pick].copy(), col[:, pick]
    w[:, 2, 0], w[:, 3, 0] = n * step, (n + 1) * step
    t = lattice(len(p), 4, flip=flip)
    t = t[((t % 4 == 1) | (t % 4 == 2)).all(1)]
    return _strip(q, w, c, t) if high[0] > 0.5 else None


def berm():
    """A bank of dirt along the drop, in three lengths: the middle one goes with the slide."""
    out = {}
    for name, a, b in (("berm_a", 336.0, ROAD.length + 28), ("berm_mid", 28.0, 62.0), ("berm_b", 62.0, 176.0)):
        s = np.arange(a, b + 0.1, 0.7)
        lat = np.array([7.25, 7.6, 7.95, 8.3, 8.75])
        r = ROAD.point(s)[:, 1]
        big = smooth(0.8, 3.0, r) * np.clip(np.minimum(s - a, b - s) / 1.5 + (0.6 if name != "berm_mid" else 0.6), 0, 1)
        prof = np.array([-0.12, 0.34, 0.5, 0.3, -0.25])
        p = ROAD.point(np.tile(s[:, None], (1, 5)), np.tile(lat, (len(s), 1)))
        p[..., 1] += prof * big[:, None] * (1 + 0.35 * noise(p[..., 0] * 1.1, p[..., 2] * 1.1, 0, 71, 2)) - 0.06 * (1 - big[:, None])
        x, z = p[..., 0], p[..., 2]
        out[name] = Sheet(p.reshape(-1, 3), np.stack([x, z], -1).reshape(-1, 2), lattice(len(s), 5),
                          "pit_ground", shade(x, z, np.full_like(x, 0.25)).reshape(-1, 4))
    return out


def wall():
    """Unseen, smooth: keeps cars off the outer faces where those stand close to the road."""
    n = 210
    u = ring(n)
    q = np.where(climb(u) > 0.93, np.minimum(face(1, u), face(0, u) + 30), face(0, u)) - 1.0
    low = RIM.point(u)[:, 1] - 1.0
    p = np.stack([RIM.point(u, -q), RIM.point(u, -q)])
    p[0, :, 1], p[1, :, 1] = low, low + 7.0
    return Sheet(p.reshape(-1, 3), np.zeros((2 * n, 2)), lattice(2, n, wrap=True), "pit_ground")


def make():
    out = {"floor": floor()}
    for k, s in enumerate(benches()):
        out["bench_%d" % k] = s
    out.update({k: v for k, v in faces().items() if v is not None})
    out.update(berm())
    out["wall"] = wall()
    return out
