"""Round shells cut into parts for the airport: every cell of a grid round a tube belongs to
one part, so parts fit together as a whole and come apart with torn edges. The tube runs
along Y (a tower) or Z (an airliner); angle 0 is +Z or +Y, turning toward +X."""
import numpy as np
from geo import Geo, UP, WHITE, lin, rot, unit, v3

PAINT, RUST, CONCRETE, GLASS = "painted_metal", "rust_metal", "concrete", "glass_dark"
BLACK = (0.025, 0.024, 0.024, 1.0)
STEEL = lin(150, 148, 142)


def ragged(r, cols, amp, step):
    """A torn line round a tube, in whole cells: a slow wander with sharp steps."""
    a = np.arange(cols) / cols * 2 * np.pi
    v = sum(np.sin(a * k + r.uniform(0, 7)) * amp / k for k in (1, 2, 3, 5))
    v = v + r.uniform(-1, 1, cols) * amp * 0.6
    return np.round(v / step).astype(int)


class Tube:
    """own[row, col] names the part a cell belongs to. `at(run, a, inner)` gives a point."""

    def __init__(self, rows, cols, at, seed=1, jag=0.3):
        self.rows, self.cols, self.at = rows, cols, at
        self.own = np.full((rows, cols), "", dtype=object)
        r = np.random.default_rng(seed)
        self.jit = r.uniform(-jag, jag, (rows + 1, cols, 2))

    def cut(self, names, ends):
        """Give out the length: each part runs up to its end line (an int or one per column)."""
        line = np.zeros(self.cols, dtype=int)
        for name, end in zip(names, ends):
            end = np.minimum(np.broadcast_to(end, self.cols), self.rows)
            for c in range(self.cols):
                self.own[line[c]:end[c], c] = name
            line = np.maximum(line, end)

    def _seam(self, i, j):
        near = set()
        for a in (i - 1, i):
            for b in (j - 1, j):
                near.add(self.own[a, b % self.cols] if 0 <= a < self.rows else None)
        return len(near) > 1 and 0 < i < self.rows

    def build(self, g, part, look, inner=None, edge=WHITE, mat_in=PAINT):
        """look(row, col) gives (material, colour) for the outside. `inner` colours the inside."""
        cache = {}

        def vert(i, j, inside):
            key = (i, j % self.cols, inside)
            if key not in cache:
                y, c = float(i), float(j % self.cols)
                if self._seam(i, j):
                    y += self.jit[i, j % self.cols, 0]
                    c += self.jit[i, j % self.cols, 1]
                p, uv = self.at(y, c / self.cols * 2 * np.pi, inside)
                q, _ = self.at(y, c / self.cols * 2 * np.pi, not inside)
                cache[key] = (p, uv, unit(p - q))
            p, uv, n = cache[key]
            if j == self.cols:  # close the map round the back
                uv = (uv[0] + self.at(0.0, 2 * np.pi, inside)[1][0], uv[1])
            return p, uv, n

        for i, j in zip(*np.where(self.own == part)):
            ring = [(i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)]
            o = [vert(a, b, False) for a, b in ring]
            f = np.cross(o[2][0] - o[0][0], o[3][0] - o[1][0])
            flip = f.dot(o[0][2]) < 0
            mat, col = look(i, j)
            k = o[::-1] if flip else o
            g.quad(mat, *[q[0] for q in k], uv=[q[1] for q in k], col=col, nrm=[q[2] for q in k])
            if inner is None:
                continue
            n = [vert(a, b, True) for a, b in ring]
            k = n if flip else n[::-1]
            g.quad(mat_in, *[q[0] for q in k], uv=[q[1] for q in k], col=inner, nrm=[q[2] for q in k])
            for (a, b), (oi, oj) in (((0, 1), (i - 1, j)), ((1, 2), (i, j + 1)), ((2, 3), (i + 1, j)), ((3, 0), (i, j - 1))):
                if 0 <= oi < self.rows and self.own[oi, oj % self.cols] == part:
                    continue
                q = [o[b][0], o[a][0], n[a][0], n[b][0]]
                g.quad(mat_in, *(q[::-1] if flip else q), col=edge)


def bars(g, r, spots, length, thick=0.028):
    """Bent reinforcing bars out of a broken edge: spots are (place, way out)."""
    for p, way in spots:
        ln = length * r.uniform(0.5, 1.25)
        side = unit(np.cross(way, r.normal(size=3))) * ln * r.uniform(0.1, 0.5)
        pts = [p - way * 0.25, p + way * ln * 0.45 + side * 0.15, p + way * ln * 0.8 + side * 0.6, p + way * ln + side * 1.2]
        g.tube(RUST, pts, thick, 5, lin(196, 150, 120), False)


def lump(size, seed, mat, col=WHITE, flat=1.0):
    """A broken block: a box pushed about at the corners, with one corner knocked off."""
    import bmesh
    r = np.random.default_rng(seed)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.5)
    s = np.array(size) * v3(1, flat, 1)
    for v in bm.verts:
        c = np.array(v.co)
        c = np.sign(c) * np.abs(c) ** 0.6 * r.uniform(0.75, 1.15, 3)
        v.co = c * s
    g = Geo(seed)
    g.add_bmesh(bm, mat, col)
    bm.free()
    return g


def sheet(w, d, seed, colour, back, curl=0.5, n=6):
    """A torn sheet of metal skin, curled, lying about flat round the origin."""
    r = np.random.default_rng(seed)
    g = Geo(seed)
    ph = r.uniform(0, 6, 4)
    pts = np.zeros((n + 1, n + 1, 3))
    for i in range(n + 1):
        for j in range(n + 1):
            u, v = i / n - 0.5, j / n - 0.5
            rim = max(abs(u), abs(v)) > 0.49
            x = (u + (r.uniform(-0.1, 0.1) if rim else 0)) * w
            z = (v + (r.uniform(-0.1, 0.1) if rim else 0)) * d
            y = curl * ((u + 0.2 * v) ** 2 * 1.6 + 0.12 * np.sin(5 * u + ph[0]) + 0.12 * np.sin(6 * v + ph[1]))
            pts[i, j] = (x, y, z)
    pts[:, :, 1] -= pts[:, :, 1].min()
    for i in range(n):
        for j in range(n):
            q = [pts[i, j + 1], pts[i + 1, j + 1], pts[i + 1, j], pts[i, j]]
            uv = [(p[0], p[2]) for p in q]
            g.quad(PAINT, *q, uv=uv, col=colour)
            g.quad(PAINT, *[p - UP * 0.015 for p in q[::-1]], uv=uv[::-1], col=back)
    return g
