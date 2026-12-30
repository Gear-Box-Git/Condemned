"""Makes the car models and their textures. Everything here is original.

    /opt/tools/bpy/bin/python tools/blender/build_cars.py [muscle pickup buggy hatch van rod textures]

Any Python with bpy 5, numpy, scipy and pillow will do. Writes assets/cars/. Geometry is built in
game space (see car_kit.py); Blender bakes the soft shading into vertex colours and exports.
Vertex colour: red = edge (paint chips there first), green = shade, blue = wear it starts with.
"""
import importlib
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
import numpy as np  # noqa: E402

from car_kit import join  # noqa: E402

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/cars")


def to_object(name, part, mats):
    """One mesh with a slot per material. Wheels are centred here, other nodes at their origin."""
    names = list(dict.fromkeys(k for k, _ in part.items))
    joined, slot, wear = [], [], []
    for i, k in enumerate(names):
        ms = [m for q, m in part.items if q == k]
        m = join(ms)
        joined.append(m)
        slot.append(np.full(len(m.f), i))
        wear.append(np.concatenate([np.full(len(q.v), q.wear) for q in ms]))
    m = join(joined)
    off = np.zeros(3) if part.origin is None or hasattr(part, "share") else part.origin
    v = m.v - off
    me = bpy.data.meshes.new(name)
    me.from_pydata(np.stack([v[:, 0], -v[:, 2], v[:, 1]], 1).tolist(), [], m.f.tolist())
    for k in names:
        me.materials.append(mats.setdefault(k, bpy.data.materials.new(k)))
    me.polygons.foreach_set("material_index", np.concatenate(slot).astype(np.int32))
    uv = me.uv_layers.new(name="UVMap")
    li = np.zeros(len(me.loops), np.int32)
    me.loops.foreach_get("vertex_index", li)
    uv.data.foreach_set("uv", m.uv[li].astype(np.float32).ravel())
    me.normals_split_custom_set_from_vertices(np.stack([m.n[:, 0], -m.n[:, 2], m.n[:, 1]], 1).tolist())
    me.color_attributes.new("shade", "FLOAT_COLOR", "POINT")
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    o = np.zeros(3) if part.origin is None else part.origin
    ob.location = (o[0], -o[2], o[1])
    ob["edge"], ob["wear"] = 0, 0
    return ob, m.e, np.concatenate(wear)


def bake(obs, hidden=()):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 48
    scene.cycles.device = "CPU"
    scene.render.bake.target = "VERTEX_COLORS"
    if scene.world is None:
        scene.world = bpy.data.worlds.new("w")
    scene.world.light_settings.distance = 0.7
    for h in hidden:
        h.hide_render = True
    bpy.ops.object.select_all(action="DESELECT")
    for ob in obs:
        ob.data.color_attributes.active_color = ob.data.color_attributes["shade"]
        ob.data.color_attributes.render_color_index = 0
        ob.select_set(True)
        bpy.context.view_layer.objects.active = ob
        bpy.ops.object.bake(type="AO")
        ob.select_set(False)
    for h in hidden:
        h.hide_render = False


def unbury(shade, me):
    """Corners hidden inside another piece bake black and would darken a whole face. Take the shade
    of their neighbours instead."""
    tri = np.zeros(len(me.polygons) * 3, np.int32)
    me.polygons.foreach_get("vertices", tri)
    tri = tri.reshape(-1, 3)
    known = shade > 0.03
    for _ in range(3):
        total, count = np.zeros(len(shade)), np.zeros(len(shade))
        for a in range(3):
            for b in range(3):
                np.add.at(total, tri[:, a], shade[tri[:, b]] * known[tri[:, b]])
                np.add.at(count, tri[:, a], known[tri[:, b]])
        fix = ~known & (count > 0)
        shade[fix] = total[fix] / count[fix]
        known |= fix
    shade[~known] = 0.6
    return np.maximum(shade, 0.12)


def build(car):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    parts = importlib.import_module("car_" + car).build()
    mats, obs, marks, shared, total = {}, {}, {}, {}, 0
    for name, part in parts.items():
        total += part.tris()
        key = getattr(part, "share", None)
        if key in shared:
            ob = bpy.data.objects.new(name, shared[key].data)
            bpy.context.scene.collection.objects.link(ob)
            o = part.origin
            ob.location = (o[0], -o[2], o[1])
        else:
            ob, edge, wear = to_object(name, part, mats)
            marks[name] = (edge, wear)
            if key:
                shared[key] = ob
        obs[name] = ob
    ground = bpy.data.meshes.new("ground")
    ground.from_pydata([(-9, -9, 0), (9, -9, 0), (9, 9, 0), (-9, 9, 0)], [], [(0, 1, 2, 3)])
    ground = bpy.data.objects.new("ground", ground)
    bpy.context.scene.collection.objects.link(ground)
    lids = [obs[n] for n in ("bonnet", "boot", "side_l", "side_r") if n in obs]
    rest = [o for n, o in obs.items() if not n.startswith("wheel") and o not in lids]
    # what is under a panel is shaded as if the panel were gone; panels see the whole car
    bake(rest, lids)
    bake(lids)
    bake([obs[n] for n in marks if n.startswith("wheel")], [o for n, o in obs.items() if n not in marks or not n.startswith("wheel")] + [ground])
    for name, (edge, wear) in marks.items():
        at = obs[name].data.color_attributes["shade"]
        c = np.zeros(len(edge) * 4, np.float32)
        at.data.foreach_get("color", c)
        c = c.reshape(-1, 4)
        shade = unbury(np.clip(c[:, 0], 0, 1), obs[name].data)
        c[:] = np.stack([edge, shade, wear, np.ones(len(edge))], 1)
        at.data.foreach_set("color", c.ravel())
    bpy.data.objects.remove(ground)
    root = bpy.data.objects.new(car, None)
    bpy.context.scene.collection.objects.link(root)
    for ob in obs.values():
        ob.parent = root
    path = os.path.abspath(os.path.join(OUT, car + ".glb"))
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_apply=False, export_normals=True,
                              export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_extras=False,
                              export_animations=False, export_materials="EXPORT")
    print("%s: %d triangles, %d kB" % (car, total, os.path.getsize(path) // 1024))
    for name, part in parts.items():
        print("   %-9s %6d" % (name, part.tris()))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for what in sys.argv[1:] or ["textures", "muscle", "pickup", "buggy", "hatch", "van", "rod"]:
        if what == "textures":
            importlib.import_module("car_textures").build(OUT)
        else:
            build(what)
