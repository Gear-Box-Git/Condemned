class_name RoadBuilder
extends RefCounted
## Sweeps a cross-section along a TrackLine. Every map's road, kerbs and pavements come
## from here, so the drawn road is always the road the rules measure.
##
## UV is in metres: u across (0 at the centre line, right positive), v along.


## `profile` is an array of Vector2(lateral, height) from left to right. Pass `v_from` when
## a road is built in parts, so markings and wear carry on across the joins.
static func sweep(
	line: TrackLine, profile: PackedVector2Array, s_from := 0.0, s_to := -1.0, step := 1.5, v_from := 0.0
) -> ArrayMesh:
	var span := line.length if s_to < 0.0 else (s_to - s_from)
	var rows := maxi(int(ceil(span / step)), 1)
	var full := line.closed and s_to < 0.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in rows + 1:
		var s := s_from + span * r / rows
		var at := line.wrap_s(s) if not (full and r == rows) else s_from
		var p := line.point(at)
		var right := line.right(at)
		for v in profile:
			st.set_uv(Vector2(v.x, v_from + span * r / rows))
			st.add_vertex(p + right * v.x + Vector3.UP * v.y)
	var w := profile.size()
	for r in rows:
		for c in w - 1:
			var a := r * w + c
			for i: int in [a, a + w, a + 1, a + 1, a + w, a + w + 1]:
				st.add_index(i)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


static func add(
	parent: Node3D, mesh: Mesh, material: Material, solid := true, layer := Car.LAYER_GROUND
) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = material
	parent.add_child(m)
	if solid:
		var body := StaticBody3D.new()
		body.collision_layer = layer
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		var tri := mesh.create_trimesh_shape()
		tri.backface_collision = true
		shape.shape = tri
		body.add_child(shape)
		m.add_child(body)
	return m
