"""A small mesh builder over Blender: faces with metric UVs, a material name and a vertex
colour (rgb tint, alpha 1 = clean). Coordinates are Godot's: x right, y up, z to the viewer."""
import os
import sys

import bpy
import numpy as np

UP = np.array([0.0, 1.0, 0.0])
WHITE = (1.0, 1.0, 1.0, 1.0)


def v3(*p):
    return np.array(p, dtype=np.float64)


def unit(v):
    v = np.asarray(v, dtype=np.float64)
    return v / max(np.linalg.norm(v), 1e-9)


def rot(axis, angle):
    a = unit(axis)
    c, s = np.cos(angle), np.sin(angle)
    k = np.array([[0, -a[2], a[1]], [a[2], 0, -a[0]], [-a[1], a[0], 0]])
    return np.eye(3) + s * k + (1 - c) * k @ k


def lin(*c):
    """sRGB 0-255 to a linear tint."""
    c = np.array(c) / 255.0
    return tuple(np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)) + (1.0,)


class Geo:
    def __init__(self, seed=1):
        self.p, self.uv, self.n, self.c, self.m = [], [], [], [], []
        self.mats = []
        self.r = np.random.default_rng(seed)

    def _mat(self, name):
        if name not in self.mats:
            self.mats.append(name)
        return self.mats.index(name)

    def tri(self, mat, pts, uvs, col=WHITE, nrm=None):
        pts = [np.asarray(q, dtype=np.float64) for q in pts]
        if nrm is None:
            f = np.cross(pts[1] - pts[0], pts[2] - pts[0])
            if np.linalg.norm(f) < 1e-10:
                return
            nrm = [unit(f)] * 3
        cols = col if isinstance(col, list) else [col] * 3
        self.p.append(pts)
        self.uv.append(uvs)
        self.n.append(nrm)
        self.c.append(cols)
        self.m.append(self._mat(mat))

    def quad(self, mat, a, b, c, d, uv=None, col=WHITE, nrm=None):
        """Counter-clockwise seen from outside. Default UV: u from a to b, v down from d to a."""
        a, b, c, d = [np.asarray(q, dtype=np.float64) for q in (a, b, c, d)]
        if uv is None:
            w, h = np.linalg.norm(b - a), np.linalg.norm(d - a)
            ox, oy = self.r.random(2) * 7
            uv = [(ox, oy), (ox + w, oy), (ox + w, oy - h), (ox, oy - h)]
        cols = col if isinstance(col, list) else [col] * 4
        n = nrm
        if n is None:
            f = unit(np.cross(c - a, d - b))
            n = [f] * 4
        for i, j, k in ((0, 1, 2), (0, 2, 3)):
            q = [a, b, c, d]
            self.tri(mat, [q[i], q[j], q[k]], [uv[i], uv[j], uv[k]], [cols[i], cols[j], cols[k]],
                     [n[i], n[j], n[k]])

    def box(self, mat, centre, size, turn=None, col=WHITE, skip="", along=0):
        """skip: any of l r b t k f (left right bottom top back front). `along` = 0 keeps u
        along the longest side, which is what grain wants."""
        c = np.asarray(centre, dtype=np.float64)
        h = np.asarray(size, dtype=np.float64) * 0.5
        t = np.eye(3) if turn is None else turn
        ox, oy = self.r.random(2) * 9
        long_axis = int(np.argmax(h))
        for key, ax, sg in (("r", 0, 1), ("l", 0, -1), ("t", 1, 1), ("b", 1, -1), ("f", 2, 1), ("k", 2, -1)):
            if key in skip:
                continue
            u, w = [(2, 1), (0, 2), (0, 1)][ax]
            us = {(0, 1): -1, (0, -1): 1, (1, 1): 1, (1, -1): 1, (2, 1): 1, (2, -1): -1}[(ax, sg)]
            ws = {(1, 1): -1, (1, -1): 1}.get((ax, sg), 1)
            pts, uvs = [], []
            for su, sw in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                q = np.zeros(3)
                q[ax] = sg * h[ax]
                q[u] = su * us * h[u]
                q[w] = sw * ws * h[w]
                pts.append(c + t @ q)
                a, b = su * h[u], -sw * h[w]
                uvs.append((ox + b, oy + a) if long_axis == w and along == 0 and h[w] > h[u] * 1.5 else (ox + a, oy + b))
            self.quad(mat, *pts, uv=uvs, col=col)

    def tube(self, mat, pts, radii, seg=8, col=WHITE, caps=True, vscale=1.0):
        pts = [np.asarray(q, dtype=np.float64) for q in pts]
        radii = [radii] * len(pts) if np.isscalar(radii) else radii
        d0 = unit(pts[1] - pts[0])
        side = unit(np.cross(d0, UP if abs(d0[1]) < 0.95 else v3(1, 0, 0)))
        rings, run = [], 0.0
        for i, q in enumerate(pts):
            d = unit(pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)])
            side = unit(side - d * side.dot(d))
            other = np.cross(d, side)
            if i:
                run += np.linalg.norm(q - pts[i - 1])
            ang = np.arange(seg + 1) / seg * 2 * np.pi
            nn = np.cos(ang)[:, None] * side + np.sin(ang)[:, None] * other
            rings.append((q + nn * radii[i], nn, run * vscale))
        for (a, na, ra), (b, nb, rb), rad in zip(rings, rings[1:], radii):
            for k in range(seg):
                circ = 2 * np.pi * max(rad, 0.02) / seg
                uv = [(k * circ, -ra), (k * circ + circ, -ra), (k * circ + circ, -rb), (k * circ, -rb)]
                self.quad(mat, a[k], a[k + 1], b[k + 1], b[k], uv, col, [na[k], na[k + 1], nb[k + 1], nb[k]])
        if caps:
            for (ring, _, _), q, flip in ((rings[0], pts[0], True), (rings[-1], pts[-1], False)):
                for k in range(seg):
                    a, b = ring[k], ring[k + 1]
                    tri = [q, b, a] if flip else [q, a, b]
                    self.tri(mat, tri, [(t - q)[[0, 2]] for t in tri], col)

    def lathe(self, mat, profile, seg=24, centre=(0, 0, 0), col=WHITE, smooth=True, around=None):
        """profile: (radius, y) from bottom to top, outside facing out."""
        c = np.asarray(centre, dtype=np.float64)
        run = 0.0
        for (r0, y0), (r1, y1) in zip(profile, profile[1:]):
            ln = np.hypot(r1 - r0, y1 - y0)
            nr, ny = (y1 - y0) / max(ln, 1e-9), -(r1 - r0) / max(ln, 1e-9)
            per = around or 2 * np.pi * max(r0, r1)
            for k in range(seg):
                a0, a1 = k / seg * 2 * np.pi, (k + 1) / seg * 2 * np.pi
                # Going round clockwise from above keeps faces outward.
                d0, d1 = v3(np.sin(a0), 0, np.cos(a0)), v3(np.sin(a1), 0, np.cos(a1))
                pts = [c + d0 * r0 + UP * y0, c + d1 * r0 + UP * y0, c + d1 * r1 + UP * y1, c + d0 * r1 + UP * y1]
                uv = [(k / seg * per, -run), ((k + 1) / seg * per, -run),
                      ((k + 1) / seg * per, -run - ln), (k / seg * per, -run - ln)]
                n = [unit(d0 * nr + UP * ny), unit(d1 * nr + UP * ny)]
                nrm = [n[0], n[1], n[1], n[0]] if smooth else None
                self.quad(mat, *pts, uv=uv, col=col, nrm=nrm)
            run += ln

    def add(self, other, offset=(0, 0, 0), turn=None):
        t = np.eye(3) if turn is None else turn
        o = np.asarray(offset, dtype=np.float64)
        for p, uv, n, c, m in zip(other.p, other.uv, other.n, other.c, other.m):
            self.p.append([o + t @ q for q in p])
            self.uv.append(uv)
            self.n.append([t @ q for q in n])
            self.c.append(c)
            self.m.append(self._mat(other.mats[m]))

    def add_bmesh(self, bm, mat, col=WHITE, scale_uv=1.0):
        """Triangles of a bmesh (in Godot axes) with box-projected UVs."""
        import bmesh
        bmesh.ops.triangulate(bm, faces=bm.faces[:])
        bm.normal_update()
        for f in bm.faces:
            pts = [v3(*l.vert.co) for l in f.loops]
            n = np.array(f.normal)
            ax = int(np.argmax(np.abs(n)))
            uvs = []
            for q in pts:
                uvs.append({0: (q[2], -q[1]), 1: (q[0], q[2]), 2: (q[0], -q[1])}[ax])
            nr = [np.array(l.vert.normal) if f.smooth else n for l in f.loops]
            self.tri(mat, pts, [(a * scale_uv, b * scale_uv) for a, b in uvs], col, nr)

    def __len__(self):
        return len(self.p)

    def to_object(self, name):
        n = len(self.p)
        p = np.array(self.p).reshape(-1, 3)
        nr = np.array(self.n).reshape(-1, 3)
        uv = np.array(self.uv, dtype=np.float64).reshape(-1, 2)
        c = np.array(self.c, dtype=np.float64).reshape(-1, 4)
        me = bpy.data.meshes.new(name)
        me.vertices.add(n * 3)
        me.vertices.foreach_set("co", np.stack([p[:, 0], -p[:, 2], p[:, 1]], -1).ravel())
        me.loops.add(n * 3)
        me.loops.foreach_set("vertex_index", np.arange(n * 3))
        me.polygons.add(n)
        me.polygons.foreach_set("loop_start", np.arange(n) * 3)
        me.polygons.foreach_set("material_index", np.array(self.m))
        me.uv_layers.new(name="UVMap").data.foreach_set("uv", np.stack([uv[:, 0], 1 - uv[:, 1]], -1).ravel())
        layer = me.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
        layer.data.foreach_set("color", c.ravel())
        me.color_attributes.active_color = layer
        me.color_attributes.render_color_index = 0
        for m in self.mats:
            mat = bpy.data.materials.get(m) or bpy.data.materials.new(m)
            me.materials.append(mat)
        me.update()
        me.polygons.foreach_set("use_smooth", np.ones(n, bool))
        me.normals_split_custom_set(np.stack([nr[:, 0], -nr[:, 2], nr[:, 1]], -1))
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        return ob


IMPORT = """[remap]

importer="scene"
importer_version=1
type="PackedScene"

[deps]

source_file="res://{res}"

[params]

meshes/ensure_tangents=true
meshes/generate_lods={lods}
meshes/create_shadow_meshes=true
meshes/light_baking=0
materials/extract=0
animation/import=false
"""


def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def export(path, objects, res, lods=False):
    """objects: {name: Geo} or {name: (Geo, position)}."""
    clear()
    total = 0
    for name, g in objects.items():
        at = (0, 0, 0)
        if isinstance(g, tuple):
            g, at = g
        ob = g.to_object(name)
        ob.location = (at[0], -at[2], at[1])
        total += len(g)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=path, export_format="GLB", export_yup=True, export_normals=True,
        export_tangents=False, export_vertex_color="ACTIVE", export_all_vertex_colors=False,
        export_animations=False, export_apply=False, export_materials="EXPORT")
    if not os.path.exists(path + ".import"):
        with open(path + ".import", "w") as f:
            f.write(IMPORT.format(res=res, lods="true" if lods else "false"))
    print("%-22s %6d tris %5d KB" % (os.path.basename(path), total, os.path.getsize(path) // 1024))
    sys.stdout.flush()
