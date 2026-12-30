"""What the gas main throws up: road slabs, setts, and the pipe itself."""
import numpy as np
from geo import Geo, UP, WHITE, lin, rot, unit, v3

RUST = "rust_metal"


def slab(seed, size):
    """A broken plate of road, 0.2 m thick, its top cut from plain asphalt."""
    g = Geo(seed)
    r = np.random.default_rng(seed)
    n = r.integers(6, 9)
    a = np.sort((np.arange(n) + r.uniform(-0.32, 0.32, n)) / n * 2 * np.pi)
    rad = size * r.uniform(0.72, 1.1, n)
    pts = []
    for k in range(n):  # knock extra corners into the long edges
        p = np.array([np.cos(a[k]) * rad[k], np.sin(a[k]) * rad[k] * 0.8])
        q = np.array([np.cos(a[(k + 1) % n]) * rad[(k + 1) % n], np.sin(a[(k + 1) % n]) * rad[(k + 1) % n] * 0.8])
        for t in (0.0, 0.36, 0.7):
            pts.append(p + (q - p) * t + r.normal(0, 0.035 * size, 2) * (t > 0))
    m = len(pts)
    top = [v3(x, 0.10 + r.normal(0, 0.012), y) for x, y in pts]
    low = [v3(x * r.uniform(0.84, 0.98), -0.11 + r.normal(0, 0.03), y * r.uniform(0.84, 0.98)) for x, y in pts]
    ct, cl = v3(0, 0.105, 0), v3(0, -0.14, 0)
    for k in range(m):
        j = (k + 1) % m
        def uv(p):
            return (2.9 + p[0], 21.0 + seed * 3 + p[2])
        g.tri("asphalt", [ct, top[j], top[k]], [uv(ct), uv(top[j]), uv(top[k])])
        g.tri("concrete", [cl, low[k], low[j]], [(p[0], p[2]) for p in (cl, low[k], low[j])], lin(150, 138, 122))
        # Black surface course over pale base.
        mk, mj = low[k] * 0.35 + top[k] * 0.65, low[j] * 0.35 + top[j] * 0.65
        g.quad("asphalt", mk, mj, top[j], top[k], [(2.9, 0), (3.2, 0), (3.2, 0.07), (2.9, 0.07)], lin(120, 118, 116))
        g.quad("concrete", low[k], low[j], mj, mk, None, lin(176, 162, 142))
    return g


def sett():
    g = Geo(9)
    g.box("concrete", (0, 0, 0), (0.22, 0.12, 0.115), None, lin(226, 218, 204))
    return g


def pipe(flip):
    """Half the main, from its torn end at the origin out along -Z."""
    g = Geo(12 + flip)
    r = np.random.default_rng(12 + flip)
    seg, rad = 18, 0.27
    ang = np.arange(seg + 1) / seg * 2 * np.pi
    tear = 0.12 + 0.35 * r.random(seg + 1)
    tear[-1] = tear[0]
    curl = 1.0 + 0.5 * r.random(seg + 1)
    curl[-1] = curl[0]

    def ring(z, q):
        return [v3(np.cos(a) * q, np.sin(a) * q, z) for a in ang]
    lip = [v3(np.cos(a) * rad * c, np.sin(a) * rad * c, t) for a, c, t in zip(ang, curl, tear)]
    body = [lip, ring(-0.15, rad), ring(-1.5, rad), ring(-4.0, rad)]
    black = lin(74, 62, 56)
    for k, (a, b) in enumerate(zip(body, body[1:])):
        for i in range(seg):
            uv = [(i * 0.09, k), (i * 0.09 + 0.09, k), (i * 0.09 + 0.09, k + 1), (i * 0.09, k + 1)]
            c0, c1 = (black if k == 0 else WHITE), WHITE
            n = [unit(v3(np.cos(ang[j]), np.sin(ang[j]), 0)) for j in (i, i + 1)]
            g.quad(RUST, a[i + 1], a[i], b[i], b[i + 1], [uv[1], uv[0], uv[3], uv[2]], [c0, c0, c1, c1], [n[1], n[0], n[0], n[1]])
            s = 0.9
            g.quad(RUST, a[i] * v3(s, s, 1), a[i + 1] * v3(s, s, 1), b[i + 1] * v3(s, s, 1), b[i] * v3(s, s, 1), uv, black,
                   [-n[0], -n[1], -n[1], -n[0]])
    t = rot((1, 0, 0), np.pi / 2)
    f = Geo(1)
    f.lathe(RUST, [(rad, -0.05), (rad + 0.12, -0.05), (rad + 0.12, 0.05), (rad, 0.05)], seg, (0, 0, 0), lin(196, 186, 176), False)
    for k in range(8):
        f.box(RUST, rot(UP, k * np.pi / 4) @ v3(rad + 0.07, 0, 0), (0.05, 0.16, 0.05))
    g.add(f, (0, 0, -1.2), t)
    return g


def make():
    out = {"slab_%d" % k: slab(k, s) for k, s in enumerate((1.25, 1.0, 0.8, 0.55))}
    out.update({"sett": sett(), "pipe_a": pipe(0), "pipe_b": pipe(1)})
    return out
