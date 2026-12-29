class_name FairDressing
extends Node3D
## Everything on Last Ride that is not road, piece or drop: tents, stalls, crowd barriers,
## strings of bulbs, trees, lamps' glow, the last of the sun.

const MODELS := "res://maps/last_ride/models/%s.glb"
## Round the outside: model, place, extra turn away from facing the road.
const GROUNDS := [
	["tent_blue", Vector2(-78, 43), 0.0],
	["stall_red", Vector2(-61, 43.5), 0.0],
	["tent_amber", Vector2(-44, 47), 0.0],
	["stall_blue", Vector2(-27, 41.5), 0.0],
	["striker", Vector2(-18.5, 36), 0.0],
	["tent_red", Vector2(-6, 42), 0.0],
	["stall_amber", Vector2(9, 34), 0.0],
	["stall_red", Vector2(19, 39.5), 0.1],
	["tent_blue", Vector2(34, 49), 0.0],
	["stall_blue", Vector2(49, 47), 0.0],
	["tent_red", Vector2(65, 48.5), 0.0],
	["stall_amber", Vector2(80, 40), 0.0],
	["tent_amber", Vector2(95, 31), 0.0],
	["stall_red", Vector2(97, 15), 0.0],
	["striker", Vector2(96, 6), 0.0],
	["tent_blue", Vector2(103, -6), 0.0],
	["stall_blue", Vector2(97, -20), 0.0],
	["stall_red", Vector2(-1, -30), 0.0],
	["stall_amber", Vector2(-9, -31.5), 0.05],
	["striker", Vector2(6.5, -28), 0.0],
	["tent_amber", Vector2(-99, 28), 0.0],
	["stall_blue", Vector2(-101, 13), 0.0],
	["tent_red", Vector2(-106, -4), 0.0],
	["stall_amber", Vector2(-100, -18), 0.0],
	["striker", Vector2(-94, 19), 0.0]
]
## A second row, seen only over the first.
const BEHIND := [
	["tent_red", Vector2(-92, 62)],
	["tent_blue", Vector2(-22, 62)],
	["tent_amber", Vector2(16, 62)],
	["tent_red", Vector2(112, 52)],
	["tent_blue", Vector2(-126, 42)],
	["tent_amber", Vector2(124, 14)],
	["tent_red", Vector2(50, 70)],
	["tent_blue", Vector2(-62, 66)],
	["tent_amber", Vector2(-128, 6)],
	["tent_red", Vector2(126, -14)]
]
const FILE_OF := {"tent": "tents", "stall": "stalls", "striker": "stalls"}
const POLE_SPACING := 15.0
const POLE_AT := 9.3

var map: LastRide
var line: TrackLine

var _rng := RandomNumberGenerator.new()
var _taken: Array = []
var _many := {}


func build(for_map: LastRide) -> void:
	map = for_map
	line = map.routes.main
	_rng.seed = 11
	_light()
	_attractions()
	_barriers()
	_strings()
	_plants()
	_litter()
	_far()
	_flush()


func _light() -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	# Almost down, in the south-west: long shadows reach across both loops.
	sun.look_at_from_position(Vector3.ZERO, Vector3(0.80, -0.36, -0.52))
	sun.light_color = Color(1.0, 0.66, 0.43)
	sun.light_energy = 1.9
	sun.light_angular_distance = 0.8
	sun.shadow_enabled = true
	sun.shadow_blur = 1.4
	sun.shadow_bias = 0.05
	sun.shadow_normal_bias = 1.4
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 210.0
	sun.directional_shadow_split_1 = 0.28
	sun.directional_shadow_fade_start = 0.85
	sun.directional_shadow_blend_splits = true
	add_child(sun)
	var env := Environment.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color(0.26, 0.25, 0.42)
	sky.sky_horizon_color = Color(0.95, 0.66, 0.50)
	sky.sky_curve = 0.13
	sky.ground_horizon_color = Color(0.60, 0.40, 0.36)
	sky.ground_bottom_color = Color(0.20, 0.15, 0.16)
	sky.sun_angle_max = 26.0
	sky.sun_curve = 0.1
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.50, 0.50, 0.68)
	env.ambient_light_energy = 0.6
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.12
	env.ssao_enabled = true
	env.ssao_radius = 1.6
	env.ssao_intensity = 2.2
	env.ssao_power = 1.4
	env.ssao_light_affect = 0.1
	env.glow_enabled = true
	env.glow_intensity = 1.6
	env.glow_bloom = 0.0
	env.glow_strength = 1.15
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	for level: Array in [[0, 0.6], [1, 1.0], [2, 1.0], [3, 0.7], [4, 0.3]]:
		env.set_glow_level(level[0], level[1])
	env.glow_hdr_threshold = 0.85
	env.fog_enabled = true
	env.fog_light_color = Color(0.60, 0.44, 0.46)
	env.fog_light_energy = 0.5
	env.fog_density = 0.0013
	env.fog_sun_scatter = 0.2
	env.fog_sky_affect = 0.2
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.0
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)


func _glow(at: Vector3, reach: float, energy: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.66, 0.32)
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.omni_attenuation = 1.3
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 75.0
	lamp.distance_fade_length = 20.0
	add_child(lamp)
	lamp.position = at


func _mesh(id: String) -> Mesh:
	return FairPiece.part(FILE_OF[id.get_slice("_", 0)], id)


func _scatter(mesh: Mesh, at: Transform3D, shadows := true) -> void:
	var quarter := int(at.origin.x > 0.0) * 2 + int(at.origin.z > 4.0)
	var key := [mesh, quarter, shadows]
	if not _many.has(key):
		_many[key] = []
	_many[key].append(at)


func _flush() -> void:
	for key: Array in _many:
		var list: Array = _many[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = key[0]
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		if not key[2]:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	_many.clear()


## On the ground, front turned to the nearest road.
func _facing(p: Vector2, extra := 0.0) -> Transform3D:
	var at := Vector3(p.x, 0, p.y)
	var to := line.point(line.project(at).x) - at
	to.y = 0.0
	return Transform3D(Basis.looking_at(-to.normalized()) * Basis(Vector3.UP, extra), at)


func _is_taken(at: Vector3, reach: float) -> bool:
	return _taken.any(func(t: Array) -> bool: return at.distance_to(t[0]) < float(t[1]) + reach)


func _attractions() -> void:
	for g: Array in GROUNDS:
		var id: String = g[0]
		var at := _facing(g[1], g[2])
		var m := TownKit.place(self, _mesh(id), at)
		var tent := id.begins_with("tent")
		var body := TownKit.body(self, Car.LAYER_SCENERY)
		body.set_meta(&"fade", m)
		if tent:
			var wall := CylinderShape3D.new()
			wall.radius = 5.6
			wall.height = 5.0
			TownKit.add_shape(body, wall, at.translated(Vector3.UP * 2.5))
		else:
			TownKit.add_shape(body, TownKit.box(Vector3(3.9, 3.4, 3.0)), at.translated(Vector3.UP * 1.7))
		_taken.append([at.origin, 6.4 if tent else 3.0])
		_glow(at * Vector3(0, 2.6, 7.2 if tent else 3.4), 15.0 if tent else 12.0, 4.6 if tent else 4.6)
	for g: Array in BEHIND:
		var at := _facing(g[1])
		_scatter(_mesh(g[0]), at)
		_taken.append([at.origin, 6.4])


## The first piece to reach a spot, and when: [piece, seconds], or empty.
func _victim(p: Vector3) -> Array:
	for piece: FairPiece in map.pieces:
		var when := piece.reaches(p)
		if when < INF:
			return [piece, when]
	return []


## Only what the wreckage itself would crush: barriers are too low for the lying wheel.
func _crushed(p: Vector3) -> Array:
	for spot: Vector3 in map.wheel.resting():
		if Vector2(p.x - spot.x, p.z - spot.z).length() < 3.0:
			return [map.wheel, BigWheel.LANDS]
	for piece: FairPiece in [map.coaster, map.carousel]:
		var when := piece.reaches(p)
		if when < INF:
			return [piece, when]
	return []


func _barriers() -> void:
	var steel := FairPiece.part("yard", "barrier")
	var boards := FairPiece.part("yard", "boarded")
	for side: float in [-1.0, 1.0]:
		for run in map.open_runs(LastRide.EDGE * side, LastRide.EDGE - 0.05):
			_fence(run, side, steel, boards)


func _fence(run: Vector2, side: float, steel: Mesh, boards: Mesh) -> void:
	var s := run.x
	while s < run.y - 0.5:
		var inner := map.infield(s + 1.0) == side
		var from := line.point(s, LastRide.EDGE * side)
		var next := s + 0.4
		while next < run.y and line.point(next, LastRide.EDGE * side).distance_to(from) < 2.95:
			next += 0.05
		var to := line.point(next, LastRide.EDGE * side)
		var mid := (from + to) * 0.5
		mid.y = 0.0
		var near_crossing := map.off_other_road(mid, s) < 30.0 and Vector2(mid.x, mid.z).length() < 40.0
		var open := inner and near_crossing
		# The points of both loops stay open: the wheel and the carousel come through.
		if not open:
			var out := (to - from).cross(Vector3.UP).normalized() * side
			var at := Transform3D(Basis.looking_at(out), mid)
			var body := TownKit.body(self, Car.LAYER_SCENERY)
			var size := Vector3(from.distance_to(to) + 0.4, 3.2, 0.4)
			TownKit.add_shape(body, TownKit.box(size), at.translated(Vector3.UP * 1.6))
			var mesh := boards if absf(line.curvature(s, 12.0)) > 0.026 and not inner else steel
			var victim := _crushed(mid)
			if victim.is_empty():
				_scatter(mesh, at)
			else:
				(victim[0] as FairPiece).knock_down(TownKit.place(self, mesh, at), victim[1])
		s = next


## Masts along both verges, joined by wires hung with bulbs.
func _strings() -> void:
	var pole := FairPiece.part("yard", "pole")
	for side: float in [-1.0, 1.0]:
		for run in map.open_runs(POLE_AT * side, POLE_AT + 0.5):
			var n := maxi(int((run.y - run.x) / POLE_SPACING), 1)
			var last := Vector3.INF
			var last_victim := []
			for i in n + 1:
				var s := lerpf(run.x + 0.5, run.y - 0.5, i / float(n))
				var p := line.point(s, POLE_AT * side)
				p.y = 0.0
				var victim := _victim(p)
				var lean := Basis.from_euler(Vector3(_rng.randfn(0, 0.03), _rng.randf() * TAU, _rng.randfn(0, 0.03)))
				if victim.is_empty():
					_scatter(pole, Transform3D(lean, p))
				else:
					(victim[0] as FairPiece).knock_down(TownKit.place(self, pole, Transform3D(lean, p)), victim[1])
				if last != Vector3.INF:
					_string(last, p, last_victim if victim.is_empty() else victim)
				last = p
				last_victim = victim


func _string(a: Vector3, b: Vector3, victim: Array) -> void:
	var mesh := _bulb_string(a.distance_to(b))
	var way := b - a
	var at := Transform3D(Basis(way.normalized(), Vector3.UP, way.normalized().cross(Vector3.UP)), a)
	var node := TownKit.place(self, mesh, at)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not victim.is_empty():
		(victim[0] as FairPiece).knock_down(node, victim[1])


## A sagging wire along +X from the top of one mast to the next, bulbs below it.
func _bulb_string(length: float) -> ArrayMesh:
	var wire := SurfaceTool.new()
	wire.begin(Mesh.PRIMITIVE_TRIANGLES)
	var glass := SurfaceTool.new()
	glass.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := maxi(int(length / 0.85), 4)
	var points := PackedVector3Array()
	for i in n + 1:
		var k := i / float(n)
		points.append(Vector3(length * k, 4.9 - 4.0 * 1.15 * k * (1.0 - k), 0))
	for i in n:
		var a := points[i]
		var b := points[i + 1]
		for flat: Vector3 in [Vector3.UP * 0.018, Vector3.BACK * 0.018]:
			for v: Vector3 in [a - flat, b - flat, b + flat, a - flat, b + flat, a + flat]:
				wire.set_normal(Vector3.UP)
				wire.add_vertex(v)
		if i == 0:
			continue
		glass.set_color(Color(1.0, 0.50, 0.14, fposmod(i / 7.0, 1.0)))
		var c := a + Vector3.DOWN * 0.13
		var r := 0.095
		var ring: Array[Vector3] = [Vector3(r, 0, 0), Vector3(0, 0, r), Vector3(-r, 0, 0), Vector3(0, 0, -r)]
		for k in 4:
			var p := c + ring[k]
			var q := c + ring[(k + 1) % 4]
			for v: Vector3 in [p, q, c + Vector3.DOWN * r * 1.2, q, p, c + Vector3.UP * r]:
				glass.add_vertex(v)
	var out := wire.commit()
	out = glass.commit(out)
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.05, 0.045, 0.04)
	black.cull_mode = BaseMaterial3D.CULL_DISABLED
	out.surface_set_material(0, black)
	out.surface_set_material(1, MatLib.get_material(&"bulb"))
	return out


func _plants() -> void:
	var plants := "plants"
	for spot: Vector2 in [
		Vector2(-70, -60),
		Vector2(-40, -63),
		Vector2(-8, -60),
		Vector2(18, -64),
		Vector2(52, -60),
		Vector2(78, -63),
		Vector2(102, -58),
		Vector2(118, -34),
		Vector2(120, 30),
		Vector2(100, 46),
		Vector2(82, 60),
		Vector2(20, 52),
		Vector2(2, 56),
		Vector2(-34, 60),
		Vector2(-74, 58),
		Vector2(-104, 48),
		Vector2(-120, 20),
		Vector2(-118, -22),
		Vector2(-104, -38),
		Vector2(-112, -58),
		Vector2(36, 66),
		Vector2(-52, 60),
		Vector2(130, -2),
		Vector2(66, 64)
	]:
		var p := Vector3(spot.x + _rng.randf_range(-3, 3), 0, spot.y + _rng.randf_range(-3, 3))
		if _is_taken(p, 3.5):
			continue
		var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.95, 1.4))
		_scatter(TownKit.mesh(plants, "tree_a" if _rng.randf() < 0.6 else "tree_b"), Transform3D(b, p))
	for i in 3600:
		var s := _rng.randf() * line.length
		var side := -1.0 if _rng.randf() < 0.5 else 1.0
		var out := _rng.randf()
		var p := line.point(s, (6.5 + out * out * 36.0) * side)
		p.y = -0.03
		if absf(line.project(p).y) < 6.4 or _is_taken(p, -1.0) or _on_floor(p):
			continue
		if _clump(p) < 0.55 and _rng.randf() < 0.86:
			continue
		var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.7, 1.5))
		_scatter(TownKit.mesh(plants, "grass_a" if _rng.randf() < 0.7 else "grass_b"), Transform3D(b, p), false)
	for i in 90:
		var a := _rng.randf() * TAU
		var p := Vector3(cos(a) * _rng.randf_range(90, 130), 0, sin(a) * _rng.randf_range(48, 76))
		if absf(line.project(p).y) > 16.0 and not _is_taken(p, 1.0) and absf(p.z - Coaster.Z) > 6.0:
			var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.7, 1.4))
			_scatter(TownKit.mesh(plants, "shrub"), Transform3D(b, p))


## On a concrete base, where nothing grows.
func _on_floor(p: Vector3) -> bool:
	return p.distance_to(Carousel.HOME) < 7.2 or (absf(p.x - BigWheel.STAND.x) < 9.2 and absf(p.z) < 7.8)


func _clump(p: Vector3) -> float:
	return 0.5 + 0.25 * (sin(p.x * 0.31 + p.z * 0.17) + sin(p.z * 0.37 - p.x * 0.11 + 1.7))


func _litter() -> void:
	# Behind and beside the stalls: crates, pallets, drums.
	for g: Array in GROUNDS:
		if not String(g[0]).begins_with("stall"):
			continue
		var at := _facing(g[1], g[2])
		for i in _rng.randi_range(2, 5):
			var p := (
				at
				* Vector3(
					_rng.randf_range(2.4, 3.6) * (1.0 if _rng.randf() < 0.5 else -1.0), 0, _rng.randf_range(-2.4, 0.8)
				)
			)
			var turn := Basis(Vector3.UP, _rng.randf() * TAU)
			var what: String = ["crate", "barrel", "pallet", "crate"][_rng.randi_range(0, 3)]
			_scatter(
				TownKit.mesh("street", what), Transform3D(turn, p + Vector3.UP * (0.44 if what == "barrel" else 0.0))
			)
	# The barrels that can be dropped wait with others of their kind.
	for spot: Vector2 in [Vector2(102.5, 10.9), Vector2(146.5, -10.9), Vector2(310.5, -10.9)]:
		var at := line.point(spot.x, spot.y)
		at.y = 0.0
		for h in 3:
			_scatter(
				TownKit.mesh("street", "pallet"),
				Transform3D(Basis(line.tangent(spot.x), Vector3.UP, line.right(spot.x)), at + Vector3.UP * h * 0.15)
			)
		for q: float in [-1.5, 1.4]:
			_scatter(
				FairPiece.part("drops", "drum"),
				Transform3D(Basis(), at + line.tangent(spot.x) * q + Vector3.UP * 0.44)
			)
	# Tyres mark the open points of the loops, clear of both ways through.
	for i in 5:
		for h in 2 + i % 2:
			var p := Vector3(-22.5 - i * 0.75, h * 0.2 - 0.02, -8.6 - i * 0.35)
			_scatter(TownKit.mesh("street", "tyre"), Transform3D(Basis(Vector3.UP, i + h), p))
	# Trodden paper, bright enough to read as litter and nothing more.
	var paper := QuadMesh.new()
	paper.size = Vector2(0.22, 0.16)
	paper.orientation = PlaneMesh.FACE_Y
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.62, 0.57, 0.5)
	white.roughness = 0.95
	paper.material = white
	for i in 700:
		var p := line.point(
			_rng.randf() * line.length, _rng.randf_range(5.8, 24.0) * (1.0 if _rng.randf() < 0.6 else -1.0)
		)
		p.y = 0.02
		if absf(line.project(p).y) < 5.8 or _is_taken(p, -1.0) or _on_floor(p):
			continue
		_scatter(
			paper,
			Transform3D(Basis.from_euler(Vector3(_rng.randf_range(-0.15, 0.15), _rng.randf() * TAU, 0.0)), p),
			false
		)


## The town the fair is leaving: a few brick rows beyond the trees.
func _far() -> void:
	var list := []
	var k := 0
	for row: Array in [[-104.0, -150.0, 150.0], [-128.0, -150.0, 150.0], [112.0, -150.0, 150.0]]:
		var x: float = row[1]
		while x < row[2]:
			var id: String = ["house_d_far", "house_e_far", "house_a_far", "house_h_far", "house_i_far"][k % 5]
			var at := Vector3(x, 0, row[0] + _rng.randf_range(-3, 3))
			var turn := Basis(Vector3.UP, 0.0 if row[0] < 0.0 else PI)
			if _rng.randf() < 0.82:
				list.append([TownKit.mesh(id, id), Transform3D(turn, at)])
			x += 19.0
			k += 1
	var far := TownKit.place(self, TownKit.merge(list), Transform3D.IDENTITY)
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
