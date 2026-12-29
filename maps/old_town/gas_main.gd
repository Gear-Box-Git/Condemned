class_name GasMain
extends DemolitionPiece
## Piece C. Gas under the main straight: the road hisses, bulges, then blows into a crater
## that leaves one lane on the infield side.
##
## It owns the road between S_FROM and S_TO. The plates that lie over the pipe in stage 2
## are the very ones that end up round the rim.

const S_FROM := 41.0
const S_TO := 57.0
## Cross-section of the whole road, shared with the map's sweep.
const CROWN: Array[Vector2] = [
	Vector2(-5.6, 0), Vector2(-2.8, 0.05), Vector2(0, 0.07), Vector2(2.8, 0.05), Vector2(5.6, 0)
]
const HALF_ROAD := 5.6
const AT_S := 49.0
const AT_LAT := 1.4
const RADIUS := 4.25
const DEPTH := 1.2
const LIP := 0.14
## Seconds after release when it goes up.
const BLAST := 0.95
const FALL := 2.6
const SPOKES := 120
## The street lamp that comes down beside the free lane.
const LAMP_S := 45.0
const LAMP_LAT := -10.45
const LAMP_REACH := Vector2(5.6, 3.55)

var _line: TrackLine
var _stage := 0
var _rim := PackedFloat32Array()
var _flat: Node3D
var _open: Node3D
var _marks: Node3D
var _setts: Node3D
var _steam: GPUParticles3D
var _small_fire: Node3D
var _wreck: Node3D
var _lamp: MeshInstance3D
var _body_flat: StaticBody3D
var _body_bulge: StaticBody3D
var _body_pit: StaticBody3D
var _body_solid: StaticBody3D
## [node, middle on the road (local), rest, start of flight, seconds, spin axis, turns]
var _plates: Array[Array] = []
## The same plates at rest, drawn as one.
var _settled: MeshInstance3D
var _flying: Array[ShaderMaterial] = []


func setup(map: GameMap, pit: Rect2) -> void:
	index = 2
	title = "Gas main"
	fall_seconds = FALL
	_line = map.routes.main
	badge_standing = _at(0, 0) + Vector3.UP * 3.0
	badge_down = _at(0, 0) + Vector3.UP * 2.2
	for k in 20:
		var v := Vector2.from_angle(TAU * k / 20.0) * (RADIUS + 0.5)
		var p := _at(v.x, v.y)
		landing_zone.append(Vector2(p.x, p.z))
	var stretch := map.routes.add_stretch(S_FROM, S_TO, 4)
	stretch.lat_min = -6.6
	stretch.lat_max = -2.6
	_make_rim()
	_build_road(pit)
	_build_plates()
	_build_signs()
	_build_wreck()
	_build_lamp()
	_build_clods()
	var lying := []
	for p in _plates:
		lying.append([(p[0] as MeshInstance3D).mesh, p[3]])
	_settled = TownKit.place(_wreck, TownKit.merge(lying), Transform3D.IDENTITY)
	Bus.piece_impact.connect(_on_impact)
	Bus.piece_falling.connect(_on_falling)
	Bus.piece_cracked.connect(_on_cracked)
	reset_piece()


## World place `along` and `out` metres from the middle of the crater, on the flat.
func _at(along: float, out: float, y := 0.0) -> Vector3:
	return _line.point(AT_S + along, AT_LAT + out) + Vector3.UP * y


static func crown(lat: float) -> float:
	for i in CROWN.size() - 1:
		if lat <= CROWN[i + 1].x:
			return lerpf(CROWN[i].y, CROWN[i + 1].y, inverse_lerp(CROWN[i].x, CROWN[i + 1].x, maxf(lat, CROWN[i].x)))
	return 0.0


## Top of whatever is there: road, kerb, pavement or waste ground.
static func street_height(lat: float) -> float:
	var x := absf(lat)
	return crown(lat) if x < HALF_ROAD else (0.13 if x < 9.6 else -0.03)


## Ragged edge of the hole, one radius for each spoke, kept off the kerb and the lane.
func _make_rim() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var knots := PackedFloat32Array()
	for k in 40:
		knots.append(RADIUS + rng.randf_range(-0.42, 0.3))
	for i in SPOKES:
		var f := i / 3.0
		var r := lerpf(knots[int(f)], knots[(int(f) + 1) % 40], f - int(f))
		var up := sin(TAU * i / SPOKES)
		var room := 4.05 if up > 0.0 else 4.25
		_rim.append(minf(r, room / maxf(absf(up), 0.01)))


func _rim_at(a: float) -> float:
	var f := fposmod(a / TAU, 1.0) * SPOKES
	return lerpf(_rim[int(f) % SPOKES], _rim[(int(f) + 1) % SPOKES], f - int(f))


## How far below the street the bowl is, for a car. `q` is 0 in the middle, 1 at the rim.
static func bowl(q: float) -> float:
	return DEPTH * (1.0 - smoothstep(0.16, 1.0, q))


## Rings of quads round the crater's middle. `spot` gives [position, uv, colour] for a
## spoke angle and a ring number.
func _rings(angles: PackedFloat32Array, rows: int, spot: Callable) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := angles.size()
	for r in rows + 1:
		for a in angles:
			var v: Array = spot.call(a, r)
			st.set_uv(v[1])
			st.set_color(v[2])
			st.add_vertex(v[0])
	for r in rows:
		for c in w - 1:
			var a := r * w + c
			for i: int in [a, a + w, a + 1, a + 1, a + w, a + w + 1]:
				st.add_index(i)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


func _spokes(corners: bool) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in SPOKES:
		out.append(TAU * i / SPOKES)
	if corners:
		# Meet the rest of the road point for point.
		for along: float in [S_FROM - AT_S, S_TO - AT_S]:
			for c in CROWN:
				out.append(fposmod(Vector2(along, c.x - AT_LAT).angle(), TAU))
	out.sort()
	out.append(TAU)
	return out


## Road from `inner` (share of the rim's radius) out to the edges of the stretch.
func _road_mesh(inner: float, lift: float) -> ArrayMesh:
	var rows := 14
	return _rings(
		_spokes(true),
		rows,
		func(a: float, r: int) -> Array:
			var dir := Vector2.from_angle(a)
			var far := INF
			if absf(dir.x) > 1e-4:
				far = minf(far, (S_TO - AT_S) / absf(dir.x))
			if absf(dir.y) > 1e-4:
				far = minf(far, (HALF_ROAD - signf(dir.y) * AT_LAT) / absf(dir.y))
			var near := _rim_at(a) * inner
			var d := lerpf(near, far, r / float(rows))
			var v := dir * d
			var lat := AT_LAT + v.y
			var dome := maxf(1.0 - d / (RADIUS * 0.96), 0.0)
			var y := crown(lat) + lift * smoothstep(0.0, 0.9, dome)
			return [_at(v.x, v.y, y), Vector2(lat, AT_S + v.x - S_TO), Color.WHITE]
	)


func _bowl_mesh(drawn: bool) -> ArrayMesh:
	var rows := 16
	var noise := FastNoiseLite.new()
	noise.seed = 4
	noise.frequency = 0.5
	return _rings(
		_spokes(false),
		rows,
		func(a: float, r: int) -> Array:
			var q := r / float(rows)
			var v := Vector2.from_angle(a) * _rim_at(a) * q
			var y := crown(AT_LAT + v.y) - bowl(q)
			var burnt := 0.8
			if drawn:
				y -= LIP * smoothstep(0.75, 1.0, q)
				y += noise.get_noise_2d(v.x * 2.0, v.y * 2.0) * 0.16 * (1.0 - q * q)
				burnt = lerpf(0.13, 0.5, smoothstep(0.15, 1.0, q)) + noise.get_noise_2d(v.x + 40.0, v.y) * 0.2
			return [_at(v.x, v.y, y), v, Color(burnt, burnt * 0.96, burnt * 0.92)]
	)


## The broken edge of the asphalt, seen from inside the hole.
func _lip_mesh() -> ArrayMesh:
	return _rings(
		_spokes(false),
		1,
		func(a: float, r: int) -> Array:
			var v := Vector2.from_angle(a) * _rim_at(a) * (1.0 if r else 0.985)
			var y := crown(AT_LAT + v.y) - (0.0 if r else LIP + 0.03)
			return [
				_at(v.x, v.y, y), Vector2(a * RADIUS, r * 0.15), Color(0.5, 0.48, 0.46) if r else Color(0.75, 0.7, 0.62)
			]
	)


func _build_road(pit: Rect2) -> void:
	var asphalt := MatLib.get_material(&"asphalt")
	_flat = Node3D.new()
	add_child(_flat)
	_open = Node3D.new()
	add_child(_open)
	var whole := _road_mesh(0.0, 0.0)
	var broken := _road_mesh(1.0, 0.0)
	TownKit.place(_flat, whole, Transform3D.IDENTITY, asphalt)
	TownKit.place(_open, broken, Transform3D.IDENTITY, asphalt)
	TownKit.place(_open, _bowl_mesh(true), Transform3D.IDENTITY, MatLib.get_material(&"dirt"))
	TownKit.place(_open, _lip_mesh(), Transform3D.IDENTITY, MatLib.get_material(&"concrete"))
	_body_flat = TownKit.body(self, Car.LAYER_GROUND)
	TownKit.add_shape(_body_flat, TownKit.trimesh(whole))
	_body_bulge = TownKit.body(self, Car.LAYER_GROUND)
	TownKit.add_shape(_body_bulge, TownKit.trimesh(_road_mesh(0.0, 0.15)))
	# Solid earth under both while the main holds.
	var fill := TownKit.box(Vector3(pit.size.x, 2.0, pit.size.y))
	var mid := Transform3D(Basis(), Vector3(pit.get_center().x, -1.04, pit.get_center().y))
	TownKit.add_shape(_body_flat, fill, mid)
	TownKit.add_shape(_body_bulge, fill, mid)
	_body_pit = TownKit.body(self, Car.LAYER_GROUND)
	TownKit.add_shape(_body_pit, TownKit.trimesh(broken))
	var dug := TownKit.body(_body_pit, Car.LAYER_GROUND)
	dug.set_meta(&"rough", true)
	TownKit.add_shape(dug, TownKit.trimesh(_bowl_mesh(false)))


# The plates


## Cut the hole's outline into plates round a few seeds; shared edges get the same wobble.
func _build_plates() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var hole := PackedVector2Array()
	for i in SPOKES:
		hole.append(Vector2.from_angle(TAU * i / SPOKES) * _rim[i])
	var seeds := PackedVector2Array()
	for ring: Vector3 in [Vector3(1, 0.4, 0), Vector3(5, 1.9, 0.4), Vector3(10, 3.6, 0.1)]:
		for k in int(ring.x):
			var a := TAU * (k + ring.z + rng.randf_range(-0.22, 0.22)) / ring.x
			seeds.append(Vector2.from_angle(a) * (ring.y + rng.randf_range(-0.3, 0.3)))
	var wobble := FastNoiseLite.new()
	wobble.seed = 8
	wobble.frequency = 0.9
	_body_solid = TownKit.body(self, Car.LAYER_SCENERY)
	for k in seeds.size():
		var poly := hole
		for j in seeds.size():
			if j != k:
				poly = _cut(poly, (seeds[k] + seeds[j]) * 0.5, (seeds[j] - seeds[k]).normalized())
		var fine := PackedVector2Array()
		for i in poly.size():
			var a := poly[i]
			var b := poly[(i + 1) % poly.size()]
			var n := maxi(int(ceil(a.distance_to(b) / 0.35)), 1)
			for q in n:
				var p := a.lerp(b, q / float(n))
				var inside := 1.0 - smoothstep(0.86, 0.97, p.length() / _rim_at(p.angle()))
				p += Vector2(wobble.get_noise_2d(p.x, p.y), wobble.get_noise_2d(p.y + 50.0, p.x)) * 0.42 * inside
				if fine.is_empty() or fine[-1].distance_to(p) > 0.02:
					fine.append(p)
		_add_plate(fine, k, rng)


## Keep the side of `poly` that lies behind the line through `at` with normal `n`.
static func _cut(poly: PackedVector2Array, at: Vector2, n: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var da := (a - at).dot(n)
		var db := (b - at).dot(n)
		if da <= 0.0:
			out.append(a)
		if (da < 0.0 and db > 0.0) or (da > 0.0 and db < 0.0):
			out.append(a.lerp(b, da / (da - db)))
	return out


func _add_plate(poly: PackedVector2Array, k: int, rng: RandomNumberGenerator) -> void:
	var tris := Geometry2D.triangulate_polygon(poly)
	if tris.is_empty():
		return
	var mid := Vector2.ZERO
	for p in poly:
		mid += p / poly.size()
	var low := PackedVector2Array()
	for p in poly:
		low.append(mid + (p - mid) * rng.randf_range(0.86, 0.97))
	var origin := _at(mid.x, mid.y, crown(AT_LAT + mid.y))
	var top := SurfaceTool.new()
	top.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rest := SurfaceTool.new()
	rest.begin(Mesh.PRIMITIVE_TRIANGLES)
	var thick := 0.19
	var high := func(p: Vector2) -> Vector3: return _at(p.x, p.y, crown(AT_LAT + p.y)) - origin
	var under := func(p: Vector2) -> Vector3: return _at(p.x, p.y, crown(AT_LAT + p.y) - thick) - origin
	for i in range(0, tris.size(), 3):
		var q := [tris[i], tris[i + 1], tris[i + 2]]
		var turn := (poly[q[1]] - poly[q[0]]).cross(poly[q[2]] - poly[q[0]])
		if turn < 0.0:
			q.reverse()
		for j: int in q:
			top.set_normal(Vector3.UP)
			top.set_uv(Vector2(AT_LAT + poly[j].y, AT_S + poly[j].x - S_TO))
			top.add_vertex(high.call(poly[j]))
		q.reverse()
		for j: int in q:
			rest.set_normal(Vector3.DOWN)
			rest.set_uv(low[j])
			rest.set_color(Color(0.55, 0.5, 0.43))
			rest.add_vertex(under.call(low[j]))
	for i in poly.size():
		var j := (i + 1) % poly.size()
		var a: Vector3 = high.call(poly[i])
		var b: Vector3 = high.call(poly[j])
		var c: Vector3 = under.call(low[j])
		var d: Vector3 = under.call(low[i])
		var n := (b - a).cross(Vector3.UP).normalized()
		if n.dot(a + b) < 0.0:
			n = -n
		var wide := a.distance_to(b)
		for band: Array in [[0.0, 0.32, Color(0.2, 0.195, 0.19)], [0.32, 1.0, Color(0.72, 0.66, 0.57)]]:
			var f: float = band[0]
			var g: float = band[1]
			var quad := [a.lerp(d, f), b.lerp(c, f), b.lerp(c, g), a.lerp(d, g)]
			var uv := [Vector2(0, f), Vector2(wide, f), Vector2(wide, g), Vector2(0, g)]
			var order := [0, 1, 2, 0, 2, 3]
			if ((quad[1] - quad[0]) as Vector3).cross(quad[2] - quad[0]).dot(n) > 0.0:
				order.reverse()
			for v: int in order:
				rest.set_normal(n)
				rest.set_uv(uv[v] * Vector2(1.0, thick) + Vector2(k, i * 0.4))
				rest.set_color(band[2])
				rest.add_vertex(quad[v])
	top.generate_tangents()
	rest.generate_tangents()
	var mesh := top.commit()
	rest.commit(mesh)
	mesh.surface_set_material(0, MatLib.get_material(&"asphalt"))
	mesh.surface_set_material(1, MatLib.get_material(&"concrete"))
	var node := TownKit.place(_open, mesh, Transform3D(Basis(), origin))
	var lie := _plate_rest(mid, k, rng)
	var seconds := rng.randf_range(0.8, 1.05) + (0.35 if k < 6 else 0.0)
	var axis := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.3, 0.3), rng.randf_range(-1, 1)).normalized()
	_plates.append([node, mid, origin, lie, BLAST + rng.randf() * 0.06, seconds, axis, TAU * (1 if k % 2 else -1)])
	if _line.project(lie.origin, AT_S).y > 4.4:
		var hull := TownKit.add_shape(_body_solid, mesh.create_convex_shape(), lie)
		hull.name = "plate_%d" % k


## Rim plates lean back against the edge they came from, inner ones fly to the pavement
## or drop back in. None comes to rest in the free lane.
func _plate_rest(mid: Vector2, k: int, rng: RandomNumberGenerator) -> Transform3D:
	var to := mid.normalized() * rng.randf_range(4.75, 5.3)
	var lean := rng.randf_range(0.28, 0.6)
	if k < 6:
		to = [
			Vector2(-3.1, 6.0),
			Vector2(6.6, 3.6),
			Vector2(1.2, 6.9),
			Vector2(-6.4, 1.8),
			Vector2(-1.3, -1.6),
			Vector2(3.6, 6.4)
		][k]
		lean = rng.randf_range(0.05, 0.3)
	elif to.y < -1.9:  # toward the lane: slides back in
		to = mid * 0.62
	var dir := to.normalized()
	var world := _at(to.x, to.y)
	var out := (_at(to.x + dir.x * 0.1, to.y + dir.y * 0.1) - world).normalized()
	var q := to.length() / _rim_at(to.angle())
	var y := street_height(AT_LAT + to.y) + 0.17 + sin(lean) * 0.35
	var tip := Basis(Vector3.UP.cross(out).normalized(), lean)
	if q < 1.0:
		y = crown(AT_LAT + to.y) - bowl(q) + 0.2
		tip = Basis(Vector3.UP.cross(out).normalized(), -0.42 * smoothstep(0.1, 0.5, q))
	var turn := Basis(Vector3.UP, rng.randf_range(-0.5, 0.5))
	world.y = y
	return Transform3D(tip * turn, world)


# Signs of gas, and what is left


func _build_signs() -> void:
	_marks = Node3D.new()
	add_child(_marks)
	var burst := Decal.new()
	burst.size = Vector3(11.0, 1.0, 11.0)
	burst.texture_albedo = load("res://assets/textures/road_burst.webp")
	burst.cull_mask = 1
	_marks.add_child(burst)
	burst.position = _at(0, 0)
	burst.rotation.y = 0.4
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	# Setts worked loose along the outer pavement.
	_setts = Node3D.new()
	add_child(_setts)
	var list := []
	for i in 46:
		var p := _at(rng.randfn(0.0, 1.5), 5.7 + rng.randfn(0.0, 0.55))
		var lift := maxf(0.17 - 0.05 * absf(_line.project(p, AT_S).x - AT_S), 0.0) + rng.randf() * 0.05
		p.y = 0.12 + lift
		var turn := Basis.from_euler(
			Vector3(
				rng.randfn(0.0, 0.32), rng.randfn(0.0, 0.3) + (PI * 0.5 if i % 7 == 0 else 0.0), rng.randfn(0.0, 0.32)
			)
		)
		list.append(Transform3D(turn, p))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = TownKit.mesh("gas_main", "sett")
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, list[i])
	var setts := MultiMeshInstance3D.new()
	setts.multimesh = mm
	_setts.add_child(setts)
	# Thin, pale and downwind of the drain; it never covers the road.
	_steam = GPUParticles3D.new()
	_steam.amount = 14
	_steam.lifetime = 1.5
	_steam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3(0.25, 1, 0.5)
	m.spread = 9.0
	m.initial_velocity_min = 1.7
	m.initial_velocity_max = 2.6
	m.gravity = Vector3(0.6, 0.1, 0.9)
	m.scale_min = 0.6
	m.scale_max = 1.1
	m.angle_max = 360.0
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.25))
	grow.add_point(Vector2(1, 1))
	var grow_tex := CurveTexture.new()
	grow_tex.curve = grow
	m.scale_curve = grow_tex
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.75))
	fade.set_color(1, Color(1, 1, 1, 0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	m.color_ramp = ramp
	_steam.process_material = m
	_steam.draw_pass_1 = Fx.puff_mesh(0.85, Color(0.9, 0.9, 0.88, 0.34))
	add_child(_steam)
	_steam.position = _line.point(44.0, 5.35) + Vector3.UP * 0.06
	_small_fire = Node3D.new()
	add_child(_small_fire)
	TownKit.flame(_small_fire, _at(0.5, -0.4, 0.12), Vector2(0.75, 1.0), 0.2)
	TownKit.flame(_small_fire, _at(-0.6, 0.7, 0.12), Vector2(0.55, 0.7), 0.6)


func _build_wreck() -> void:
	_wreck = Node3D.new()
	add_child(_wreck)
	var soot := Decal.new()
	soot.size = Vector3(15.5, 1.2, 14.0)
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.52, 1.0])
	grad.colors = PackedColorArray(
		[Color(0.03, 0.028, 0.025, 0.85), Color(0.03, 0.028, 0.025, 0.7), Color(0.03, 0.028, 0.025, 0.0)]
	)
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	soot.texture_albedo = tex
	soot.cull_mask = 1
	_wreck.add_child(soot)
	soot.position = _at(0, 0)
	var along := _line.tangent(AT_S)
	for half: Array in [["pipe_a", 1.0, -0.62, 0.05], ["pipe_b", -1.0, -0.74, -0.09]]:
		var way: float = half[1]
		var b := Basis.looking_at(-along * way).rotated(Vector3.UP, 0.12) * Basis(Vector3.RIGHT, half[3])
		TownKit.place(_wreck, TownKit.mesh("gas_main", half[0]), Transform3D(b, _at(-0.55 * way, 0.1 * way, half[2])))
	TownKit.flame(_wreck, _at(-0.35, -0.1, -0.75), Vector2(1.25, 2.0), 0.1)
	TownKit.flame(_wreck, _at(0.1, 0.25, -0.8), Vector2(0.95, 1.4), 0.5)
	TownKit.flame(_wreck, _at(1.5, 0.9, -1.0), Vector2(0.6, 0.7), 0.8)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.55, 0.22)
	glow.light_energy = 2.2
	glow.omni_range = 6.0
	_wreck.add_child(glow)
	glow.position = _at(0, 0, 0.1)


func _build_lamp() -> void:
	var base := _line.point(LAMP_S, LAMP_LAT)
	var out := -_line.right(LAMP_S)
	_lamp = TownKit.place(self, TownKit.mesh("lamp", "lamp"), Transform3D(Basis.looking_at(out), base))
	var lie := _lamp_down()
	TownKit.add_shape(_body_solid, TownKit.box(Vector3(0.7, 6.9, 0.7)), lie * Transform3D(Basis(), Vector3(0, 3.45, 0)))


func _lamp_down() -> Transform3D:
	var along := _line.tangent(LAMP_S)
	var way := (along * LAMP_REACH.x + _line.right(LAMP_S) * LAMP_REACH.y).normalized()
	# Flat on the pavement, its arm turned away from the lane.
	var arm := Vector3.UP.cross(way).normalized()
	if arm.dot(_line.right(LAMP_S)) > 0.0:
		arm = -arm
	var b := Basis(way.cross(-arm), way, -arm)
	return Transform3D(b, _line.point(LAMP_S, LAMP_LAT) + Vector3.UP * 0.3)


func _build_clods() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 55
	var groups := [
		["asphalt", "gas_main", ["slab_3", "slab_2"], Vector3(0.5, 0.52, 0.56)],
		["dirt", "chimney_bits", ["lump_0", "lump_1", "half"], Vector3(0.36, 0.34, 0.32)]
	]
	for g: Array in groups:
		var mat := TownKit.tumbling(g[0], g[3])
		_flying.append(mat)
		for part: String in g[2]:
			var list := []
			var slab: bool = part.begins_with("slab")
			var want := 26 if slab else 130
			while list.size() < want:
				var a := rng.randf() * TAU
				var r := 3.6 + absf(rng.randfn(0.0, 2.6))
				var v := Vector2.from_angle(a) * r
				var lat := AT_LAT + v.y
				# Nothing but crumbs in the free lane.
				if lat < -1.9 and (slab or rng.randf() < 0.85):
					continue
				if lat > 13.0 or absf(v.x) > 11.0:
					continue
				var q := r / _rim_at(a)
				var y := street_height(lat) if q > 1.0 else crown(lat) - bowl(q)
				var size := (
					(rng.randf_range(0.35, 0.75) if slab else rng.randf_range(0.4, 0.95)) * (0.6 if lat < -1.9 else 1.0)
				)
				var from := _at(v.x * 0.3, v.y * 0.3, -0.3)
				var flight := rng.randf_range(0.6, 1.55)
				TownKit.add_bit(list, rng, _at(v.x, v.y, y + 0.04), from, BLAST + rng.randf() * 0.05, flight, size)
			TownKit.scatter(TownKit.mesh(g[1], part), list, _wreck, mat)


# Motion


func _physics_process(dt: float) -> void:
	super(dt)
	if state == State.WARNING:
		_pose(minf(_t - WARNING_SECONDS, -0.001))


## Below zero is the warning, when the road only trembles.
func _pose(t: float) -> void:
	var blown := t >= BLAST
	var loose := _stage >= 2 or t != 0.0
	_flat.visible = not loose
	_open.visible = loose
	_marks.visible = _stage >= 1 or t != 0.0
	_setts.visible = _marks.visible and not blown
	_steam.visible = _marks.visible and not blown
	_steam.emitting = _steam.visible
	_small_fire.visible = loose and not blown
	_wreck.visible = blown
	TownKit.enable(_body_flat, not loose)
	TownKit.enable(_body_bulge, loose and not blown)
	TownKit.enable(_body_pit, blown)
	TownKit.enable(_body_solid, blown)
	for m in _flying:
		m.set_shader_parameter(&"clock", t)
	var still := t >= FALL
	_settled.visible = still
	var push := smoothstep(0.0, BLAST, t) * 0.42
	var shake := 0.012 * smoothstep(-3.0, 0.0, t) if t != 0.0 else 0.0
	for k in _plates.size():
		var p := _plates[k]
		(p[0] as Node3D).visible = not still
		var mid: Vector2 = p[1]
		var origin: Vector3 = p[2]
		var q := mid.length() / RADIUS
		var lift := (0.16 + push) * (1.0 - smoothstep(0.0, 1.05, q)) + 0.015
		lift += shake * sin(t * (31.0 + k * 1.7) + k * 2.1)
		# Lean with the dome, each plate a little off true.
		var side := (_at(mid.x * 1.1, mid.y * 1.1) - _at(mid.x, mid.y)).cross(Vector3.UP).normalized()
		var tilt := -(0.085 + push * 0.4) * clampf(q * 1.6, 0.0, 1.0)
		var odd := Basis.from_euler(Vector3(sin(k * 2.3), 0.0, cos(k * 3.7)) * 0.045)
		var from := Transform3D(Basis(side, tilt) * odd, origin + Vector3.UP * lift)
		var lie: Transform3D = p[3]
		var since := t - float(p[4])
		if since <= 0.0:
			(p[0] as Node3D).transform = from
			continue
		var seconds: float = p[5]
		var u := clampf(since / seconds, 0.0, 1.0)
		var turn := Basis(p[6], float(p[7]) * (1.0 - u))
		var b := Basis(from.basis.get_rotation_quaternion().slerp(lie.basis.get_rotation_quaternion(), u))
		if u >= 1.0:
			(p[0] as Node3D).transform = lie
		else:
			(p[0] as Node3D).transform = Transform3D(turn * b, TownKit.arc(from.origin, lie.origin, u, seconds, 22.0))
	_pose_lamp(t)


func _pose_lamp(t: float) -> void:
	var up := Transform3D(Basis.looking_at(-_line.right(LAMP_S)), _line.point(LAMP_S, LAMP_LAT))
	var u := clampf((t - BLAST - 0.05) / 1.15, 0.0, 1.0)
	_lamp.transform = up.interpolate_with(_lamp_down(), u * u) if u < 1.0 else _lamp_down()


func _show_cracks(stage: int) -> void:
	_stage = stage
	_pose(0.0)


func _hazards(t: float) -> Array[Hazard]:
	if t < BLAST or t > BLAST + 0.25:
		return []
	return [Hazard.new(Transform3D(Basis(), _at(0, 0, 1.4)), Vector3(3.1, 2.2, 3.1))]


func impacts() -> Array:
	return [[BLAST, _at(0, 0, 0.5), 1.0], [BLAST + 1.0, _at(1.0, 4.0, 0.3), 0.3]]


func _set_down(down: bool) -> void:
	if not down:
		_stage = 0


func _puff(at: Vector3, size: float, amount: int) -> void:
	Fx.dust(get_parent(), at, size, Color(0.42, 0.37, 0.31, 0.5), amount)


func _on_cracked(piece: int, stage: int) -> void:
	if piece == index:
		_puff(_at(0, 3.2 if stage == 1 else 0.6), 0.6 + stage * 0.25, 10)


func _on_falling(piece: int) -> void:
	if piece == index:
		_puff(_at(0, 0), 0.9, 12)


func _on_impact(piece: int, at: Vector3, strength: float) -> void:
	if piece != index:
		return
	if strength > 0.5:
		Fx.explosion(get_parent(), at, 1.7)
		for v: Vector2 in [Vector2(-3, 1), Vector2(3, 1), Vector2(0, 4)]:
			_puff(_at(v.x, v.y, 0.2), 1.3, 10)
	else:
		_puff(at, 0.8, 8)
