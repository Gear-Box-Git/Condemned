class_name DeckDressing
extends Node3D
## Everything on Top Deck that is not road, piece or drop: the edge of the roof, parked
## cars, paint, masts, the floor below, the streets and the city, and an overcast sky.

## West half: model, stall x, stall z. The east half's cars belong to the slab.
const CARS := [
	["pickup_olive", -56.6, -2.9],
	["saloon_white", -56.6, 2.5],
	["saloon_silver", -53.5, 2.5],
	["pickup_blue", -50.4, -2.9],
	["saloon_red", -50.4, 2.5],
	["saloon_navy", -47.3, -2.9],
	["pickup_sand", -44.2, 2.5],
	["saloon_yellow", -44.2, -2.9],
	["saloon_silver", -38.0, -2.9],
	["saloon_red", -38.0, 2.5],
	["pickup_blue", -34.9, 2.5],
	["saloon_white", -31.8, -2.9],
	["pickup_olive", -31.8, 2.5]
]
const STALLS := {"west": [-58.15, 10], "east": [25.55, 9]}
const MASTS := [
	Vector2(-60, -40.6),
	Vector2(14, -40.6),
	Vector2(56, -40.6),
	Vector2(-72, 40.8),
	Vector2(24, 40.8),
	Vector2(62, 40.6)
]
## Streets: model, x, z, quarter turns. Fronts face the car park.
const NEAR := [
	["house_d_far", -92, -74, 0],
	["house_h_far", -76, -74, 0],
	["house_e_far", -58, -74, 0],
	["house_c_far", -40, -74, 0],
	["house_d_far", -22, -75, 0],
	["house_i_far", -4, -74, 0],
	["house_h_far", 12, -74, 0],
	["house_e_far", 30, -74, 0],
	["house_a_far", 48, -74, 0],
	["house_d_far", 66, -75, 0],
	["house_c_far", 84, -74, 0],
	["house_d_far", 122, -62, -1],
	["house_e_far", 122, -43, -1],
	["house_a_far", 123, -25, -1],
	["house_h_far", 122, -8, -1],
	["house_i_far", 122, 9, -1],
	["house_d_far", 123, 27, -1],
	["house_c_far", 122, 45, -1],
	["house_e_far", 122, 64, -1],
	["house_e_far", -114, -56, 1],
	["house_h_far", -114, -38, 1],
	["house_d_far", -115, -21, 1],
	["house_a_far", -114, -3, 1],
	["house_c_far", -114, 14, 1],
	["house_i_far", -114, 31, 1],
	["house_d_far", -115, 50, 1],
	["house_e_far", -114, 70, 1],
	["house_a_far", -88, 78, 2],
	["house_i_far", -70, 78, 2],
	["house_d_far", -52, 79, 2],
	["house_e_far", -33, 78, 2],
	["house_h_far", -15, 78, 2],
	["house_c_far", 2, 78, 2],
	["house_a_far", 20, 78, 2],
	["house_d_far", 38, 79, 2],
	["house_i_far", 56, 78, 2],
	["house_e_far", 75, 78, 2],
	["house_h_far", 94, 78, 2]
]
const WALLS := ["", "brick_red", "", "plaster_flaking", "brick_cream", "", "brick_dark", "plaster_ochre"]

var map: TopDeck
var line: TrackLine

var _rng := RandomNumberGenerator.new()
## [mesh, slab, shadows] to transforms.
var _many := {}
## The same keys to the node that draws them.
var _drawn := {}
## Bays of wall that can be taken out: [transform, key, number in that list, collision shape].
var _bays: Array = []
var _parked: StaticBody3D
var _vents: StaticBody3D


func build(for_map: TopDeck) -> void:
	map = for_map
	line = map.routes.main
	_rng.seed = 31
	_light()
	_edges()
	_stalls()
	_props()
	_below()
	_street()
	_city()
	_flush()


func _light() -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	# A pale sun behind thin cloud: wide soft shadows and most of the light from the sky.
	sun.look_at_from_position(Vector3.ZERO, Vector3(0.62, -0.80, -0.42))
	sun.light_color = Color(1.0, 0.95, 0.88)
	sun.light_energy = 1.7
	sun.light_angular_distance = 2.5
	sun.shadow_enabled = true
	sun.shadow_blur = 1.8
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
	sky.sky_top_color = Color(0.47, 0.52, 0.58)
	sky.sky_horizon_color = Color(0.74, 0.75, 0.75)
	sky.sky_curve = 0.22
	sky.ground_horizon_color = Color(0.60, 0.59, 0.57)
	sky.ground_bottom_color = Color(0.27, 0.26, 0.25)
	sky.sun_angle_max = 30.0
	sky.sun_curve = 0.2
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.62
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.0
	env.ssao_enabled = true
	env.ssao_radius = 1.6
	env.ssao_intensity = 2.4
	env.ssao_power = 1.4
	env.ssao_light_affect = 0.15
	env.glow_enabled = true
	env.glow_intensity = 0.3
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.3
	env.fog_enabled = true
	env.fog_light_color = Color(0.66, 0.67, 0.68)
	env.fog_light_energy = 0.55
	env.fog_density = 0.0012
	env.fog_sky_affect = 0.3
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.16
	env.adjustment_saturation = 1.04
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)


## Queue a copy, to be drawn with its like on the same slab. Slab -1 is the ground below.
func _scatter(mesh: Mesh, at: Transform3D, shadows := true, slab := -2) -> void:
	var on := DeckKit.section(at.origin.x) if slab == -2 else slab
	var key := [mesh, on, shadows]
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
		(self if key[1] < 0 else map.part(key[1])).add_child(node)
		_drawn[key] = node
	_many.clear()


## For the solo job: takes the parked cars off the west half and the machinery out of the way.
func clear_for_job() -> void:
	for c: Array in CARS:
		var node: Node3D = _drawn[[DeckKit.part("parked", c[0]), 0, true]]
		node.visible = false
	for on in 2:
		var key := [DeckKit.part("props", "vent"), on, true]
		if _drawn.has(key):
			(_drawn[key] as Node3D).visible = false
	TownKit.enable(_parked, false)
	TownKit.enable(_vents, false)


## For the solo job: takes out the bays of wall within `half` metres of a point. The last
## bay at each end stays as a broken stump.
func open_edge(at: Vector3, half: float) -> void:
	var found := _bays.filter(func(b: Array) -> bool: return b[0].origin.distance_to(at) < half)
	for i in found.size():
		var bay: Array = found[i]
		(_drawn[bay[1]] as MultiMeshInstance3D).multimesh.set_instance_transform(
			bay[2], Transform3D(Basis.from_scale(Vector3.ZERO), bay[0].origin)
		)
		(bay[3] as CollisionShape3D).disabled = true
		if i == 0 or i == found.size() - 1:
			var stump := DeckKit.part("edge", "end_l" if i == 0 else "end_r")
			TownKit.place(map.part_at(bay[0].origin.x), stump, bay[0])


# The roof


func _edges() -> void:
	var r := TopDeck.ROOF
	_edge(Vector3(r.position.x, 0, r.position.y + 0.2), Vector3(r.end.x, 0, r.position.y + 0.2), TopDeck.GAPS.north)
	_edge(Vector3(r.end.x, 0, r.end.y - 0.2), Vector3(r.position.x, 0, r.end.y - 0.2), TopDeck.GAPS.south)
	_edge(Vector3(r.end.x - 0.2, 0, r.position.y), Vector3(r.end.x - 0.2, 0, r.end.y), Vector2.INF)
	_edge(Vector3(r.position.x + 0.2, 0, r.end.y), Vector3(r.position.x + 0.2, 0, r.position.y), Vector2.INF)


## A run of wall with one place where bays are missing. The outer face of a bay is its -Z.
func _edge(a: Vector3, b: Vector3, gap: Vector2) -> void:
	var bodies: Array[StaticBody3D] = [null, null, null, null]
	var way := (b - a).normalized()
	var n := int(round(a.distance_to(b) / 4.0))
	var long := a.distance_to(b) / n
	var kinds := ["parapet_a", "parapet_b", "parapet_c"]
	for i in n:
		var mid := a + way * long * (i + 0.5)
		var at := Transform3D(Basis(way * (long / 4.0), Vector3.UP, way.cross(Vector3.UP)), mid)
		var mesh := DeckKit.part("edge", kinds[_rng.randi() % 3])
		if gap.is_finite() and mid.x > gap.x and mid.x < gap.y:
			var first := mid.x - gap.x < long
			var last := gap.y - mid.x < long
			if first or last:
				var ends_right := first == (way.x > 0.0)
				_scatter(DeckKit.part("edge", "end_l" if ends_right else "end_r"), at)
			# Something to see before it is too late.
			if i % 2:
				var tape := Transform3D(
					Basis(Vector3.UP, _rng.randf_range(-0.2, 0.2)), mid + Vector3(0, 0, -2.6 * signf(mid.z))
				)
				_scatter(DeckKit.part("props", "trestle"), tape)
			continue
		if absf(way.z) > 0.5 and mid.x > 0.0:
			if map.slab.claim_wall(mesh, at) or map.ramp.claim_wall(mesh, at):
				continue
		_scatter(mesh, at)
		var on := DeckKit.section(mid.x)
		var key := [mesh, on, true]
		if bodies[on] == null:
			bodies[on] = TownKit.body(map.part(on), Car.LAYER_SCENERY)
		var shape := TownKit.add_shape(
			bodies[on], TownKit.box(Vector3(long + 0.05, 3.2, 0.5)), at.orthonormalized().translated(Vector3.UP * 1.6)
		)
		_bays.append([at, key, _many[key].size() - 1, shape])


func _stalls() -> void:
	var paint := DeckKit.flat(0.8)
	var tools: Array[SurfaceTool] = []
	for i in 4:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		tools.append(st)
	for side: String in STALLS:
		var from: float = STALLS[side][0]
		for i in STALLS[side][1] + 1:
			for z: float in [-2.9, 2.5]:
				_stripe(tools, Vector3(from + i * 3.1, 0, z), Vector2(0.055, 2.5))
				if i > 0:
					var stop := Vector3(from + i * 3.1 - 1.55, 0, z + (2.05 if z < 0.0 else -2.05))
					_scatter(DeckKit.part("props", "wheel_stop"), Transform3D(Basis(), stop), false)
	for i in 4:
		var m := TownKit.place(map.part(i), tools[i].commit(), Transform3D.IDENTITY, paint)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_parked = TownKit.body(self, Car.LAYER_SCENERY)
	for i in CARS.size():
		var c: Array = CARS[i]
		var at := Transform3D(
			Basis(Vector3.UP, (0.0 if c[2] < 0.0 else PI) + _rng.randf_range(-0.04, 0.04)),
			Vector3(c[1] + _rng.randf_range(-0.12, 0.12), 0, c[2] + _rng.randf_range(-0.2, 0.2))
		)
		_scatter(DeckKit.part("parked", c[0]), at)
		TownKit.add_shape(_parked, TownKit.box(Vector3(1.8, 1.5, 4.4)), at.translated(Vector3.UP * 0.9))


## White paint, worn away in patches.
func _stripe(tools: Array[SurfaceTool], at: Vector3, half: Vector2) -> void:
	var st := tools[DeckKit.section(at.x)]
	var z := -half.y
	while z < half.y:
		var end := minf(z + _rng.randf_range(0.2, 0.9), half.y)
		var tone := Color(0.62, 0.61, 0.57) * _rng.randf_range(0.72, 1.0)
		if _rng.randf() > 0.12:
			for v: Vector2 in [
				Vector2(-half.x, z),
				Vector2(half.x, z),
				Vector2(half.x, end),
				Vector2(-half.x, z),
				Vector2(half.x, end),
				Vector2(-half.x, end)
			]:
				st.set_normal(Vector3.UP)
				st.set_color(tone)
				st.add_vertex(at + Vector3(v.x, 0.012, v.y))
		z = end


func _props() -> void:
	var hut := DeckKit.part("props", "hut")
	var at := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-82.2, 0, 21.0))
	var solid := TownKit.body(self, Car.LAYER_SCENERY)
	_scatter(hut, at)
	TownKit.add_shape(solid, TownKit.box(Vector3(5.6, 3.2, 4.2)), at.translated(Vector3.UP * 1.6))
	for p: Vector2 in MASTS:
		var foot := Transform3D(Basis(), Vector3(p.x, 0, p.y))
		_scatter(DeckKit.part("props", "mast"), foot)
		TownKit.add_shape(
			TownKit.body(map.part_at(p.x), Car.LAYER_SCENERY),
			TownKit.box(Vector3(0.8, 3, 0.8)),
			foot.translated(Vector3.UP * 1.5)
		)
	# Machinery stands where nobody should be driving: the pockets of the pinch.
	_vents = TownKit.body(self, Car.LAYER_SCENERY)
	for v: Array in [
		[Vector3(-3.5, 0, -30.5), 0.1],
		[Vector3(3.5, 0, -32.0), -0.05],
		[Vector3(-8.5, 0, 33.5), 0.0],
		[Vector3(-1.0, 0, 34.5), 0.08]
	]:
		var spot := Transform3D(Basis(Vector3.UP, v[1]), v[0])
		_scatter(DeckKit.part("props", "vent"), spot)
		TownKit.add_shape(_vents, TownKit.box(Vector3(2.3, 2.6, 1.7)), spot.translated(Vector3.UP * 1.3))
	var pay := Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-22.0, 0, 5.4))
	_scatter(DeckKit.part("props", "meter"), pay)
	TownKit.add_shape(solid, TownKit.box(Vector3(0.7, 2, 0.6)), pay.translated(Vector3.UP))
	# The barrels that can be dropped wait on pallets with others of their kind.
	for spot: Vector2 in [Vector2(26.5, -10.9), Vector2(124.5, 10.9), Vector2(314.5, 10.9)]:
		var p := line.point(spot.x, spot.y)
		var along := line.tangent(spot.x)
		var facing := Basis(along, Vector3.UP, line.right(spot.x))
		for h in 3:
			_scatter(TownKit.mesh("street", "pallet"), Transform3D(facing, p + Vector3.UP * h * 0.15))
		for q: float in [-1.5, 1.4]:
			_scatter(DeckKit.part("drops", "drum"), Transform3D(Basis(), p + along * q + Vector3.UP * 0.44))
	for i in 26:
		var s := _rng.randf() * line.length
		var side := 1.0 if i % 2 else -1.0
		var p := line.point(s, side * _rng.randf_range(6.6, 7.4))
		var turn := Basis(Vector3.UP, _rng.randf() * TAU)
		if i % 5 == 0:
			turn = turn * Basis(Vector3.RIGHT, 1.45)
			p.y = 0.14
		_scatter(DeckKit.part("props", "cone"), Transform3D(turn, p))
	# Weeds in the joints and along the walls.
	for i in 420:
		var r := TopDeck.ROOF
		var p := Vector3(_rng.randf_range(r.position.x + 0.6, r.end.x - 0.6), 0, 0)
		p.z = r.position.y + 0.6 if _rng.randf() < 0.5 else r.end.y - 0.6
		p.z += _rng.randfn(0.0, 0.12)
		if _rng.randf() < 0.3:
			p.x = r.position.x + 0.6
			p.z = _rng.randf_range(r.position.y + 1.0, r.end.y - 1.0)
		if sin(p.x * 0.6) + sin(p.z * 0.4 + 1.0) + _rng.randf() < 0.7:
			continue
		var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.5, 1.2))
		_scatter(TownKit.mesh("plants", "grass_b"), Transform3D(b, p), false)


# Under it and round it


func _below() -> void:
	var concrete := MatLib.get_material(&"concrete")
	var r := TopDeck.ROOF.grow(0.6)
	var c := r.get_center()
	var list := [
		[
			DeckKit.block(Vector3(r.size.x, 0.8, r.size.y), Vector3(c.x, TopDeck.FLOOR - 0.4, c.y)),
			Transform3D.IDENTITY,
			concrete
		]
	]
	for z: float in [r.position.y, r.end.y]:
		list.append(
			[
				DeckKit.block(Vector3(r.size.x, 1.5, 0.24), Vector3(c.x, TopDeck.FLOOR + 0.25, z)),
				Transform3D.IDENTITY,
				concrete
			]
		)
	var column := DeckKit.part("edge", "column")
	var x := r.position.x + 3.0
	while x < r.end.x:
		for z: float in [-41.0, -28.0, -14.0, 0.0, 14.0, 28.0, 41.5]:
			list.append([column, Transform3D(Basis(), Vector3(x, TopDeck.FLOOR - 0.8, z))])
			if x < DeckKit.FOLDS[0]:
				list.append([column, Transform3D(Basis(), Vector3(x, -0.75, z))])
		x += 12.6
	TownKit.place(self, TownKit.merge(list), Transform3D.IDENTITY)


func _street() -> void:
	var y := TopDeck.STREET
	var tar := MatLib.get_material(&"roof_felt").duplicate() as ShaderMaterial
	tar.set_shader_parameter(&"metres", 5.0)
	tar.set_shader_parameter(&"tint", Color(0.92, 0.9, 0.88))
	TownKit.place(self, DeckKit.sheet(Rect2(-420, -420, 840, 840), y), Transform3D.IDENTITY, tar)
	var walk := MatLib.get_material(&"paving")
	var slabs := []
	for r: Rect2 in [
		Rect2(-92, -49, 180, 98.5),
		Rect2(-104, -92, 212, 26),
		Rect2(-104, 70, 212, 30),
		Rect2(114, -96, 26, 200),
		Rect2(-130, -96, 24, 200)
	]:
		var c := r.get_center()
		slabs.append(
			[DeckKit.block(Vector3(r.size.x, 0.4, r.size.y), Vector3(c.x, y, c.y)), Transform3D.IDENTITY, walk]
		)
	TownKit.place(self, TownKit.merge(slabs), Transform3D.IDENTITY)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for road: Array in [
		[Vector3(-100, y, 60), Vector3.RIGHT, 210.0],
		[Vector3(-100, y, -57), Vector3.RIGHT, 210.0],
		[Vector3(-99, y, -70), Vector3.BACK, 140.0]
	]:
		var d := 0.0
		while d < road[2]:
			var way: Vector3 = road[1]
			var side := way.cross(Vector3.UP) * 0.09
			var a: Vector3 = road[0] + way * d + Vector3.UP * 0.02
			var b := a + way * 2.6
			for v: Vector3 in [a - side, b - side, b + side, a - side, b + side, a + side]:
				st.set_normal(Vector3.UP)
				st.set_color(Color(0.6, 0.59, 0.55))
				st.add_vertex(v)
			d += 7.0
	TownKit.place(self, st.commit(), Transform3D.IDENTITY, DeckKit.flat(0.8))
	var kinds := TownKit.parts(DeckKit.MODELS % "parked").keys()
	for row: Array in [
		[Vector3(-86, y, 55.0), 0.0],
		[Vector3(-86, y, 65.0), PI],
		[Vector3(-86, y, -53.0), PI],
		[Vector3(-86, y, -62.0), 0.0]
	]:
		for i in 28:
			if _rng.randf() < 0.42:
				var p: Vector3 = row[0] + Vector3.RIGHT * (i * 6.2 + _rng.randf_range(-0.5, 0.5))
				var turn := Basis(Vector3.UP, PI * 0.5 + row[1] + _rng.randf_range(-0.04, 0.04))
				_scatter(DeckKit.part("parked", kinds[_rng.randi() % kinds.size()]), Transform3D(turn, p), true, -1)
	for i in 26:
		var p := Vector3(-90 + i * 7.6, y, 68.0 if i % 2 else -66.0)
		if _rng.randf() < 0.6:
			var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.8, 1.05))
			_scatter(TownKit.mesh("plants", "tree_a" if i % 3 else "tree_b"), Transform3D(b, p), true, -1)


func _city() -> void:
	var y := TopDeck.STREET
	var blocks := {}
	for i in NEAR.size():
		var h: Array = NEAR[i]
		var at := Transform3D(Basis(Vector3.UP, h[3] * PI * 0.5), Vector3(h[1], y, h[2]))
		_house(blocks, h[0], at, WALLS[i % WALLS.size()])
	# Taller blocks behind, on the grid of the streets, lower to the south.
	var tall := ["tower_a", "house_d_far", "tower_b", "house_e_far", "tower_c", "house_h_far", "tower_a", "tower_b"]
	var k := 0
	for row in range(-9, 10):
		for col in range(-11, 12):
			var p := Vector3(col * 23.0 + (6.0 if row % 2 else -4.0), y, row * 24.0)
			var out := maxf(absf(p.x) - 128.0, absf(p.z) - 92.0)
			if out < 8.0 or out > 118.0 or col % 5 == 0:
				continue
			var id: String = tall[(k * 3 + row + 40) % tall.size()]
			k += 1
			if p.z > 92.0 and out < 40.0 and id.begins_with("tower"):
				id = "house_d_far"
			var turn := Basis(Vector3.UP, PI * 0.5 * ((k * 7) % 4))
			_house(blocks, id, Transform3D(turn, p), WALLS[(k * 5) % WALLS.size()], out > 30.0)
	for key: Vector3i in blocks:
		var m := TownKit.place(self, TownKit.merge(blocks[key]), Transform3D.IDENTITY)
		if key.z:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _house(blocks: Dictionary, id: String, at: Transform3D, wall: String, far := false) -> void:
	var mesh := DeckKit.part("towers", id) if id.begins_with("tower") else TownKit.mesh(id, id)
	var name := mesh.surface_get_material(0).resource_name
	var swap: Material = null
	if wall and (name.begins_with("brick") or name.begins_with("plaster")):
		swap = MatLib.get_material(StringName(wall))
	var key := Vector3i(int(floor(at.origin.x / 70.0)), int(floor(at.origin.z / 70.0)), int(far))
	if not blocks.has(key):
		blocks[key] = []
	blocks[key].append([mesh, at, swap])
