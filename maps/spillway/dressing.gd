class_name SpillwayDressing
extends Node3D
## Everything on Spillway that is not road, piece or drop: the dam itself, the lake, crash
## barriers, lamps, trees and grass, the next pylon and a warm afternoon sky.

const M := Transform3D.IDENTITY

var map: Spillway
var line: TrackLine

var _rng := RandomNumberGenerator.new()
## [mesh, cell, shadows] to transforms.
var _many := {}


func build(for_map: Spillway) -> void:
	map = for_map
	line = map.routes.main
	_rng.seed = 9
	_light()
	_dam()
	_edges()
	_lamps()
	_stands()
	_plants()
	_flush()


func _light() -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	# Low from the south-west: the face of the dam is lit and the buttresses throw shadows.
	sun.look_at_from_position(Vector3.ZERO, Vector3(0.62, -0.60, -0.52))
	sun.light_color = Color(1.0, 0.89, 0.72)
	sun.light_energy = 2.5
	sun.light_angular_distance = 0.8
	sun.shadow_enabled = true
	sun.shadow_blur = 1.2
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
	sky.sky_top_color = Color(0.36, 0.50, 0.66)
	sky.sky_horizon_color = Color(0.80, 0.78, 0.70)
	sky.sky_curve = 0.16
	sky.ground_horizon_color = Color(0.62, 0.60, 0.50)
	sky.ground_bottom_color = Color(0.22, 0.21, 0.15)
	sky.sun_angle_max = 24.0
	sky.sun_curve = 0.12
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
	env.ssao_intensity = 2.2
	env.ssao_power = 1.4
	env.ssao_light_affect = 0.15
	env.glow_enabled = true
	env.glow_intensity = 0.3
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.3
	env.fog_enabled = true
	env.fog_light_color = Color(0.72, 0.70, 0.62)
	env.fog_light_energy = 0.55
	env.fog_density = 0.0014
	env.fog_sky_affect = 0.25
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.14
	env.adjustment_saturation = 1.06
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)


## Queue a copy, to be drawn with its like nearby.
func _scatter(mesh: Mesh, at: Transform3D, shadows := true, cell := 60.0) -> void:
	var key := [mesh, Vector2i(floori(at.origin.x / cell), floori(at.origin.z / cell)), shadows]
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


func _dam() -> void:
	var stained := MatLib.get_material(&"concrete").duplicate() as ShaderMaterial
	stained.set_shader_parameter(&"runs", 0.85)
	stained.set_shader_parameter(&"blotch", 0.5)
	stained.set_shader_parameter(&"splash", 0.2)
	var tint := Color(1.32, 1.31, 1.28)
	stained.set_shader_parameter(&"tint", Vector3(tint.r, tint.g, tint.b))
	TownKit.place(self, DamKit.part("dam", "wall"), M, stained)
	TownKit.place(self, DamKit.part("dam", "deck"), M)
	TownKit.place(self, DamKit.part("dam", "outlet"), M)
	for x: float in [-28.0, 28.0]:
		var at := Transform3D(Basis(), Vector3(x, Spillway.TOP + 0.05, DamGate.AXIS - 11.6))
		TownKit.place(self, DamKit.part("props", "gatehouse"), at)
	var lake := DamKit.shader("lake")
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(420, 220)
	var water := TownKit.place(self, sheet, Transform3D(Basis(), Vector3(0, Spillway.LAKE, DamGate.AXIS - 118.0)), lake)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var river := DamKit.shader("lake")
	river.set_shader_parameter(&"flow", 1.0)
	river.set_shader_parameter(&"deep", Color(0.03, 0.13, 0.13))
	river.set_shader_parameter(&"lit", Color(0.09, 0.24, 0.22))
	var run := PlaneMesh.new()
	run.size = Vector2(60, 300)
	TownKit.place(self, run, Transform3D(Basis(), Vector3(0, Spillway.RIVER, 138.0)), river).cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	for side: float in [-1.0, 1.0]:
		var s := DamGate.MID_LOW
		var p := line.point(s, side * 7.0)
		var out := line.right(s) * side
		var node := TownKit.place(
			self, DamKit.part("props", "bridge"), Transform3D(Basis(Vector3.UP.cross(out), Vector3.UP, out), p)
		)
		var body := TownKit.body(self, Car.LAYER_SCENERY)
		TownKit.add_shape(body, TownKit.box(Vector3(15.4, 3.0, 0.5)), node.transform.translated(Vector3.UP * 1.5))
		map.gate.washes_away(body, node)
		# Barrier turned away from the road at either end of the bridge.
		for end: float in [-1.0, 1.0]:
			var a := line.point(s + end * 11.6, side * 8.8)
			var b := line.point(s + end * 7.6, side * 6.95)
			var x := (b - a).normalized() * end * side
			var z := x.cross(Vector3.UP).normalized()
			if z.dot(out) > 0.0:
				x = -x
				z = -z
			var at := Transform3D(Basis(x * (a.distance_to(b) / 4.0), Vector3.UP, z), (a + b) * 0.5)
			var rail := TownKit.place(self, DamKit.part("props", "rail_a"), at)
			var guard := TownKit.body(self, Car.LAYER_SCENERY)
			TownKit.add_shape(
				guard,
				TownKit.box(Vector3(a.distance_to(b) + 0.1, 3.0, 0.4)),
				at.orthonormalized().translated(Vector3.UP * 1.5)
			)
			map.gate.washes_away(guard, rail)


## Parapet along the crest, steel barrier round both bends.
func _edges() -> void:
	var lap := line.length
	var walls := TownKit.body(self, Car.LAYER_SCENERY)
	for side: float in [-1.0, 1.0]:
		# [from, to, metres off the line, model, solid height]
		for run: Array in [
			[386.0, lap + 126.0, 7.4, "parapet_"], [126.0, 206.0, 7.1, "rail_"], [306.0, 386.0, 7.1, "rail_"]
		]:
			var n := int(round((run[1] - run[0]) / 4.0))
			var step: float = (run[1] - run[0]) / n
			for i in n:
				var s: float = run[0] + step * (i + 0.5)
				var a := line.point(s - step * 0.5, side * _set_back(s - step * 0.5, run[2]))
				var b := line.point(s + step * 0.5, side * _set_back(s + step * 0.5, run[2]))
				var along := (b - a) * side
				var x := along.normalized()
				# Models face the road along +Z.
				var z := x.cross(Vector3.UP).normalized()
				var inward := -line.right(s) * side
				if z.dot(inward) < 0.0:
					x = -x
					z = -z
				var mid := (a + b) * 0.5
				var at := Transform3D(Basis(x * (along.length() / 4.0), z.cross(x), z), mid)
				var mesh := DamKit.part("props", String(run[3]) + ["a", "b"][_rng.randi() % 2])
				var on := fposmod(s, lap)
				var claimed := false
				if run[3] == "parapet_" and on > 49.5 and on < DamGate.FAR.y:
					map.gate.claims_wall(TownKit.place(self, mesh, at), on)
					claimed = true
				elif run[3] == "rail_":
					var node := TownKit.place(self, mesh, at)
					claimed = map.pylon.claims_rail(node, on, side)
					if not claimed:
						node.queue_free()
				if not claimed:
					_scatter(mesh, at)
				if run[3] == "parapet_" and on > 49.5 and on < 62.5:
					continue
				TownKit.add_shape(
					walls,
					TownKit.box(Vector3(a.distance_to(b) + 0.1, 3.2, 0.4)),
					at.orthonormalized().translated(Vector3.UP * 1.5)
				)


## The barrier meets the parapet flush and its free ends turn away from the road, so that a
## car sliding along the edge never meets a square end.
func _set_back(s: float, off: float) -> float:
	if off > 7.2:
		return off
	var join := minf(absf(s - 126.0), absf(s - 386.0))
	var free := minf(absf(s - 206.0), absf(s - 306.0))
	return off + 0.3 * maxf(1.0 - join / 8.0, 0.0) + 1.5 * maxf(1.0 - free / 8.0, 0.0)


func _lamps() -> void:
	var lamp := TownKit.mesh("lamp", "lamp")
	for s: float in [390.0, 7.0, 40.0, 72.0, 104.0, 121.0]:
		var p := line.point(s, -7.95)
		var into := line.right(s)
		_scatter(lamp, Transform3D(Basis.looking_at(into), p))


## What the signs and drums stand on.
func _stands() -> void:
	for d in map.small_drops:
		if d.position.y < 1.0:
			continue
		var at := line.project(d.place())
		if d is ShopSign:
			var out := line.right(at.x)
			var foot := line.point(at.x, 10.2)
			foot.y = Spillway.TOP + 0.02
			_scatter(DamKit.part("props", "corbel"), Transform3D(Basis(Vector3.UP.cross(out), Vector3.UP, out), foot))
	for drop in map.small_drops:
		if drop is OilDrum:
			var s := line.project(drop.place()).x - 1.5
			var side := signf(line.project(drop.place()).y)
			var p := line.point(s, OilDrum.START_LATERAL * side)
			var along := line.tangent(s)
			for h in 3:
				_scatter(
					TownKit.mesh("street", "pallet"),
					Transform3D(Basis(along, Vector3.UP, line.right(s)), p + Vector3.UP * h * 0.15)
				)
			if drop.position.y > 1.0:
				var out := line.right(s) * side
				p.y = Spillway.TOP + 0.02
				_scatter(DamKit.part("props", "corbel"), Transform3D(Basis(Vector3.UP.cross(out), Vector3.UP, out), p))


func _plants() -> void:
	var spots: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://maps/spillway/scatter.json"))
	var kinds := {
		"tree": ["tree_a", "tree_b"],
		"shrub": ["shrub"],
		"grass": ["grass_a", "grass_b"],
		"reed": ["grass_a", "grass_b"]
	}
	for kind: String in spots:
		for e: Array in spots[kind]:
			var p := Vector3(e[1], e[2], e[3])
			var at := Transform3D(Basis(Vector3.UP, e[4]).scaled(Vector3.ONE * float(e[5])), p)
			if kind == "rock":
				_scatter(DamKit.part("props", "rock_%d" % int(e[0])), at)
				continue
			var mesh := TownKit.mesh("plants", kinds[kind][int(e[0]) % kinds[kind].size()])
			if kind in ["tree", "shrub"]:
				_scatter(mesh, at, true, 90.0)
			else:
				_scatter(mesh, at, false, 40.0)
	var far := PowerPylon.far_pylon()
	TownKit.place(self, DamKit.part("pylon", "tower"), far)
	TownKit.place(self, DamKit.part("pylon", "feet"), far)
