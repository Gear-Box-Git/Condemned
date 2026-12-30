class_name SnowDressing
extends Node3D
## Everything on Whiteout that is not road, piece or drop: chalets, forest, ploughed banks
## and their red poles, woodpiles, the low sun.

const MODELS := "res://maps/whiteout/models/%s.glb"
## Model, place, turn. Fronts look down the valley, as they would.
const CHALETS := [
	["chalet_b", Vector2(-13, -21), 0.05],
	["chalet_a", Vector2(-30, 36.5), 0.0],
	["chalet_a", Vector2(24, 42.5), -0.05],
	["chalet_b", Vector2(-50, -66), 0.12],
	["chalet_a", Vector2(-24, -68), 0.0],
	["chalet_b", Vector2(-1, -62), -0.06],
	["chalet_c", Vector2(-93, -44), 0.5],
	["chalet_b", Vector2(-97, 6), 0.45],
	["chalet_a", Vector2(-78, 4), 0.25],
	["chalet_c", Vector2(-101, 38), 0.7],
	["chalet_b", Vector2(97, -30), -0.5],
	["chalet_a", Vector2(92, 29), -0.35],
	["chalet_c", Vector2(66, 12), -0.2],
	["chalet_b", Vector2(-58, 78), 0.1],
	["chalet_a", Vector2(-4, 82), PI + 0.1],
	["chalet_c", Vector2(50, 79), PI - 0.15]
]
## Trees that stand by themselves inside the lap: place, model, size.
const LONERS := [
	[Vector2(-44, 33), "spruce_a", 0.9],
	[Vector2(-41, 28), "spruce_b", 1.0],
	[Vector2(-46, 38.5), "spruce_a", 1.0],
	[Vector2(3, -22), "spruce_c", 1.1],
	[Vector2(11, -25), "spruce_a", 0.85],
	[Vector2(-44, -28), "spruce_b", 0.9],
	[Vector2(-49, -31), "spruce_c", 1.1],
	[Vector2(6, 12), "spruce_b", 0.95],
	[Vector2(8, 39), "spruce_a", 0.8],
	[Vector2(35, 37), "spruce_c", 1.2],
	[Vector2(-9, 9), "spruce_c", 1.0],
	[Vector2(-58, 40), "spruce_b", 0.9],
	[Vector2(-55, 36), "spruce_c", 1.0],
	[Vector2(46, 43), "spruce_b", 0.9]
]

var map: Whiteout
var line: TrackLine

var _rng := RandomNumberGenerator.new()
var _many := {}
## Lines of sight from the camera to the road: [lens, road].
var _sights: Array = []


static func part(file: String, id: String) -> Mesh:
	return TownKit.mesh(MODELS % file, id)


func build(for_map: Whiteout) -> void:
	map = for_map
	line = map.routes.main
	_rng.seed = 17
	_look_along()
	_light()
	_village()
	_forest()
	lay_banks(self, map, 0.0, -1.0, 31)
	_yard()
	_flush()


func _light() -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	# Low in the south-east: warm on the snow, long blue shadows up the slope.
	sun.look_at_from_position(Vector3.ZERO, Vector3(-0.66, -0.50, -0.56))
	sun.light_color = Color(1.0, 0.90, 0.77)
	sun.light_energy = 2.15
	# No angular size: its soft shadows darken a whole slope this big and this evenly lit.
	sun.shadow_enabled = true
	sun.shadow_blur = 1.7
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 1.6
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 190.0
	sun.directional_shadow_split_1 = 0.28
	sun.directional_shadow_fade_start = 0.85
	sun.directional_shadow_blend_splits = true
	add_child(sun)
	var env := Environment.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color(0.30, 0.44, 0.66)
	sky.sky_horizon_color = Color(0.86, 0.84, 0.82)
	sky.ground_horizon_color = Color(0.70, 0.76, 0.84)
	sky.ground_bottom_color = Color(0.52, 0.60, 0.72)
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.50, 0.63, 0.86)
	env.ambient_light_energy = 0.62
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.16
	env.ssao_enabled = true
	env.ssao_radius = 1.4
	env.ssao_intensity = 1.8
	env.ssao_power = 1.4
	env.ssao_light_affect = 0.08
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.3
	env.fog_enabled = true
	env.fog_light_color = Color(0.70, 0.78, 0.90)
	env.fog_light_energy = 0.8
	env.fog_density = 0.0011
	env.fog_sky_affect = 0.2
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.10
	env.adjustment_saturation = 1.08
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)


func _scatter(mesh: Mesh, at: Transform3D, shadows := true) -> void:
	var key := [mesh, int(at.origin.x > 0.0) * 2 + int(at.origin.z > 0.0) + 4 * int(at.origin.z < -62.0), shadows]
	if not _many.has(key):
		_many[key] = []
	_many[key].append(at)


func _flush() -> void:
	for key: Array in _many:
		_spread(self, key[0], _many[key], key[2])
	_many.clear()


static func _spread(parent: Node3D, mesh: Mesh, list: Array, shadows: bool) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, list[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	if not shadows:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)


## Ploughed snow and red poles along both edges of the road, as high as the line is now.
static func lay_banks(parent: Node3D, map: Whiteout, s_from: float, s_to: float, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var piles := {"bank_a": [], "bank_b": [], "bank_c": [], "crumbs": []}
	var poles: Array = []
	var frame := IcePond.frame(map.routes.main, map.pond_s)
	for side: float in [-1.0, 1.0]:
		var count := 0
		for run in map.edge_runs(6.75 * side, 1.9, s_from, s_to):
			for i in run.size() - 1:
				var way := run[i + 1] - run[i]
				if way.length() < 0.4:
					continue
				var p := (run[i] + run[i + 1]) * 0.5
				if absf((frame.affine_inverse() * p).x) < IcePond.HALF + 0.6 and p.z > 40.0:
					continue
				var out := way.normalized().cross(Vector3.UP) * side
				var at := p + out * rng.randf_range(-0.25, 0.3) + Vector3.UP * rng.randf_range(0.3, 0.5)
				var turn := Basis(way.normalized(), Vector3.UP, way.normalized().cross(Vector3.UP)).orthonormalized()
				turn = turn * Basis(Vector3.UP, rng.randf_range(-0.2, 0.2) + (PI if rng.randf() < 0.5 else 0.0))
				var size := Vector3(way.length() / 2.0, rng.randf_range(1.2, 1.9), rng.randf_range(1.2, 1.7))
				piles[["bank_a", "bank_b", "bank_c"][rng.randi_range(0, 2)]].append(Transform3D(turn.scaled_local(size), at))
				var loose := p - out * rng.randf_range(0.75, 1.3)
				loose.y = p.y
				if rng.randf() < 0.6:
					piles["crumbs"].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), loose))
				count += 1
				if count % 7 == 0:
					var lean := Basis.from_euler(Vector3(rng.randfn(0, 0.05), 0, rng.randfn(0, 0.05)))
					poles.append(Transform3D(lean, p - out * 0.45))
	for id: String in piles:
		_spread(parent, part("snow", id), piles[id], id != "crumbs")
	_spread(parent, part("props", "pole"), poles, true)


## Where the lens will be, near enough, for every part of the lap.
func _look_along() -> void:
	var s := 0.0
	while s < line.length:
		var way := line.smooth_tangent(s + 9.0, 15.0)
		way.y = 0.0
		way = way.normalized()
		for dist: float in [19.0, 30.0]:
			var pitch := deg_to_rad(33.0)
			var aim := line.point(s) + way * dist * 0.16
			var eye := aim - (way * cos(pitch) + Vector3.DOWN * sin(pitch)) * dist
			_sights.append([eye, line.point(s), line.point(s) + way * 16.0])
		s += 5.0


## True if something this tall at p would stand between the lens and the road.
func _blocks(p: Vector3, height: float, reach: float) -> bool:
	for sight: Array in _sights:
		var lens: Vector3 = sight[0]
		if absf(lens.x - p.x) > 46.0 or absf(lens.z - p.z) > 46.0:
			continue
		for i: int in [1, 2]:
			var to: Vector3 = sight[i]
			var a := Vector2(lens.x, lens.z)
			var b := Vector2(to.x, to.z)
			var q := Vector2(p.x, p.z)
			var k := clampf((q - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
			if q.distance_to(a.lerp(b, k)) < reach and p.y + height > lerpf(lens.y, to.y, k) - 0.6:
				return true
	return false


func _village() -> void:
	for c: Array in CHALETS:
		var spot: Vector2 = c[1]
		var at := Vector3(spot.x, map.ground.height(spot.x, spot.y) - 0.1, spot.y)
		var home := Transform3D(Basis(Vector3.UP, c[2]), at)
		var m := TownKit.place(self, part("chalets", c[0]), home)
		var body := TownKit.body(self, Car.LAYER_SCENERY)
		body.set_meta(&"fade", m)
		TownKit.add_shape(body, TownKit.box(Vector3(10.4, 6.0, 8.0)), home.translated_local(Vector3.UP * 3.0))
		if spot.y > -40.0 and spot.y < 50.0 and absf(spot.x) < 70.0:
			var lamp := OmniLight3D.new()
			lamp.light_color = Color(1.0, 0.70, 0.38)
			lamp.light_energy = 1.6
			lamp.omni_range = 8.0
			lamp.distance_fade_enabled = true
			lamp.distance_fade_begin = 70.0
			lamp.distance_fade_length = 20.0
			add_child(lamp)
			lamp.position = home * Vector3(0, 2.2, 5.2)


func _clear_of_houses(p: Vector3, reach: float) -> bool:
	for c: Array in CHALETS:
		if Vector2(p.x, p.z).distance_to(c[1]) < 6.0 + reach:
			return false
	return Vector2(p.x - Avalanche.CHALET.x, p.z - Avalanche.CHALET.z).length() > 6.0 + reach


func _plant(id: String, p: Vector3, size: float) -> void:
	p.y = map.ground.height(p.x, p.z) - 0.05
	var turn := Basis.from_euler(Vector3(_rng.randfn(0, 0.03), _rng.randf() * TAU, _rng.randfn(0, 0.03)))
	var home := Transform3D(turn.scaled(Vector3(size, size * _rng.randf_range(0.92, 1.12), size)), p)
	if map.avalanche.reaches(p) < INF:
		map.avalanche.take_tree(part("trees", id), home)
	else:
		_scatter(part("trees", id), home)


func _forest() -> void:
	for l: Array in LONERS:
		var spot: Vector2 = l[0]
		_plant(l[1], Vector3(spot.x, 0, spot.y), l[2])
	var clump := FastNoiseLite.new()
	clump.seed = 4
	clump.frequency = 0.022
	var z := -168.0
	while z < 118.0:
		var x := -150.0
		while x < 150.0:
			var p := Vector3(x + _rng.randf_range(-2.2, 2.2), 0, z + _rng.randf_range(-2.2, 2.2))
			x += 5.2
			var pick := _rng.randf()
			var off := map.ground.off_road(p.x, p.z)
			if off < 12.0 or _inside(p) or not _clear_of_houses(p, 2.2) or _near_tower(p):
				continue
			# Thick up the mountain, open round the houses, a ride where the snow will run.
			var want := 0.30 + 0.75 * clump.get_noise_2d(p.x, p.z)
			want += 0.42 * smoothstep(-58.0, -84.0, p.z) + 0.16 * smoothstep(74.0, 92.0, p.z)
			want += 0.22 * smoothstep(92.0, 112.0, absf(p.x))
			if map.avalanche.depth(p.x, p.z) > 0.3:
				want = 0.16 if p.z < -66.0 else 0.32
			if pick > want:
				continue
			var id: String = ["spruce_a", "spruce_a", "spruce_b", "spruce_c"][_rng.randi_range(0, 3)]
			var size := _rng.randf_range(0.8, 1.25)
			var tall: float = {"spruce_a": 9.4, "spruce_b": 7.2, "spruce_c": 4.4}[id] * size
			p.y = map.ground.height(p.x, p.z)
			if _blocks(p, tall, 2.6 * size + 0.6):
				if _blocks(p, 4.0, 2.0):
					continue
				id = "spruce_c"
				size = 0.8
			_plant(id, p, size)
		z += 5.2


## Inside the lap only the trees that were asked for grow.
func _inside(p: Vector3) -> bool:
	if absf(p.x) > 90.0 or p.z < -48.0 or p.z > 60.0:
		return false
	var at := line.project(p)
	return at.y > 0.0


func _near_tower(p: Vector3) -> bool:
	for foot: Vector3 in [CableTower.WEST, CableTower.EAST, CableTower.FOOT]:
		if Vector2(p.x - foot.x, p.z - foot.z).length() < 5.5:
			return true
	return false


func _stand(file: String, id: String, x: float, z: float, turn: float) -> void:
	_scatter(part(file, id), Transform3D(Basis(Vector3.UP, turn), Vector3(x, map.ground.height(x, z), z)))


func _yard() -> void:
	for c: Array in CHALETS:
		var spot: Vector2 = c[1]
		var home := Transform3D(Basis(Vector3.UP, c[2]), Vector3(spot.x, 0, spot.y))
		var by := home * Vector3(6.6, 0, -0.5)
		if map.ground.off_road(by.x, by.z) > 9.0:
			_stand("props", "woodpile", by.x, by.z, float(c[2]) + PI * 0.5)
		var rack := home * Vector3(-3.0, 0, 6.6)
		if map.ground.off_road(rack.x, rack.z) > 9.0:
			_stand("props", "skis", rack.x, rack.z, c[2])
	# The logs that can be dropped come off stacks beside the road.
	for drop in map.small_drops:
		if drop is SnowLog:
			var s := line.project(drop.place()).x
			var p := line.point(s - 1.5, 12.0 * drop.get_meta(&"side"))
			var t := line.tangent(s)
			_stand("props", "woodpile", p.x, p.z, atan2(-t.z, t.x))
