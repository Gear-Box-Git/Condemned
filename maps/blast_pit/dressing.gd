class_name PitDressing
extends Node3D
## Light, plants, litter and site gear round Blast Pit. Nothing here changes the route.

var map: BlastPit
var line: TrackLine

var _many := {}
var _posts_at := PackedVector2Array()


func build(for_map: BlastPit) -> void:
	map = for_map
	line = map.routes.main
	_light()
	_strew()
	_posts()
	_tape()
	_gear()
	_flush()


static func yard(id: String) -> Mesh:
	return TownKit.mesh(BlastPit.MODELS % "yard", id)


## Queue one of many. Four batches a kind, so those out of view cost nothing.
func _scatter(mesh: Mesh, at: Transform3D, shadows := true) -> void:
	var quarter := int(at.origin.x > 0.0) * 2 + int(at.origin.z > -5.0)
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


## The first piece to flatten something light here: [piece, seconds], or empty.
func _victim(p: Vector3) -> Array:
	for piece: FairPiece in map.pieces:
		var when := piece.reaches(p)
		if when < INF:
			return [piece, when]
	return []


func _strew() -> void:
	var text := FileAccess.get_file_as_string("res://maps/blast_pit/scatter.json")
	var plan: Dictionary = JSON.parse_string(text)
	var solid := TownKit.body(self, Car.LAYER_SCENERY)
	for r: Array in plan["rocks"]:
		var size: float = r[5]
		var at := Transform3D(Basis(Vector3.UP, r[4]).scaled(Vector3.ONE * size), Vector3(r[1], r[2], r[3]))
		_scatter(Landslide.part_of("rock_%d" % int(r[0])), at, size > 0.3)
		if size > 0.7 and r[2] < 9.0:
			var ball := SphereShape3D.new()
			ball.radius = size * 0.8
			TownKit.add_shape(solid, ball, Transform3D(Basis(), at.origin))
	for g: Array in plan["grass"]:
		var at := Transform3D(Basis(Vector3.UP, g[4]).scaled(Vector3.ONE * float(g[5])), Vector3(g[1], g[2], g[3]))
		var kind := "shrub" if g[0] > 0.5 else ("grass_a" if fposmod(g[4], 1.0) < 0.6 else "grass_b")
		_scatter(TownKit.mesh("plants", kind), at, false)
	for p: Array in plan["posts"]:
		_posts_at.append(Vector2(p[0], p[1]))


func _posts() -> void:
	var post := yard("marker")
	for p in _posts_at:
		var at := line.point(p.x, 7.55 * p.y)
		at.y += 0.35 if p.y > 0.0 and at.y > 2.0 else 0.0
		var lean := Basis.from_euler(Vector3(sin(p.x * 3.1) * 0.07, p.x, cos(p.x * 1.7) * 0.07))
		var hit := _victim(at)
		var buried := p.x > Landslide.FROM_S and p.x < Landslide.TO_S
		if hit.is_empty() and buried:
			hit = [map.slide, 1.7]
		if hit.is_empty():
			_scatter(post, Transform3D(lean, at))
		else:
			(hit[0] as FairPiece).knock_down(TownKit.place(self, post, Transform3D(lean, at)), hit[1])


## Warning tape along the lip under the loose rock.
func _tape() -> void:
	var stake := yard("stake")
	var tape := yard("tape")
	var last := Vector3.INF
	var s := 35.0
	while s <= 78.0:
		var at := line.point(s, -11.7)
		at.y = Landslide.BENCH + 0.1
		map.slide.knock_down(TownKit.place(self, stake, Transform3D(Basis(Vector3.UP, s), at)), 0.7)
		if last != Vector3.INF:
			var way := at - last
			var turn := Basis(way.normalized(), Vector3.UP, way.normalized().cross(Vector3.UP))
			var node := TownKit.place(self, tape, Transform3D(turn.scaled_local(Vector3(way.length(), 1, 1)), last))
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			map.slide.knock_down(node, 0.75)
		last = at
		s += 4.3


func _put(id: String, at: Vector3, turn: float, solid := Vector3.ZERO) -> void:
	var x := Transform3D(Basis(Vector3.UP, turn), at)
	var node := TownKit.place(self, yard(id), x)
	if solid != Vector3.ZERO:
		var body := TownKit.body(self, Car.LAYER_SCENERY)
		body.set_meta(&"fade", node)
		TownKit.add_shape(body, TownKit.box(solid), x.translated(Vector3.UP * solid.y * 0.5))


func _gear() -> void:
	# The yard, tucked under the climb.
	_put("cabin", Vector3(-49, 0, -8), 1.15, Vector3(6.2, 3.4, 2.8))
	_put("lamp_tower", Vector3(-44, 0, 1), 0.7, Vector3(1.8, 3.0, 2.6))
	_put("big_tyres", Vector3(-41, 0, -9), 0.4, Vector3(4.6, 2.4, 3.6))
	_put("explosives", Vector3(-46.5, 0, -2.4), 0.9)
	_put("lamp_tower", Vector3(22, 0, 6), 2.4, Vector3(1.8, 3.0, 2.6))
	for p: Vector2 in [Vector2(-43, -4), Vector2(-44.2, -4.6), Vector2(-42.4, -5.4)]:
		_put("cone", Vector3(p.x, 0, p.y), p.x)
	var drum := TownKit.mesh(BlastPit.MODELS % "drops", "drum")
	for p: Vector2 in [Vector2(-52, -3), Vector2(-52.8, -2.4), Vector2(-52.2, -1.9), Vector2(24.6, 7.4)]:
		_scatter(drum, Transform3D(Basis(Vector3.UP, p.x), Vector3(p.x, 0.44, p.y)))
	# On the bench beside the loose rock: the rig that drilled it, and the rest of the charges.
	var rig := line.point(88.0, -17.0)
	_put("drill", Vector3(rig.x, Landslide.BENCH, rig.z), -1.2)
	var store := line.point(82.0, -14.0)
	_put("explosives", Vector3(store.x, Landslide.BENCH, store.z), 0.5)
	_put("lamp_tower", Vector3(rig.x + 7.0, Landslide.BENCH, rig.z - 4.0), 0.4)
	# Another truck, parked out of reach above the climb.
	var spare := Node3D.new()
	add_child(spare)
	spare.transform = Transform3D(Basis(Vector3.UP, 0.5), Vector3(-104, 10.0, 6))
	for id: String in ["chassis", "tub"]:
		TownKit.place(spare, DumpTruck.part_of(id), Transform3D.IDENTITY)
	for a: Array in DumpTruck.AXLES:
		TownKit.place(spare, DumpTruck.part_of("wheel"), Transform3D(Basis(), a[0]))


func _light() -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	# Late afternoon from the south-west, so the ledge and the climb are lit and each face
	# throws its shade on the bench below.
	sun.look_at_from_position(Vector3.ZERO, Vector3(0.56, -0.62, -0.55))
	sun.light_color = Color(1.0, 0.86, 0.68)
	sun.light_energy = 2.9
	sun.light_angular_distance = 0.6
	sun.shadow_enabled = true
	sun.shadow_blur = 1.2
	sun.shadow_bias = 0.05
	sun.shadow_normal_bias = 1.4
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 230.0
	sun.directional_shadow_split_1 = 0.27
	sun.directional_shadow_fade_start = 0.85
	sun.directional_shadow_blend_splits = true
	add_child(sun)
	var env := Environment.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color(0.36, 0.48, 0.66)
	sky.sky_horizon_color = Color(0.84, 0.79, 0.71)
	sky.sky_curve = 0.16
	sky.ground_horizon_color = Color(0.78, 0.66, 0.52)
	sky.ground_bottom_color = Color(0.42, 0.33, 0.25)
	sky.sun_angle_max = 22.0
	sky.sun_curve = 0.12
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.75
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 0.95
	env.ssao_enabled = true
	env.ssao_radius = 1.8
	env.ssao_intensity = 2.4
	env.ssao_power = 1.4
	env.ssao_light_affect = 0.12
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.3
	env.fog_enabled = true
	env.fog_light_color = Color(0.80, 0.69, 0.56)
	env.fog_light_energy = 0.7
	env.fog_density = 0.0011
	env.fog_sun_scatter = 0.12
	env.fog_sky_affect = 0.2
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.04
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
