class_name TownKit
extends RefCounted
## Small tools shared by Old Town's pieces and dressing: model parts with their real
## materials, solid bodies, and bricks that fly as a pure function of time.

const MODELS := "res://maps/old_town/models/%s.glb"

static var _parts := {}


## Every mesh in a model file by name, wearing the shared materials.
static func parts(file: String) -> Dictionary:
	if not _parts.has(file):
		var found := {}
		var root := (load(MODELS % file) as PackedScene).instantiate()
		for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			for i in m.mesh.get_surface_count():
				var id := StringName(m.mesh.surface_get_material(i).resource_name)
				m.mesh.surface_set_material(i, MatLib.get_material(id))
			found[String(m.name)] = {"mesh": m.mesh, "at": m.position}
		root.free()
		_parts[file] = found
	return _parts[file]


static func mesh(file: String, part: String) -> Mesh:
	return parts(file)[part]["mesh"]


static func place(parent: Node3D, shape: Mesh, at: Transform3D, material: Material = null) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = shape
	m.material_override = material
	parent.add_child(m)
	m.transform = at
	return m


## Many meshes as one, a surface for each material. `list` holds [mesh, transform] and, if
## wanted, a stand-in for the first surface's material.
static func merge(list: Array) -> ArrayMesh:
	var tools := {}
	for entry: Array in list:
		var from: Mesh = entry[0]
		for i in from.get_surface_count():
			var mat := from.surface_get_material(i)
			if i == 0 and entry.size() > 2 and entry[2]:
				mat = entry[2]
			if not tools.has(mat):
				tools[mat] = SurfaceTool.new()
			(tools[mat] as SurfaceTool).append_from(from, i, entry[1])
	var out := ArrayMesh.new()
	for mat: Material in tools:
		(tools[mat] as SurfaceTool).commit(out)
		out.surface_set_material(out.get_surface_count() - 1, mat)
	return out


## Lays a one-metre cable from `a` to `b`.
static func stretched(a: Vector3, b: Vector3) -> Transform3D:
	var d := b - a
	var up := d.normalized()
	var x := up.cross(Vector3(0.31, 0.2, 0.93)).normalized()
	return Transform3D(Basis(x, d, x.cross(up)), a)


static func body(parent: Node, layer: int) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = layer
	b.collision_mask = 0
	parent.add_child(b)
	return b


static func add_shape(to: CollisionObject3D, shape: Shape3D, at := Transform3D.IDENTITY) -> CollisionShape3D:
	var c := CollisionShape3D.new()
	c.shape = shape
	c.transform = at
	to.add_child(c)
	return c


static func box(size: Vector3) -> BoxShape3D:
	var b := BoxShape3D.new()
	b.size = size
	return b


static func trimesh(from: Mesh) -> ConcavePolygonShape3D:
	var t := from.create_trimesh_shape()
	t.backface_collision = true
	return t


static func enable(node: Node, on: bool) -> void:
	node.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED


## A thrown thing: where it is `k` (0 to 1) of the way through a flight of `seconds`.
static func arc(from: Vector3, to: Vector3, k: float, seconds: float, gravity := 14.0) -> Vector3:
	return from.lerp(to, k) + Vector3.UP * 0.5 * gravity * seconds * seconds * k * (1.0 - k)


## Add one flying brick to a list for scatter(): [transform, colour, custom], as
## tumble.gdshader reads them. INF as `from` means it never moves.
static func add_bit(
	list: Array, rng: RandomNumberGenerator, p: Vector3, from: Vector3, t0: float, flight: float, size := 1.0
) -> void:
	var b := Basis.from_euler(Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, rng.randf_range(-0.5, 0.5)))
	var start := from - p if from.is_finite() else Vector3.ZERO
	list.append(
		[
			Transform3D(b.scaled(Vector3.ONE * rng.randf_range(0.9, 1.55) * size), p),
			Color(rng.randf(), flight, rng.randf()),
			Color(start.x, start.y, start.z, t0)
		]
	)


static func scatter(shape: Mesh, list: Array, parent: Node3D, material: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = shape
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, list[i][0])
		mm.set_instance_color(i, list[i][1])
		mm.set_instance_custom_data(i, list[i][2])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = material
	# Too small and too many to be worth a shadow each; contact shading grounds them.
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Bricks in flight leave the box around their resting places.
	node.extra_cull_margin = 20.0
	parent.add_child(node)
	return node


## A copy of the flying-brick material with its own clock and, if named, another surface.
static func tumbling(surface := "", tone := Vector3.ONE) -> ShaderMaterial:
	var m := MatLib.get_material(&"tumble").duplicate() as ShaderMaterial
	m.set_shader_parameter(&"tone", tone)
	if surface != "":
		for map: Array in [["albedo_tex", "a"], ["normal_tex", "n"], ["orm_tex", "orm"]]:
			m.set_shader_parameter(map[0], load("res://assets/textures/%s_%s.webp" % [surface, map[1]]))
	return m


static func flame(parent: Node3D, at: Vector3, size: Vector2, seed_value: float) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	q.center_offset = Vector3(0, 0.5, 0)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/materials/flame.gdshader")
	mat.set_shader_parameter(&"grime_tex", load("res://assets/textures/grime.webp"))
	mat.set_shader_parameter(&"seed", seed_value)
	var m := place(parent, q, Transform3D(Basis.from_scale(Vector3(size.x, size.y, 1.0)), at), mat)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.extra_cull_margin = size.y
	return m
