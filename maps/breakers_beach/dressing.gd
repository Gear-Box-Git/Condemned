class_name BeachDressing
extends Node3D
## Everything on Breaker's Beach that is not road, ship, piece or drop: light, sea, palms,
## tyre stacks, scrap, the breakers' yard and the other wrecks along the shore.

const SEA_LEVEL := -0.5
const TYRE_AT := 9.7
## Heaps of offcuts: they stop anyone cutting the wavy part of the lower road.
const HEAPS := [Vector2(20, 35.5), Vector2(8, 34.0), Vector2(31, 29.5), Vector2(-66, 27.5)]
## [model, place, turn]
const YARD := [
	["shed_a", Vector2(52, 60), 3.05],
	["shed_b", Vector2(66, 62), 3.25],
	["store_red", Vector2(38, 60.5), 0.2],
	["store_blue", Vector2(81, 58), -0.5],
	["store_blue", Vector2(-78, 65), 0.35],
	["shed_b", Vector2(-91, 63), 2.7],
	["store_red", Vector2(-84, 6), 1.3],
	["bottles", Vector2(-15, 4.5), 0.3],
	["bottles", Vector2(30, 14.5), 1.2],
	["bottles", Vector2(46, 56.5), 0.1]
]
const ANCHORS := [[Vector2(-58, 14), 0.6], [Vector2(-70, 12), 2.2], [Vector2(-48, 56), 1.4]]

var map: BreakersBeach
var line: TrackLine

var _rng := RandomNumberGenerator.new()
var _taken: Array = []
var _many := {}
var _ground: Dictionary = {}


func build(for_map: BreakersBeach) -> void:
	map = for_map
	line = map.routes.main
	_rng.seed = 17
	_read_ground()
	_light()
	_sea()
	_yard()
	_tyres()
	_palms()
	_plants()
	_scrap()
	_far()
	_flush()


## Heights of the modelled beach on its 2 m grid.
func _read_ground() -> void:
	var points: PackedVector3Array = BeachPiece.art("ground", "near").surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for p in points:
		_ground[Vector2i(roundi(p.x * 0.5), roundi(p.z * 0.5))] = p.y


func _on_ground(x: float, z: float) -> Vector3:
	var i := floori(x * 0.5)
	var j := floori(z * 0.5)
	var u := x * 0.5 - i
	var v := z * 0.5 - j
	var h := func(a: int, b: int) -> float: return _ground.get(Vector2i(a, b), 0.0)
	var y := lerpf(lerpf(h.call(i, j), h.call(i + 1, j), u), lerpf(h.call(i, j + 1), h.call(i + 1, j + 1), u), v)
	return Vector3(x, y, z)


func _light() -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	# Afternoon, in the west-south-west: it reaches along the hull and down through her beams.
	sun.look_at_from_position(Vector3.ZERO, Vector3(0.66, -0.66, -0.36))
	sun.light_color = Color(1.0, 0.89, 0.73)
	sun.light_energy = 2.5
	sun.light_angular_distance = 0.5
	sun.shadow_enabled = true
	sun.shadow_blur = 1.1
	sun.shadow_bias = 0.05
	sun.shadow_normal_bias = 1.4
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 200.0
	sun.directional_shadow_split_1 = 0.28
	sun.directional_shadow_fade_start = 0.85
	sun.directional_shadow_blend_splits = true
	add_child(sun)
	var env := Environment.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color(0.20, 0.42, 0.66)
	sky.sky_horizon_color = Color(0.80, 0.84, 0.82)
	sky.sky_curve = 0.12
	sky.ground_horizon_color = Color(0.60, 0.68, 0.66)
	sky.ground_bottom_color = Color(0.40, 0.34, 0.26)
	sky.sun_angle_max = 18.0
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.66, 0.72, 0.80)
	env.ambient_light_energy = 0.62
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.0
	env.ssao_enabled = true
	env.ssao_radius = 1.6
	env.ssao_intensity = 2.0
	env.ssao_power = 1.4
	env.ssao_light_affect = 0.1
	env.fog_enabled = true
	env.fog_light_color = Color(0.74, 0.74, 0.68)
	env.fog_light_energy = 0.75
	env.fog_density = 0.0011
	env.fog_sun_scatter = 0.15
	env.fog_sky_affect = 0.15
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.06
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)


func _sea() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(1400, 640)
	var m := TownKit.place(
		self, plane, Transform3D(Basis(), Vector3(0, SEA_LEVEL, -365)), MatLib.get_material(&"sea")
	)
	m.name = "Sea"
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _scatter(mesh: Mesh, at: Transform3D, shadows := true) -> void:
	var key := [mesh, int(floorf(at.origin.x / 60.0)), int(at.origin.z > 10.0), shadows]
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
		if not key[3]:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	_many.clear()


func _is_taken(at: Vector3, reach: float) -> bool:
	return _taken.any(func(t: Array) -> bool: return at.distance_to(t[0]) < float(t[1]) + reach)


## Metres from the road, and from the way out through the hull wall.
func _off_road(p: Vector3) -> float:
	var way := map.hull_wall.branch
	return minf(absf(line.project(p).y) - BreakersBeach.HALF_ROAD, absf(way.line.project(p).y) - way.half_width)


func _in_ship(p: Vector3, room := 1.0) -> bool:
	return absf(p.x - ShipHull.AT.x) < ShipHull.HALF + room and absf(p.z - ShipHull.AT.z) < 15.0 + room


## Whether something this tall would stand between the camera and the pack anywhere.
func _in_view(p: Vector3, room: float) -> bool:
	for i in range(0, int(line.length), 5):
		var way := line.smooth_tangent(i + 9.0, 15.0)
		var at := line.point(i)
		var back := (p - at).dot(-way)
		if back > -8.0 and back < 34.0 and absf((p - at).cross(way).y) < room:
			return true
	return false


func _yard() -> void:
	for y: Array in YARD:
		var id: String = y[0]
		var at := Transform3D(Basis(Vector3.UP, y[2]), _on_ground(y[1].x, y[1].y))
		var m := TownKit.place(self, BeachPiece.art("yard", id), at)
		var body := TownKit.body(self, Car.LAYER_SCENERY)
		body.set_meta(&"fade", m)
		var size: Vector3 = {
			"shed": Vector3(9.4, 7, 6.4), "store": Vector3(6.1, 5, 2.5), "bottles": Vector3(1.6, 3, 1.0)
		}[id.get_slice("_", 0)]
		TownKit.add_shape(body, TownKit.box(size), at)
		_taken.append([at.origin, size.x * 0.6])
	for a: Array in ANCHORS:
		var at := _on_ground(a[0].x, a[0].y)
		TownKit.place(self, BeachPiece.art("scrap", "anchor"), Transform3D(Basis(Vector3.UP, a[1]), at))
		_taken.append([at, 2.5])
	for i in HEAPS.size():
		var at := _on_ground(HEAPS[i].x, HEAPS[i].y)
		_scatter(BeachPiece.art("scrap", "heap"), Transform3D(Basis(Vector3.UP, i * 1.7), at))
		var body := TownKit.body(self, Car.LAYER_SCENERY)
		var shape := CylinderShape3D.new()
		shape.radius = 3.0
		shape.height = 5.0
		TownKit.add_shape(body, shape, Transform3D(Basis(), at))
		_taken.append([at, 3.4])
	# The drums that can be dropped wait on pallets with others of their kind.
	for spot: Vector2 in [Vector2(296.5, -10.9), Vector2(410.5, -10.9), Vector2(210.5, -10.9)]:
		var at := line.point(spot.x, spot.y)
		at.y = 0.0
		var turn := Basis(line.tangent(spot.x), Vector3.UP, line.right(spot.x))
		for h in 3:
			_scatter(TownKit.mesh("street", "pallet"), Transform3D(turn, at + Vector3.UP * h * 0.15))
		for q: float in [-1.5, 1.4]:
			_scatter(
				TownKit.mesh(BeachPiece.BEACH % "drops", "drum"),
				Transform3D(Basis(), at + turn.x * q + Vector3.UP * 0.4)
			)
		_taken.append([at, 2.2])


## Stacks of tyres mark the outside of the lap, closer together on the bends.
func _tyres() -> void:
	var tyre := TownKit.mesh("street", "tyre")
	var body := TownKit.body(self, Car.LAYER_SCENERY)
	var s := 2.0
	while s < line.length - 2.0:
		var bend := absf(line.curvature(s, 14.0))
		_stack(tyre, body, line.point(s, -TYRE_AT + _rng.randf_range(-0.3, 0.3)))
		s += lerpf(7.5, 2.4, clampf(bend / 0.035, 0.0, 1.0))
	# A row that leads into the mouth of the ship on both sides.
	for side: float in [-1.0, 1.0]:
		for i in 8:
			_stack(tyre, body, Vector3(-59.0 - i * 2.0, 0, ShipHull.AT.z + side * (10.6 + i * 0.75)))
	# Inside of the two tight bends.
	for run: Vector2 in [Vector2(196, 214), Vector2(446, 486)]:
		var at := run.x
		while at < run.y:
			_stack(tyre, body, line.point(at, 9.4))
			at += 2.9


func _stack(tyre: Mesh, body: StaticBody3D, p: Vector3) -> void:
	if _is_taken(p, -0.6) or _off_road(p) < 2.6 or (_in_ship(p, 0.0) and p.x > -55.0):
		return
	for d in map.small_drops:
		if d is ShopSign and d.at.distance_to(p) < 5.0 and p.distance_to(line.point(line.project(p).x, -10.4)) < 0.0:
			return
	p = _on_ground(p.x, p.z)
	var high := _rng.randi_range(3, 5)
	for h in high:
		var slip := Vector3(_rng.randfn(0.0, 0.035), 0.205 * h, _rng.randfn(0.0, 0.035))
		var turn := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(1.18, 1.0, 1.18))
		_scatter(tyre, Transform3D(turn, p + slip))
	var post := CylinderShape3D.new()
	post.radius = 0.42
	post.height = 2.4
	TownKit.add_shape(body, post, Transform3D(Basis(), p + Vector3.UP * 0.9))


func _palms() -> void:
	var trunks := TownKit.body(self, Car.LAYER_SCENERY)
	var placed := 0
	for i in 420:
		if placed >= 46:
			break
		var x := _rng.randf_range(-132, 132)
		var z := _rng.randf_range(44, 84) if i % 4 else _rng.randf_range(-30, 50)
		var p := _on_ground(x, z)
		var off := absf(line.project(p).y)
		# Outside the lap only, and never where the camera flies.
		if line.project(p).y > 0.0 or off < 13.5 or _is_taken(p, 3.4) or _in_ship(p, 9.0) or _in_view(p, 8.5):
			continue
		if z < -24.0 or absf(x - DockCrane.X) < 14.0 and z < 0.0:
			continue
		var size := _rng.randf_range(0.85, 1.12)
		var turn := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * size)
		_scatter(BeachPiece.art("palms", ["palm_a", "palm_b", "palm_c"][placed % 3]), Transform3D(turn, p))
		_taken.append([p, 1.4])
		if off < 24.0:
			var post := CylinderShape3D.new()
			post.radius = 0.4
			post.height = 6.0
			TownKit.add_shape(trunks, post, Transform3D(Basis(), p + Vector3.UP * 2.8))
		placed += 1


func _plants() -> void:
	for i in 5200:
		var s := _rng.randf() * line.length
		var out := _rng.randf()
		var p := line.point(s, -(8.8 + out * out * 52.0))
		if i % 12 == 0:
			p = line.point(s, _rng.randf_range(9.0, 24.0))
		if p.z < -28.0 or absf(p.x) > 134.0 or p.z > 84.0 or _in_ship(p) or _is_taken(p, 0.0) or _off_road(p) < 2.6:
			continue
		var clump := 0.5 + 0.25 * (sin(p.x * 0.23 + p.z * 0.17) + sin(p.z * 0.31 - p.x * 0.11 + 1.7))
		if clump < 0.52 and _rng.randf() < 0.93:
			continue
		p = _on_ground(p.x, p.z)
		var turn := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.8, 1.9))
		_scatter(TownKit.mesh("plants", "grass_a" if _rng.randf() < 0.6 else "grass_b"), Transform3D(turn, p), false)


func _scrap() -> void:
	var kinds := ["plate_a", "plate_b", "plate_c", "plate_d", "plate_d", "chip", "chip"]
	for i in 330:
		var p: Vector3
		if i % 5 == 0:  # inside the hull, against her sides
			var side := 1.0 if _rng.randf() < 0.5 else -1.0
			p = ShipHull.AT + Vector3(_rng.randf_range(-50, 50), 0, side * _rng.randf_range(8.0, 12.5))
			if side > 0.0 and p.x > ShipHull.GAP.x - 12.0 and p.x < ShipHull.GAP.y + 7.0:
				continue
		elif i % 2 == 0:
			p = Vector3(_rng.randf_range(-95, 95), 0, _rng.randf_range(0, 32))
		else:
			p = line.point(_rng.randf() * line.length, -_rng.randf_range(10.5, 34.0))
		if absf(p.x) > 132.0 or p.z > 84.0 or p.z < -46.0 or _off_road(p) < 1.6 or _is_taken(p, 1.0):
			continue
		if i % 5 and _in_ship(p, 0.5):
			continue
		p = _on_ground(p.x, p.z) + Vector3.UP * 0.03
		var lean := Basis.from_euler(Vector3(_rng.randfn(0, 0.07), _rng.randf() * TAU, _rng.randfn(0, 0.07)))
		_scatter(BeachPiece.art("scrap", kinds[i % kinds.size()]), Transform3D(lean, p))
	for at: Array in [["wreck_a", Vector2(24, 63), 0.7], ["wreck_b", Vector2(-64, 60), 2.1]]:
		var list := TownKit.parts("wrecks").keys()
		var id: String = at[0] if list.has(at[0]) else list[0 if at[0] == "wreck_a" else 1]
		TownKit.place(
			self, TownKit.mesh("wrecks", id), Transform3D(Basis(Vector3.UP, at[2]), _on_ground(at[1].x, at[1].y))
		)


## Other ships waiting their turn along the shore, and hills behind the dunes.
func _far() -> void:
	var hull := BeachPiece.art("ship", "far")
	for f: Array in [
		[Vector3(-250, -0.5, -62), 0.25, 1.1],
		[Vector3(265, -0.8, -70), -0.3, 1.25],
		[Vector3(410, -1, -125), 0.12, 1.3],
		[Vector3(-430, -1, -120), -0.15, 1.2],
		[Vector3(90, -5.0, -330), 0.5, 1.4]
	]:
		var turn := Basis(Vector3.UP, f[1]) * Basis(Vector3.RIGHT, 0.05 * signf(f[1]))
		TownKit.place(self, hull, Transform3D(turn.scaled(Vector3.ONE * float(f[2])), f[0])).cast_shadow = (
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		)
	var green := StandardMaterial3D.new()
	green.albedo_color = Color(0.30, 0.33, 0.24)
	green.roughness = 1.0
	for h: Array in [
		[Vector3(-190, -4, 330), Vector3(190, 34, 70)],
		[Vector3(60, -4, 370), Vector3(230, 46, 80)],
		[Vector3(300, -4, 260), Vector3(150, 30, 90)],
		[Vector3(-390, -4, 160), Vector3(100, 32, 130)],
		[Vector3(420, -4, 90), Vector3(90, 26, 120)]
	]:
		var m := TownKit.place(self, FairPiece.mound(h[1], int(h[0].x) + 400), Transform3D(Basis(), h[0]), green)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
