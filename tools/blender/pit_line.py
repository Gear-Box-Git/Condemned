"""Blast Pit's road and ground in numbers. `Line` is src/track/track_line.gd again, so the
models meet the road the game measures; `height` must match height() in blast_pit.gd."""
import json
import os

import numpy as np
from scipy.spatial import cKDTree

HERE = os.path.dirname(os.path.abspath(__file__))
SCALE = 2.1
TOP = 10.0


def smooth(a, b, x):
    t = np.clip((np.asarray(x, dtype=np.float64) - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def height(x, z):
    """Of the road: flat low road, a climb round the west bend, the ledge, and down again."""
    return np.where((z > 0) & (np.abs(x - 3.0) < 50.0), 0.0, TOP * (1.0 - smooth(-30.0, 27.0, z)))


class Line:
    def __init__(self, raw, passes=24):
        raw = np.asarray(raw, dtype=np.float64)
        a, b, c, d = np.roll(raw, 1, 0), raw, np.roll(raw, -1, 0), np.roll(raw, -2, 0)
        t = (np.arange(16) / 16.0)[None, :, None]
        a, b, c, d = [q[:, None, :] for q in (a, b, c, d)]
        dense = 0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t**2 + (3 * b - a - 3 * c + d) * t**3)
        self._resample(dense.reshape(-1, 3))
        for _ in range(passes):
            self.p = (np.roll(self.p, 1, 0) + 2 * self.p + np.roll(self.p, -1, 0)) * 0.25
        self._resample(self.p)
        t = np.roll(self.p, -1, 0) - np.roll(self.p, 1, 0)
        self.t = t / np.linalg.norm(t, axis=1)[:, None]
        r = np.stack([-self.t[:, 2], np.zeros(len(t)), self.t[:, 0]], -1)
        self.r = r / np.linalg.norm(r, axis=1)[:, None]
        self.tree = cKDTree(self.p[:, [0, 2]])

    def _resample(self, src):
        loop = np.vstack([src, src[:1]])
        run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(loop, axis=0), axis=1))])
        n = int(round(run[-1]))
        self.length = run[-1]
        self.step = run[-1] / n
        want = np.arange(n) * self.step
        self.p = np.stack([np.interp(want, run, loop[:, k]) for k in range(3)], -1)

    def _at(self, arr, s):
        f = np.mod(np.asarray(s, dtype=np.float64), self.length) / self.step
        i = f.astype(int)
        k = (f - i)[..., None]
        return arr[i % len(arr)] * (1 - k) + arr[(i + 1) % len(arr)] * k

    def point(self, s, lat=0.0):
        return self._at(self.p, s) + self._at(self.r, s) * np.asarray(lat)[..., None]

    def right(self, s):
        return self._at(self.r, s)

    def project(self, x, z):
        """s and lateral of places on the ground."""
        _, i = self.tree.query(np.stack([x, z], -1), workers=-1)
        d = np.stack([x, z], -1) - self.p[i][..., [0, 2]]
        t = self.t[i][..., [0, 2]]
        along = np.clip((d * t).sum(-1), -self.step, self.step)
        s = np.mod(i * self.step + along, self.length)
        q = np.stack([x, z], -1) - self.point(s)[..., [0, 2]]
        return s, (q * self.right(s)[..., [0, 2]]).sum(-1)


def plan():
    with open(os.path.join(HERE, "..", "..", "data", "track_plans.json")) as f:
        return np.array(json.load(f)["blast_pit"]["points"]) * SCALE


def road():
    p = plan()
    return Line(np.stack([p[:, 0], height(p[:, 0], p[:, 1]), p[:, 1]], -1))


def rim():
    """The road without its kink: what the benches run round."""
    p = plan()
    keep = [k for k, q in enumerate(p) if not (q[1] > 0 and -34 < q[0] < 50)]
    # A gentle bow across the gap, a little outside both lobes.
    cut = next(i for i in range(len(keep) - 1) if keep[i + 1] - keep[i] > 1) + 1
    a, b = p[keep[cut - 1]], p[keep[cut]]
    bow = [a * (1 - t) + b * t + np.array([0, 5.0 * np.sin(np.pi * t)]) for t in np.linspace(0, 1, 14)[1:-1]]
    q = np.vstack([p[keep[:cut]], bow, p[keep[cut:]]])
    return Line(np.stack([q[:, 0], height(q[:, 0], q[:, 1]), q[:, 1]], -1))


def _lattice(ix, iy, iz, seed):
    ix, iy, iz = [np.atleast_1d(np.asarray(q, dtype=np.int64)) for q in (ix, iy, iz)]
    h = (ix * 374761393 + iy * 668265263 + iz * 2147483647 + seed * 1274126177) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    h = ((h ^ (h >> 16)) * 2246822519) & 0xFFFFFFFF
    return ((h ^ (h >> 15)) & 0xFFFFFF) / float(0xFFFFFF)


def noise(x, y, z=0.0, seed=0, octaves=4):
    """Fractal value noise, about -1 to 1."""
    x, y, z = np.broadcast_arrays(*[np.asarray(q, dtype=np.float64) for q in (x, y, z)])
    out, amp, total = np.zeros(x.shape), 1.0, 0.0
    for o in range(octaves):
        k = 2.0**o
        i = [np.floor(q * k).astype(np.int64) for q in (x, y, z)]
        f = [q * k - j for q, j in zip((x, y, z), i)]
        f = [q * q * (3 - 2 * q) for q in f]
        v = 0.0
        for a in (0, 1):
            for b in (0, 1):
                for c in (0, 1):
                    w = (f[0] if a else 1 - f[0]) * (f[1] if b else 1 - f[1]) * (f[2] if c else 1 - f[2])
                    v = v + w * _lattice(i[0] + a, i[1] + b, i[2] + c, seed + o).reshape(x.shape)
        out += (v * 2 - 1) * amp
        total += amp
        amp *= 0.5
    return (out / total * 1.5).reshape(np.broadcast(x, y, z).shape)


def blocks(u, y, seed, size=(2.4, 1.7)):
    """Broken rock: each jointed block stands at its own depth, 0 to 1."""
    row = np.floor(y / size[1] + 0.25 * noise(u * 0.1, y * 0, 0, seed, 2)).astype(np.int64)
    shift = _lattice(row, row * 0, row * 0, seed + 5)
    col = np.floor(u / size[0] + shift + 0.2 * noise(u * 0.3, y * 0.5, 0, seed + 1, 2)).astype(np.int64)
    return _lattice(col, row, row * 0, seed + 9)


if __name__ == "__main__":
    line = road()
    print("lap", line.length)
    for s in range(0, int(line.length), 20):
        p = line.point(float(s))
        a, b = line.t[int(s) % len(line.t)], line.t[int(s + 8) % len(line.t)]
        k = np.arctan2(a[0] * b[2] - a[2] * b[0], a[0] * b[0] + a[2] * b[2]) / 8
        print(s, p.round(1), "grade %.2f bend %.3f" % (line.t[int(s) % len(line.t)][1], k))
