class_name DeckKit
extends RefCounted
## Tools for a roof that comes apart: its slabs, and how to share meshes out between them.

const MODELS := "res://maps/top_deck/models/%s.glb"
## The roof breaks along these lines of x. West of the first it never moves.
const FOLDS := [8.0, 34.0, 60.0, 81.0]
const CROWN: Array[Vector2] = [
	Vector2(-5.6, 0.035), Vector2(-2.8, 0.06), Vector2(0, 0.07), Vector2(2.8, 0.06), Vector2(5.6, 0.035)
]


static func part(file: String, name: String) -> Mesh:
	return TownKit.mesh(MODELS % file, name)


## 0 for the part that stays, 1 to 3 for the slabs from the middle outward.
static func section(x: float) -> int:
	return 0 if x < FOLDS[0] else (1 if x < FOLDS[1] else (2 if x < FOLDS[2] else 3))


## One mesh into four, cut along the folds. Entries are null where nothing is left.
static func split(mesh: Mesh) -> Array[ArrayMesh]:
	var bounds := [-INF, FOLDS[0], FOLDS[1], FOLDS[2], INF]
	var out: Array[ArrayMesh] = []
	for i in 4:
		out.append(_between(mesh, bounds[i], bounds[i + 1]))
	return out


static func _between(mesh: Mesh, lo: float, hi: float) -> ArrayMesh:
	var a := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var ids: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var some := false
	for i in range(0, ids.size(), 3):
		var poly := []
		for k in 3:
			var v := ids[i + k]
			poly.append([points[v], normals[v], uvs[v]])
		poly = _clip(_clip(poly, lo, 1.0), hi, -1.0)
		for k in range(1, poly.size() - 1):
			some = true
			for v: Array in [poly[0], poly[k], poly[k + 1]]:
				st.set_normal(v[1])
				st.set_uv(v[2])
				st.add_vertex(v[0])
	if not some:
		return null
	st.index()
	st.generate_tangents()
	return st.commit()


## Keep the part of a polygon on one side of x = at.
static func _clip(poly: Array, at: float, side: float) -> Array:
	if not is_finite(at):
		return poly
	var out := []
	for i in poly.size():
		var p: Array = poly[i]
		var q: Array = poly[(i + 1) % poly.size()]
		var dp := ((p[0] as Vector3).x - at) * side
		var dq := ((q[0] as Vector3).x - at) * side
		if dp >= 0.0:
			out.append(p)
		if (dp > 0.0 and dq < 0.0) or (dp < 0.0 and dq > 0.0):
			var k := dp / (dp - dq)
			out.append([p[0].lerp(q[0], k), (p[1].lerp(q[1], k) as Vector3).normalized(), p[2].lerp(q[2], k)])
	return out


## A flat sheet of roof, UV in roof metres.
static func sheet(r: Rect2, y: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for i: int in [0, 1, 2, 0, 2, 3]:
		st.set_normal(Vector3.UP)
		st.set_uv(c[i])
		st.add_vertex(Vector3(c[i].x, y, c[i].y))
	st.index()
	st.generate_tangents()
	return st.commit()


## A box with UVs in metres on every face.
static func block(size: Vector3, at: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := size * 0.5
	for axis in 3:
		for sg: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = sg
			var u := Vector3.UP.cross(n) if axis != 1 else Vector3.RIGHT
			var v := n.cross(u)
			for c: Vector2 in [
				Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1)
			]:
				var p := (n + u * c.x + v * c.y) * h
				st.set_normal(n)
				st.set_uv(Vector2((at + p).dot(u), -(at + p).dot(v)))
				st.add_vertex(at + p)
	st.index()
	st.generate_tangents()
	return st.commit()


## A jagged line across the roof at x: a dark opening with a chipped, paler rim.
static func crack(x: float, z0: float, z1: float, width: float, seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for layer: Array in [[2.0, 0.082, Color(0.17, 0.16, 0.145)], [1.0, 0.088, Color(0.02, 0.018, 0.016)]]:
		rng.seed = seed_value
		var rows: Array[Vector3] = []
		var z := z0
		while z < z1:
			var mid := x + rng.randf_range(-0.16, 0.16)
			var w: float = width * rng.randf_range(0.35, 1.0) * layer[0] * 0.5
			rows.append(Vector3(mid - w - rng.randf() * width * (layer[0] - 1.0) * 0.4, z, mid + w))
			z += rng.randf_range(0.25, 0.8)
		for i in rows.size() - 1:
			var a := rows[i]
			var b := rows[i + 1]
			for v: Vector3 in [
				Vector3(a.x, layer[1], a.y),
				Vector3(a.z, layer[1], a.y),
				Vector3(b.z, layer[1], b.y),
				Vector3(a.x, layer[1], a.y),
				Vector3(b.z, layer[1], b.y),
				Vector3(b.x, layer[1], b.y)
			]:
				st.set_normal(Vector3.UP)
				st.set_color(layer[2])
				st.add_vertex(v)
	return st.commit()


## Height of the standing roof at a point: the road's crown, the kerb, or bare deck.
static func ground(line: TrackLine, p: Vector3) -> float:
	var off := absf(line.project(p).y)
	if off > 6.3:
		return 0.0
	if off > 5.6:
		return 0.11
	return lerpf(0.07, 0.035, pow(off / 5.6, 1.6))


## A ragged round of water lying on the roof, `size` metres from the middle to the rim.
static func pool(
	line: TrackLine, at: Vector3, size: Vector2, turn: float, seed_value: float, rings := 9
) -> ArrayMesh:
	var spokes := 44
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in rings + 1:
		for k in spokes:
			var a := TAU * k / spokes
			var f := r / float(rings)
			var wave := 1.0 + 0.13 * sin(a * 3.0 + seed_value) + 0.08 * sin(a * 5.0 + seed_value * 2.3)
			var q := (Vector2(cos(a), sin(a)) * f * wave * size).rotated(turn)
			var p := at + Vector3(q.x, 0, q.y)
			p.y = ground(line, p) + 0.015
			st.set_uv(Vector2(p.x, p.z))
			st.set_uv2(Vector2(f, 0))
			st.set_normal(Vector3.UP)
			st.add_vertex(p)
	for r in rings:
		for k in spokes:
			var a := r * spokes + k
			var b := r * spokes + (k + 1) % spokes
			for i: int in [a, b, a + spokes, b, b + spokes, a + spokes]:
				st.add_index(i)
	return st.commit()


static func water(sheeted := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://maps/top_deck/water.gdshader")
	m.set_shader_parameter(&"grime_tex", load("res://assets/textures/grime.webp"))
	m.set_shader_parameter(&"sheet", 1.0 if sheeted else 0.0)
	return m


## A painted or cracked thing that is only vertex colours.
static func flat(rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = rough
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m
