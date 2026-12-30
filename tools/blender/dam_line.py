"""Spillway's road in numbers. `Line` is src/track/track_line.gd again, so the models meet
the road the game measures; `height` must match height() in maps/spillway/spillway.gd."""
import json
import os

import numpy as np
from scipy.spatial import cKDTree

HERE = os.path.dirname(os.path.abspath(__file__))
SCALE = 1.75
TOP = 12.0  # the road on the crest; the low road is at 0
FLOOD = -0.45  # brown water once the gate has gone
RIVER = -2.6  # the outflow before that
LAKE = 10.4
WASHED = 37.0  # the low road is lost between -WASHED and WASHED


def smooth(a, b, x):
    t = np.clip((np.asarray(x, dtype=np.float64) - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def height(x, z):
    """Of the road: level on the crest and the low straight, eased round both bends."""
    turn = np.degrees(np.arctan2(np.abs(x) - 45.0, 5.0 - z))
    turn = np.where((np.abs(x) < 45.0) & (z > 0), 180.0, turn)
    return TOP * (1.0 - smooth(22.0, 162.0, turn))


class Line:
    def __init__(self, raw, passes=24):
        raw = np.asarray(raw, dtype=np.float64)
        a, b, c, d = [q[:, None, :] for q in (np.roll(raw, 1, 0), raw, np.roll(raw, -1, 0), np.roll(raw, -2, 0))]
        t = (np.arange(16) / 16.0)[None, :, None]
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
        self.length, self.step = run[-1], run[-1] / n
        self.p = np.stack([np.interp(np.arange(n) * self.step, run, loop[:, k]) for k in range(3)], -1)

    def _at(self, arr, s):
        f = np.mod(np.asarray(s, dtype=np.float64), self.length) / self.step
        i = f.astype(int)
        k = (f - i)[..., None]
        return arr[i % len(arr)] * (1 - k) + arr[(i + 1) % len(arr)] * k

    def point(self, s, lat=0.0):
        return self._at(self.p, s) + self._at(self.r, s) * np.asarray(lat, dtype=np.float64)[..., None]

    def project(self, x, z):
        """s and lateral of places on the ground."""
        q = np.stack([x, z], -1)
        _, i = self.tree.query(q)
        along = ((q - self.p[i][..., [0, 2]]) * self.t[i][..., [0, 2]]).sum(-1)
        s = np.mod(i * self.step + np.clip(along, -self.step, self.step), self.length)
        return s, ((q - self.point(s)[..., [0, 2]]) * self._at(self.r, s)[..., [0, 2]]).sum(-1)


def road():
    with open(os.path.join(HERE, "..", "..", "data", "track_plans.json")) as f:
        p = np.array(json.load(f)["spillway"]["points"]) * SCALE
    return Line(np.stack([p[:, 0], height(p[:, 0], p[:, 1]), p[:, 1]], -1))


def _lattice(ix, iy, seed):
    h = (ix * 374761393 + iy * 668265263 + seed * 1274126177) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    h = ((h ^ (h >> 16)) * 2246822519) & 0xFFFFFFFF
    return ((h ^ (h >> 15)) & 0xFFFFFF) / float(0xFFFFFF)


def noise(x, y, seed=0, octaves=4):
    """Fractal value noise, about -1 to 1."""
    x, y = np.broadcast_arrays(np.asarray(x, dtype=np.float64), np.asarray(y, dtype=np.float64))
    out, amp, total = np.zeros(x.shape), 1.0, 0.0
    for o in range(octaves):
        a, b = x * 2.0**o, y * 2.0**o
        i, j = np.floor(a).astype(np.int64), np.floor(b).astype(np.int64)
        u, v = a - i, b - j
        u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
        k = seed + o
        low = _lattice(i, j, k) * (1 - u) + _lattice(i + 1, j, k) * u
        high = _lattice(i, j + 1, k) * (1 - u) + _lattice(i + 1, j + 1, k) * u
        out += ((low * (1 - v) + high * v) * 2 - 1) * amp
        total += amp
        amp *= 0.5
    return out / total * 1.5


if __name__ == "__main__":
    line = road()
    print("lap %.2f" % line.length)
    for s in range(0, int(line.length), 10):
        a, b = line.t[s], line.t[(s + 8) % len(line.t)]
        bend = np.arctan2(a[0] * b[2] - a[2] * b[0], a[0] * b[0] + a[2] * b[2]) / 8
        print(s, line.point(float(s)).round(1), "grade %.2f bend %.3f" % (a[1], bend))
