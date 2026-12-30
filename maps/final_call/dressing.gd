class_name AirportDressing
extends Node3D
## Everything at the airport that is not road, piece or drop: buildings, markings, lamps,
## parked wrecks, barriers on the bends, grass, the low sun.

const OLD := "res://maps/old_town/models/%s.glb"
## model file, part, place, heading (degrees, 0 faces south), half size for collision
const BUILDINGS := [
	["terminal", "terminal", Vector2(14, -78), 0.0, Vector3(26, 5, 7)],
	["terminal", "pier", Vector2(26, -64.5), 0.0, Vector3(1.6, 3.2, 6.6)],
	["hangars", "hangar_a", Vector2(62, -60), -14.0, Vector3(11, 5, 12)],
	["hangars", "hangar_b", Vector2(95, -48), -30.0, Vector3(11, 5, 12)],
	["hangars", "hangar_b", Vector2(-111, -52), 38.0, Vector3(11, 5, 12)]
]
const VEHICLES := [
	["yard", "stairs", Vector2(14, -8), 70.0, Vector3(1.0, 1.6, 3.2)],
	["yard", "bowser", Vector2(-66, 24), 104.0, Vector3(1.1, 1.5, 3.8)],
	["yard", "hulk", Vector2(-55, -70), 215.0, Vector3(3.0, 1.2, 3.0)],
	["yard", "bowser", Vector2(41, -56), 30.0, Vector3(1.1, 1.5, 3.8)],
	["yard", "windsock", Vector2(-128, -12), 0.0, Vector3(0.3, 2, 0.3)]
]
const WRECKS := [
	["pickup", Vector2(49, -43), 70.0],
	["saloon", Vector2(54, -40.5), 95.0],
	["saloon_b", Vector2(82, -34), 40.0],
	["pickup", Vector2(-3, -65), 85.0],
	["saloon", Vector2(3, -66), 100.0],
	["saloon_b", Vector2(-93, -44), 20.0],
	["saloon", Vector2(-100, -36), 130.0],
	["saloon_b", Vector2(-9, 2), 35.0]
]
## Concrete barriers: from, to along the lap, metres across it.
const BARRIERS := [[196.0, 252.0, 11.0], [206.0, 238.0, -10.6], [494.0, 532.0, 11.0], [378.0, 434.0, 12.0]]

var map: FinalCall
var line: TrackLine

var _rng := RandomNumberGenerator.new()
var _taken: Array = []
var _many := {}


func build(for_map: FinalCall) -> void:
	map = for_map
	line = map.routes.main
	_rng.seed = 8
	_light()
	_buildings()
	_markings()
	_lamps()
	_barriers()
	_plants()
	_litter()
	_far()
	_flush()


func _light() -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	# Going down in the south-east: shadows run up the picture, as in the plan.
	sun.look_at_from_position(Vector3.ZERO, Vector3(-0.74, -0.42, -0.52))
	sun.light_color = Color(1.0, 0.76, 0.54)
	sun.light_energy = 2.5
	sun.light_angular_distance = 0.7
	sun.shadow_enabled = true
	sun.shadow_blur = 1.3
	sun.shadow_bias = 0.05
	sun.shadow_normal_bias = 1.4
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 220.0
	sun.directional_shadow_split_1 = 0.28
	sun.directional_shadow_fade_start = 0.85
	sun.directional_shadow_blend_splits = true
	add_child(sun)
	var env := Environment.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color(0.30, 0.30, 0.46)
	sky.sky_horizon_color = Color(1.0, 0.64, 0.42)
	sky.sky_curve = 0.14
	sky.ground_horizon_color = Color(0.62, 0.42, 0.32)
	sky.ground_bottom_color = Color(0.20, 0.15, 0.12)
	sky.sun_angle_max = 28.0
	sky.sun_curve = 0.1
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.60, 0.60, 0.70)
	env.ambient_light_energy = 0.62
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.08
	env.ssao_enabled = true
	env.ssao_radius = 1.6
	env.ssao_intensity = 2.0
	env.ssao_power = 1.4
	env.ssao_light_affect = 0.1
	env.glow_enabled = true
	env.glow_intensity = 1.0
	env.glow_bloom = 0.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_hdr_threshold = 1.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.78, 0.52, 0.38)
	env.fog_light_energy = 0.55
	env.fog_density = 0.0011
	env.fog_sun_scatter = 0.25
	env.fog_sky_affect = 0.15
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)


func _scatter(mesh: Mesh, at: Transform3D, shadows := true) -> void:
	# In blocks about eighty metres across, so most of the field can be left out of view.
	var key := [mesh, int(floor(at.origin.x / 80.0)), int(floor(at.origin.z / 80.0)), shadows]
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


static func _stand(p: Vector2, degrees: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(degrees)), Vector3(p.x, 0, p.y))


func _is_taken(at: Vector3, reach: float) -> bool:
	return _taken.any(func(t: Array) -> bool: return at.distance_to(t[0]) < float(t[1]) + reach)


func _solid(mesh: MeshInstance3D, at: Transform3D, half: Vector3) -> void:
	var body := TownKit.body(self, Car.LAYER_SCENERY)
	body.set_meta(&"fade", mesh)
	TownKit.add_shape(body, TownKit.box(half * 2.0), at.translated(Vector3.UP * half.y))


func _buildings() -> void:
	for list: Array in [BUILDINGS, VEHICLES]:
		for b: Array in list:
			var at := _stand(b[2], b[3])
			_solid(TownKit.place(self, AirPiece.part(b[0], b[1]), at), at, b[4])
			_taken.append([at.origin, maxf(b[4].x, b[4].z) * 0.9])
	for w: Array in WRECKS:
		var at := _stand(w[1], w[2])
		_solid(TownKit.place(self, TownKit.mesh(OLD % "wrecks", w[0]), at), at, Vector3(0.95, 0.75, 2.2))
		_taken.append([at.origin, 2.4])
	for p: Vector3 in FuelTanks.TANKS:
		_taken.append([p, 5.4])
	_taken.append([map.tower.frame.origin, 5.0])


## Lay a flat painted quad from `a` to `b`, `wide` across.
static func _stripe(st: SurfaceTool, a: Vector2, b: Vector2, wide: float, colour: Color, y := 0.0) -> void:
	var side := (b - a).normalized().orthogonal() * wide * 0.5
	var n := maxi(int(a.distance_to(b) / 12.0), 1)
	for i in n:
		var p := a.lerp(b, i / float(n))
		var q := a.lerp(b, (i + 1.0) / n)
		for v: Vector2 in [p - side, q - side, q + side, p - side, q + side, p + side]:
			st.set_normal(Vector3.UP)
			st.set_color(colour)
			st.add_vertex(Vector3(v.x, y, v.y))


func _markings() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var white := Color(0.80, 0.76, 0.68)
	var amber := Color(0.74, 0.50, 0.14)
	var z := FinalCall.RUNWAY_Z
	var long := FinalCall.RUNWAY_LONG
	for side: float in [-1.0, 1.0]:
		var e := z + side * (FinalCall.RUNWAY_HALF - 0.9)
		_stripe(st, Vector2(-long, e), Vector2(long, e), 0.5, white, -0.008)
		# Threshold bars, and touchdown blocks further in, on the verges the road leaves.
		for k in 4:
			for x: float in [-136.0, 128.0]:
				var w := z + side * (1.8 + k * 3.4)
				_stripe(st, Vector2(x - 7, w), Vector2(x + 7, w), 1.7, white, -0.008)
		for x: float in [-30.0, 4.0]:
			var w := z + side * 10.6
			_stripe(st, Vector2(x, w), Vector2(x + 13, w), 1.5, white, -0.008)
	# Taxi lines curving nowhere over the apron, and stands for aircraft that never came back.
	for run: Array in [
		[Vector2(-58, 17), Vector2(96, 17)],
		[Vector2(35, 17), Vector2(35, -20)],
		[Vector2(-28, 17), Vector2(-28, -24)],
		[Vector2(70, 17), Vector2(70, -4)]
	]:
		_stripe(st, run[0], run[1], 0.22, amber, -0.02)
	for x: float in [-28.0, 35.0, 70.0]:
		_stripe(st, Vector2(x - 4, -6), Vector2(x + 4, -6), 0.3, amber, -0.02)
	TownKit.place(self, st.commit(), Transform3D.IDENTITY, FinalCall.shaded("paint", ""))


func _lamps() -> void:
	var lamp := AirPiece.part("yard", "lamp")
	var x := -210.0
	while x <= 210.0:
		for side: float in [-1.0, 1.0]:
			var p := Vector3(x, 0, FinalCall.RUNWAY_Z + side * (FinalCall.RUNWAY_HALF + 0.8))
			if absf(line.project(p).y) > 9.5 and not _is_taken(p, 0.0):
				_scatter(lamp, Transform3D(Basis(), p), false)
		x += 14.0
	# Along the grass sides too, close enough to show which way the road goes.
	for s in range(256, 500, 11):
		var p := line.point(s, 9.4)
		p.y = -0.03
		_scatter(lamp, Transform3D(Basis(), p), false)
	for k in 5:
		for z: float in [-6.0, 0.0, 6.0]:
			_scatter(AirPiece.part("yard", "approach"), _stand(Vector2(158 + k * 14, FinalCall.RUNWAY_Z + z), 90.0))


func _barriers() -> void:
	var block := TownKit.mesh(OLD % "street", "barrier")
	var tyre := TownKit.mesh(OLD % "street", "tyre")
	for run: Array in BARRIERS:
		var s: float = run[0]
		var lat: float = run[2]
		var n := 0
		while s < float(run[1]):
			var from := line.point(s, lat)
			var next := s + 0.4
			while line.point(next, lat).distance_to(from) < 3.05 and next < s + 9.0:
				next += 0.05
			var to := line.point(next, lat)
			var mid := (from + to) * 0.5
			mid.y = -0.02
			var out := (to - from).cross(Vector3.UP).normalized() * signf(lat)
			var at := Transform3D(Basis.looking_at(out) * Basis(Vector3.UP, _rng.randfn(0.0, 0.02)), mid)
			_scatter(block, at)
			var body := TownKit.body(self, Car.LAYER_SCENERY)
			TownKit.add_shape(
				body, TownKit.box(Vector3(from.distance_to(to) + 0.3, 3.0, 0.5)), at.translated(Vector3.UP * 1.5)
			)
			if n % 3 == 1:
				for h in 3:
					_scatter(tyre, Transform3D(Basis(Vector3.UP, h + n), mid + out * 0.75 + Vector3.UP * (h * 0.2)))
			n += 1
			s = next


func _plants() -> void:
	var plants := OLD % "plants"
	for i in 11000:
		var s := _rng.randf() * line.length
		var side := -1.0 if _rng.randf() < 0.42 else 1.0
		var out := _rng.randf()
		var p := line.point(s, (8.6 + out * out * 52.0) * side)
		p.y = -0.06
		if FinalCall.on_runway(p, 0.6) or FinalCall.on_apron(p) or absf(line.project(p).y) < 8.6 or _is_taken(p, 0.0):
			continue
		var clump := 0.5 + 0.25 * (sin(p.x * 0.31 + p.z * 0.17) + sin(p.z * 0.37 - p.x * 0.11 + 1.7))
		if clump < 0.5 and _rng.randf() < 0.8:
			continue
		var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.8, 1.7))
		_scatter(TownKit.mesh(plants, "grass_a" if _rng.randf() < 0.45 else "grass_b"), Transform3D(b, p), false)
	# Weeds in the joints of the apron.
	for i in 260:
		var cell := Vector2(_rng.randi_range(-7, 12), _rng.randi_range(-3, 2)) * 7.5
		var p := (
			Vector3(cell.x, -0.03, cell.y + _rng.randf() * 7.5)
			if i % 2
			else Vector3(cell.x + _rng.randf() * 7.5, -0.03, cell.y)
		)
		if not FinalCall.on_apron(p, -1.0) or absf(line.project(p).y) < 14.0 or _is_taken(p, 0.0):
			continue
		_scatter(
			TownKit.mesh(plants, "grass_b"),
			Transform3D(Basis(Vector3.UP, i).scaled(Vector3.ONE * _rng.randf_range(0.5, 1.0)), p),
			false
		)
	for i in 130:
		var a := _rng.randf() * TAU
		var p := Vector3(cos(a) * _rng.randf_range(125, 210), -0.05, sin(a) * _rng.randf_range(80, 150))
		if absf(line.project(p).y) > 24.0 and not _is_taken(p, 5.0) and not FinalCall.on_runway(p, 3.0):
			_scatter(
				TownKit.mesh(plants, "shrub"),
				Transform3D(Basis(Vector3.UP, a * 9.0).scaled(Vector3.ONE * _rng.randf_range(0.8, 1.7)), p)
			)


func _litter() -> void:
	# Where the drums and trolleys that can be dropped wait, others of their kind do too.
	for spot: Vector2 in [Vector2(472.5, 10.9), Vector2(400.5, 10.9)]:
		var at := line.point(spot.x, spot.y)
		at.y = 0.0
		for h in 3:
			_scatter(
				TownKit.mesh(OLD % "street", "pallet"),
				Transform3D(Basis(line.tangent(spot.x), Vector3.UP, line.right(spot.x)), at + Vector3.UP * h * 0.15)
			)
		for q: float in [-1.5, 1.4]:
			_scatter(
				AirPiece.part("drops", "drum"),
				Transform3D(Basis(), at + line.tangent(spot.x) * q + Vector3.UP * 0.44)
			)
	for spot: Vector3 in [Vector3(366, -13.4, 3.2), Vector3(176, -13.4, 3.2), Vector3(330, -20.0, 1.0)]:
		for k in 3:
			var at := line.point(spot.x - 6.5 - k * spot.z, spot.y - k * 0.4)
			at.y = 0.0
			_scatter(
				AirPiece.part("drops", "trolley"),
				Transform3D(Basis.looking_at(line.tangent(spot.x)) * Basis(Vector3.UP, _rng.randfn(0, 0.15)), at)
			)
	for i in 26:
		var p := Vector3(_rng.randf_range(-50, 70), 0, _rng.randf_range(-66, -58))
		if _is_taken(p, 1.0) or absf(line.project(p).y) < 13.0:
			continue
		var what: String = ["crate", "barrel", "pallet"][i % 3]
		_scatter(
			TownKit.mesh(OLD % "street", what),
			Transform3D(Basis(Vector3.UP, i), p + Vector3.UP * (0.44 if what == "barrel" else 0.0))
		)


func _far() -> void:
	# Perimeter fence, then low hills and the tree line.
	var fence := AirPiece.part("yard", "fence")
	for x in range(-168, 170, 6):
		for z: float in [-104.0, 92.0]:
			_scatter(fence, _stand(Vector2(x, z), 0.0 if z < 0.0 else 180.0), false)
	for z in range(-101, 92, 6):
		for x: float in [-171.0, 171.0]:
			if not FinalCall.on_runway(Vector3(x, 0, z), 4.0):
				_scatter(fence, _stand(Vector2(x, z), 90.0 if x < 0.0 else -90.0), false)
	var noise := FastNoiseLite.new()
	noise.seed = 3
	noise.frequency = 1.6
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 96
	for i in n + 1:
		var a := TAU * i / n
		var d := Vector3(cos(a), 0, sin(a))
		var h := (
			9.0
			+ 16.0 * absf(noise.get_noise_2d(d.x * 1.3, d.z * 1.3) * 1.6)
			+ 3.0 * noise.get_noise_2d(d.x * 9.0, d.z * 9.0)
		)
		for ring: Array in [[250.0, -1.0], [300.0, h * 0.55], [360.0, h], [420.0, h * 0.8]]:
			st.set_color(Color(0.62, 0.62, 0.62))
			st.add_vertex(d * float(ring[0]) + Vector3.UP * float(ring[1]))
	for i in n:
		for k in 3:
			var a := i * 4 + k
			for j: int in [a, a + 1, a + 4, a + 1, a + 5, a + 4]:
				st.add_index(j)
	st.generate_normals()
	var hills := TownKit.place(self, st.commit(), Transform3D.IDENTITY, FinalCall.shaded("field", "dirt"))
	hills.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 150:
		var a := _rng.randf() * TAU
		var p := Vector3(cos(a), 0, sin(a)) * _rng.randf_range(215, 262)
		if FinalCall.on_runway(p, 20.0) and absf(p.x) < 240.0:
			continue
		var b := Basis(Vector3.UP, a * 7.0).scaled(Vector3.ONE * _rng.randf_range(1.0, 1.7))
		_scatter(TownKit.mesh(OLD % "plants", "tree_a" if i % 3 else "tree_b"), Transform3D(b, p), false)
