"""The beach itself: flat where the cars go, dunes outside the lap, falling into the sea to
the north. Follows the same centre line as the game (src/track/track_line.gd)."""
import json
import os

import numpy as np
from geo import Geo, unit, v3

SCALE = 2.2
PLAN = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "data", "track_plans.json")
FLAT = -0.06
SEA_FROM, SEA_SLOPE = -44.0, 0.05


def centre_line():
    with open(PLAN) as f:
        raw = np.array(json.load(f)["breakers_beach"]["points"]) * SCALE
    n = len(raw)
    dense = []
    for i in range(n):
        a, b, c, d = raw[i - 1], raw[i], raw[(i + 1) % n], raw[(i + 2) % n]
        for t in np.arange(16) / 16:
            dense.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))

    def even(p):
        q = np.vstack([p, p[:1]])
        s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]
        u = np.arange(round(s[-1])) / round(s[-1]) * s[-1]
        return np.c_[np.interp(u, s, q[:, 0]), np.interp(u, s, q[:, 1])]
    p = even(np.array(dense))
    for _ in range(24):
        p = (np.roll(p, 1, 0) + 2 * p + np.roll(p, -1, 0)) / 4
    return even(p)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def waves(x, z, seed, size, octaves=3):
    r = np.random.default_rng(seed)
    out = np.zeros_like(x)
    amp = 1.0
    for o in range(octaves):
        for _ in range(4):
            a, f = r.uniform(0, np.pi), 2 * np.pi / size * r.uniform(0.7, 1.4) * 2 ** o
            out += amp * np.sin((x * np.cos(a) + z * np.sin(a)) * f + r.uniform(0, 7)) / 4
        amp *= 0.5
    return out


def make():
    line = centre_line()
    grow = np.cumsum(1.22 ** np.arange(1, 17) * 2.0)
    xs = np.r_[-(136 + grow[::-1]), np.arange(-136, 137, 2.0), 136 + grow]
    zs = np.r_[-(92 + grow[:8][::-1]), np.arange(-92, 87, 2.0), 86 + grow]
    x, z = np.meshgrid(xs, zs)
    d = np.full(x.shape, 1e9)
    for p in line:
        d = np.minimum(d, np.hypot(x - p[0], z - p[1]))
    # Inside the loop or out.
    inside = np.zeros(x.shape, bool)
    for (x0, z0), (x1, z1) in zip(line, np.roll(line, -1, 0)):
        hit = (z0 > z) != (z1 > z)
        inside ^= hit & (x < (x1 - x0) * (z - z0) / np.where(z1 == z0, 1e-9, z1 - z0) + x0)
    out = np.where(inside, 0, d)
    land = smooth(-36, -4, z)
    rise = smooth(12.0, 27.0, out) * land
    h = FLAT + rise * (1.5 + 1.1 * waves(x, z, 5, 46) + 0.35 * waves(x, z, 6, 17))
    h += smooth(45, 150, out) * land * (5.0 + 4.5 * waves(x, z, 7, 150, 2))
    h += 0.05 * waves(x, z, 8, 9) * smooth(8, 14, d) * np.where(z > -36, 1, 0.3)
    h -= np.clip(SEA_FROM - z, 0, 44) * SEA_SLOPE
    h[d < 11] = np.minimum(h[d < 11], FLAT)
    wet = smooth(-47, -53, z)
    # Tractor and winch tracks between the hull and the lower road.
    drag = np.exp(-((x - 13 - 0.06 * z) / 5.0) ** 2) * inside * smooth(0, 6, z)
    churn = np.clip(0.75 * drag * smooth(7, 10, d), 0, 1)
    pts = np.stack([x, h, z], -1)
    dx = np.gradient(h, axis=1) / np.gradient(x, axis=1)
    dz = np.gradient(h, axis=0) / np.gradient(z, axis=0)
    nr = np.stack([-dx, np.ones_like(h), -dz], -1)
    nr /= np.linalg.norm(nr, axis=-1, keepdims=True)
    parts = {"near": Geo(1), "far": Geo(2)}
    for j in range(len(zs) - 1):
        for i in range(len(xs) - 1):
            near = -136 <= xs[i] < 136 and -64 <= zs[j] < 86
            g = parts["near" if near else "far"]
            k = [(j + 1, i), (j + 1, i + 1), (j, i + 1), (j, i)]
            col = [(float(wet[q]), float(1 - churn[q]), 0.0, 1.0) for q in k]
            g.quad("sand", *[pts[q] for q in k], uv=[(pts[q][0], pts[q][2]) for q in k], col=col, nrm=[nr[q] for q in k])
    return parts
