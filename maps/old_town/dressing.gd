extends Node3D
## Everything in Old Town that is not road, piece or drop: houses, plants, wrecks, litter,
## sun, sky and air. Positions are track terms (distance along, metres across), so the
## town follows the road if the plan changes.

const MODELS := "res://maps/old_town/models/%s.glb"
## Nothing tall and solid nearer the centre line than this.
const CLEAR := 12.9
const KERB_BACK := 9.9

## Each house: distance along the road, side (-1 infield, 1 outside), model, gap behind the
## clear verge, wall material ("" keeps the model's own).
const RING := [
	[30.0, -1, "house_a", 0.3, ""],
	[62.0, -1, "house_b", 0.3, ""],
	[304.0, -1, "house_i", 0.4, ""],
	[271.0, -1, "house_g", 0.4, "brick_dark"],
	[9.0, 1, "house_g", 3.4, ""],
	[27.0, 1, "house_f", 0.4, ""],
	[45.0, 1, "house_a", 0.3, "plaster_mint"],
	[63.5, 1, "house_g", 0.5, ""],
	[81.0, 1, "house_i", 0.3, "brick_red"],
	[99.0, 1, "house_f", 0.6, ""],
	[122.0, 1, "house_b", 6.5, "brick_red"],
	[158.0, 1, "house_c", 9.0, ""],
	[171.0, 1, "house_g", 5.0, "brick_cream"],
	[187.0, 1, "house_f", 3.4, "brick_red"],
	[203.0, 1, "house_e", 1.5, ""],
	[222.0, 1, "house_d", 0.8, "brick_cream"],
	[240.0, 1, "house_g", 0.6, "plaster_flaking"],
	[258.0, 1, "house_b", 0.5, ""],
	[275.0, 1, "house_h", 0.6, ""],
	[291.0, 1, "house_a", 0.5, ""],
	[308.0, 1, "house_c", 0.6, "plaster_ochre"],
	[325.0, 1, "house_f", 3.4, ""],
	[339.0, 1, "house_g", 5.0, "brick_red"],
	[352.0, 1, "house_i", 3.4, "brick_dark"],
	[367.0, 1, "house_f", 5.0, "plaster_flaking"],
]
const FAR_HOUSES := ["house_d", "house_e", "house_h", "house_i", "house_a", "house_d", "house_c", "house_h", "house_b"]
const FAR_WALLS := ["", "", "brick_red", "", "brick_cream", "plaster_flaking", "", "brick_dark", "plaster_ochre"]

## Heavy or plentiful parts, drawn a quarter of the town at a time.
const SPLIT := ["tree_a", "tree_b", "shrub", "fence", "barrel", "tyre", "pallet"]

var map: OldTown
var line: TrackLine

var _scenes := {}
var _meshes := {}
## Mesh name to transforms, turned into one MultiMesh each at the end.
var _many := {}
## Footprints already taken, as [centre, radius].
var _taken: Array = []
var _rng := RandomNumberGenerator.new()


func build(for_map: GameMap) -> void:
	map = for_map as OldTown
	line = map.routes.main
	_rng.seed = 7
	var road := MatLib.get_material(&"asphalt") as ShaderMaterial
	if road:
		road.set_shader_parameter(&"lap", line.length)
	_light()
	_houses()
	_edge(false)
	_edge(true)
	map.ball.finish()
	_lamps()
	_plants()
	_wrecks()
	_litter()
	_flush()


func _light() -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	# Low, from the south-west: over the drivers' shoulders on the main straight.
	sun.look_at_from_position(Vector3.ZERO, Vector3(0.70, -0.60, -0.50))
	sun.light_color = Color(1.0, 0.84, 0.64)
	sun.light_energy = 3.3
	sun.light_angular_distance = 0.6
	sun.shadow_enabled = true
	sun.shadow_blur = 1.2
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	# The lens is never closer than 17 m, so two splits cover what four would.
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 230.0
	sun.directional_shadow_split_1 = 0.25
	sun.directional_shadow_fade_start = 0.85
	sun.directional_shadow_blend_splits = true
	add_child(sun)

	var env := Environment.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color(0.34, 0.46, 0.64)
	sky.sky_horizon_color = Color(0.80, 0.78, 0.74)
	sky.sky_curve = 0.18
	sky.ground_horizon_color = Color(0.72, 0.64, 0.53)
	sky.ground_bottom_color = Color(0.34, 0.29, 0.24)
	sky.sun_angle_max = 22.0
	sky.sun_curve = 0.12
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.8
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.0
	env.ssao_enabled = true
	env.ssao_radius = 1.6
	env.ssao_intensity = 2.4
	env.ssao_power = 1.4
	env.ssao_light_affect = 0.12
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.3
	env.fog_enabled = true
	env.fog_light_color = Color(0.80, 0.72, 0.60)
	env.fog_light_energy = 0.75
	env.fog_density = 0.0016
	env.fog_sun_scatter = 0.12
	env.fog_sky_affect = 0.3
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.1
	env.adjustment_saturation = 1.05
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)


# Models


func _node(file: String, part: String) -> MeshInstance3D:
	if not _scenes.has(file):
		var root := (load(MODELS % file) as PackedScene).instantiate()
		_scenes[file] = root
		for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			for i in m.mesh.get_surface_count():
				var id := StringName(m.mesh.surface_get_material(i).resource_name)
				m.mesh.surface_set_material(i, MatLib.get_material(id))
			_meshes[String(m.name)] = m
	return _meshes[part]


func _exit_tree() -> void:
	for root: Node in _scenes.values():
		root.free()
	_scenes.clear()


func _place(file: String, part: String, at: Transform3D, parent: Node3D = self) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = _node(file, part).mesh
	parent.add_child(m)
	m.transform = at
	return m


## Queue a copy to be drawn with all the others of its kind.
func _scatter(file: String, part: String, at: Transform3D) -> void:
	_node(file, part)
	# Split across the town so most of it is culled.
	var key := part
	if part.begins_with("grass") or file == "chimney_bits" or part in SPLIT:
		key += "|%d%d" % [int(at.origin.x > -20.0), int(at.origin.z > 4.0)]
	if not _many.has(key):
		_many[key] = []
	_many[key].append(at)


func _flush() -> void:
	for key: String in _many:
		var list: Array = _many[key]
		var part := key.get_slice("|", 0)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = (_meshes[part] as MeshInstance3D).mesh
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var node := MultiMeshInstance3D.new()
		node.name = key.replace("|", "_")
		node.multimesh = mm
		if part.begins_with("grass") or part in ["manhole", "drain", "tyre", "pallet", "brick", "half"]:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	_many.clear()


## On the ground beside the road, front (+Z of the model) turned to the road.
func _beside(s: float, lateral: float, turn := 0.0) -> Transform3D:
	var p := line.point(s, lateral)
	p.y = 0.0
	var out := line.right(s) * signf(lateral)
	out.y = 0.0
	return Transform3D(Basis.looking_at(out.normalized()).rotated(Vector3.UP, turn), p)


func _solid(node: Node3D, at: Transform3D, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Car.LAYER_SCENERY
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position.y = size.y * 0.5
	body.add_child(shape)
	body.set_meta(&"fade", node)
	node.get_parent().add_child(body)
	body.transform = at


## Metres from the centre line to the nearest corner or edge point of a footprint.
func _nearest(at: Transform3D, size: Vector3) -> float:
	var best := INF
	for k in 24:
		var a := k / 24.0 * 4.0
		var side := int(a)
		var t := a - side - 0.5
		var p := [Vector3(t, 0, 0.5), Vector3(0.5, 0, t), Vector3(t, 0, -0.5), Vector3(-0.5, 0, t)][side] as Vector3
		var w := at * (p * size)
		best = minf(best, absf(line.project(w).y))
	return best


# Town


func _house(model: String, at: Transform3D, wall: String, parent: Node3D = self) -> MeshInstance3D:
	var m := _place(model, model, at, parent)
	m.name = "%s_%d" % [model, _taken.size()]
	m.set_surface_override_material(0, _wall_swap(model, wall))
	var box := m.mesh.get_aabb()
	var size := _footprint(model.trim_suffix("_far"))
	size.y = box.end.y - 1.5
	_solid(m, at, size)
	_taken.append([at.origin, Vector2(size.x, size.z).length() * 0.5])
	return m


func _footprint(model: String) -> Vector3:
	return {
		"house_a": Vector3(13, 0, 13),
		"house_b": Vector3(12, 0, 12),
		"house_c": Vector3(12.5, 0, 13),
		"house_d": Vector3(14, 0, 13),
		"house_e": Vector3(16, 0, 12),
		"house_f": Vector3(15, 0, 12),
		"house_g": Vector3(14, 0, 12),
		"house_h": Vector3(11.5, 0, 12),
		"house_i": Vector3(13, 0, 12)
	}[model]


func _roadside(entry: Array, parent: Node3D = self) -> Node3D:
	var model: String = entry[2]
	var size := _footprint(model)
	var lateral: float = CLEAR + entry[3] + size.z * 0.5
	var at := _beside(entry[0], lateral * entry[1])
	for i in 20:  # bends bring corners closer
		if _nearest(at, size) >= CLEAR:
			break
		lateral += 0.4
		at = _beside(entry[0], lateral * entry[1])
	return _house(model, at, entry[4], parent)


func _houses() -> void:
	for entry: Array in RING:
		_roadside(entry)
	# The wrecking ball brings the corner house and the ground it falls on.
	_taken.append([map.ball.footprint().origin, 9.0])
	_rows_behind()


## Streets behind the ring, on a loose grid.
func _rows_behind() -> void:
	var k := 0
	var blocks := {}
	for row in range(-7, 8):
		for col in range(-10, 9):
			var at := Vector3(
				-20 + col * 21.0 + _rng.randf_range(-2.5, 2.5), 0, 4 + row * 21.5 + _rng.randf_range(-2, 2)
			)
			var where := line.project(at)
			if where.y < 0.0 or absf(where.y) > 125.0:
				continue
			var model: String = FAR_HOUSES[k % FAR_HOUSES.size()]
			var reach := 9.6
			if where.y < 26.0 or _is_taken(at, reach):
				continue
			var spot := _beside(where.x, where.y)
			var angle := snappedf(spot.basis.get_euler().y, PI * 0.5) + _rng.randf_range(-0.06, 0.06)
			var spin := Transform3D(Basis(Vector3.UP, angle), at)
			var wall: String = FAR_WALLS[(k * 5 + row) % FAR_WALLS.size()]
			k += 1
			if where.y < 46.0:  # may come between lens and cars, so it must be able to fade
				_house(model + "_far", spin, wall)
				continue
			_taken.append([at, 9.0])
			var block := [int(floor(at.x / 62.0)), int(floor(at.z / 62.0)), where.y > 62.0]
			if not blocks.has(block):
				blocks[block] = []
			blocks[block].append([_node(model + "_far", model + "_far").mesh, spin, _wall_swap(model + "_far", wall)])
	for block: Array in blocks:
		var m := TownKit.place(self, TownKit.merge(blocks[block]), Transform3D.IDENTITY)
		if block[2]:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The material that recolours a house's walls, or null to leave them.
func _wall_swap(model: String, wall: String) -> Material:
	var id := _node(model, model).mesh.surface_get_material(0).resource_name
	return (
		MatLib.get_material(StringName(wall))
		if wall and (id.begins_with("brick") or id.begins_with("plaster"))
		else null
	)


## Nothing may stand on the shortcut, even before it opens.
func _on_shortcut(at: Vector3, reach: float) -> bool:
	return map.ball.off_lane(at) < reach


func _is_taken(at: Vector3, reach: float) -> bool:
	return _taken.any(func(t: Array) -> bool: return at.distance_to(t[0]) < t[1] + reach)


## The town's edges: concrete barriers round the bends, hoardings between houses on the
## straights. Each is one unbroken wall to a car, so whoever runs wide slides along it
## instead of getting lost between the houses. The wrecking ball gets the panels that
## close its shortcut.
func _edge(inner: bool) -> void:
	var body := TownKit.body(self, Car.LAYER_SCENERY)
	var s := 0.0
	while s < line.length - 1.0:
		var bend := s < 18.0 or s > 316.0 or (s > 111.0 and s < 193.0)
		var lateral := -13.4 if inner else _outer_edge(s)
		var from := line.point(s, lateral)
		# Step so the panels meet on the outside of the curve.
		var next := s + 0.5
		var span := 2.98 if bend else 3.95
		while line.point(next, lateral).distance_to(from) < span:
			next += 0.05
		var to := line.point(next, lateral if inner else _outer_edge(next))
		var mid := (from + to) * 0.5
		mid.y = 0.0
		var out := (to - from).cross(Vector3.UP).normalized() * (-1.0 if inner else 1.0)
		var at := Transform3D(Basis.looking_at(out), mid)
		var part := "barrier" if bend else "fence"
		var hidden := _is_taken(mid, -1.2)
		# Taller than it looks: a car thrown off the chimney ramp must not clear it.
		var size := Vector3(span + 0.5, 3.2, 0.5)
		if inner and map.ball.claim_gate(null if hidden else _node("street", part).mesh, at, size):
			s = next
			continue
		TownKit.add_shape(body, TownKit.box(size), at.translated(Vector3.UP * 1.6))
		if not hidden:
			if bend:
				at = at.rotated_local(Vector3.UP, _rng.randf_range(-0.03, 0.03))
			_scatter("street", part, at)
		s = next


## Wider in the bends, easing in and out so there is no corner to catch on.
func _outer_edge(s: float) -> float:
	var west := maxf(1.0 - smoothstep(4.0, 24.0, s), smoothstep(310.0, 330.0, s))
	var east := smoothstep(105.0, 125.0, s) * (1.0 - smoothstep(180.0, 200.0, s))
	return 14.1 + 1.7 * maxf(west, east)


func _lamps() -> void:
	var k := 0
	var s := 6.0
	while s < line.length - 10.0:
		var side := -1.0 if k % 2 == 0 else 1.0
		# Not under the chimney, and the gas main owns the one beside its crater.
		if not (side > 0.0 and s > 112.0 and s < 132.0) and absf(s - GasMain.LAMP_S) > 1.0:
			var at := _beside(s, 10.45 * side)
			if not _on_shortcut(at.origin, 4.9):
				_scatter("lamp", "lamp", at)
		s += 19.5
		k += 1


func _tree(part: String, at: Vector3, size: float) -> void:
	var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * size)
	_scatter("plants", part, Transform3D(b, at))


func _plants() -> void:
	for spot: Array in [
		[16.0, -13.5],
		[46.0, -14.0],
		[79.5, -13.0],
		[112.5, -14.5],
		[257.0, -14.5],
		[287.0, -13.5],
		[318.0, -14.0],
		[352.0, -15.0],
		[150.0, -14.5],
		[186.0, -14.0],
		[200.0, -15.0],
		[225.0, -16.0],
		[36.0, 13.2],
		[72.5, 13.0],
		[90.0, 13.4],
		[109.0, 13.6],
		[136.0, 14.0],
		[179.0, 14.5],
		[195.0, 14.0],
		[213.0, 13.4],
		[231.0, 13.0],
		[249.0, 13.6],
		[283.0, 13.4],
		[300.0, 13.2],
		[333.0, 14.5],
		[360.0, 14.0]
	]:
		# Behind the hoardings, so no crown hangs between the lens and the road.
		var lat: float = spot[1]
		var p := line.point(spot[0], minf(lat, -16.4) if lat < 0.0 else maxf(lat, 17.2))
		if _on_shortcut(p, 7.5):
			continue
		_tree("tree_a" if _rng.randf() < 0.55 else "tree_b", Vector3(p.x, 0, p.z), _rng.randf_range(0.8, 1.05))
	# Waste ground: tufts gather along edges and walls, a few stand in the open.
	for i in 2600:
		var s := _rng.randf() * line.length
		var side := -1.0 if _rng.randf() < 0.42 else 1.0
		var out := _rng.randf()
		var lat := 10.0 + (out * out * 34.0 if side > 0.0 else out * 16.0)
		var p := line.point(s, lat * side)
		p.y = -0.04
		if _is_taken(p, -3.2) or absf(line.project(p).y) < 9.95 or _on_shortcut(p, 5.0):
			continue
		if _clump(p) < 0.5 and _rng.randf() < 0.85:
			continue
		var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.8, 1.75))
		_scatter("plants", "grass_a" if _rng.randf() < 0.65 else "grass_b", Transform3D(b, p))
	for i in 150:
		var p := line.point(
			_rng.randf() * line.length, _rng.randf_range(13.0, 40.0) * (-0.5 if _rng.randf() < 0.3 else 1.0)
		)
		p.y = -0.05
		if absf(line.project(p).y) > 12.0 and not _is_taken(p, -2.0) and _clump(p) > 0.45 and not _on_shortcut(p, 6.0):
			_tree("shrub", p, _rng.randf_range(0.6, 1.2))


## Slow patchiness, 0 to 1.
func _clump(p: Vector3) -> float:
	return 0.5 + 0.25 * (sin(p.x * 0.31 + p.z * 0.17) + sin(p.z * 0.37 - p.x * 0.11 + 1.7))


func _wrecks() -> void:
	var body := TownKit.body(self, Car.LAYER_SCENERY)
	var yards := {}
	for w: Array in [
		[344.0, -16.6, "saloon", 1.2],
		[14.0, -17.5, "pickup", 0.5],
		[127.0, -16.8, "saloon_b", 1.75],
		[215.0, -17.0, "saloon", 1.6],
		[158.0, -17.0, "pickup", 0.7],
		[166.0, -20.5, "saloon", 1.9],
		[173.0, -16.4, "saloon_b", 2.6],
		[137.0, 19.0, "saloon", 1.2],
		[180.0, 19.5, "pickup", 1.1],
		[332.5, 19.5, "saloon_b", 2.4],
		[359.5, 19.5, "saloon", 0.6]
	]:
		var at := _beside(w[0], w[1], w[3])
		at.origin.y = -0.03
		var corner := [at.origin.x > -20.0, at.origin.z > 4.0]
		if not yards.has(corner):
			yards[corner] = []
		yards[corner].append([_node("wrecks", w[2]).mesh, at])
		TownKit.add_shape(body, TownKit.box(Vector3(1.8, 1.4, 4.4)), at.translated(Vector3.UP * 0.7))
		_taken.append([at.origin, 2.4])
	for corner: Array in yards:
		TownKit.place(self, TownKit.merge(yards[corner]), Transform3D.IDENTITY)


func _litter() -> void:
	for d: Array in [
		[51.0, -16.0, "dumpster", 0.1],
		[53.6, 14.6, "dumpster", 0.2],
		[90.0, 15.8, "dumpster", -0.2],
		[231.0, 15.4, "dumpster", 0.1],
		[283.0, 15.6, "dumpster", 3.0]
	]:
		var at := _beside(d[0], d[1], d[3])
		_scatter("street", d[2], at)
	for s: float in [22.0, 88.0, 140.0, 232.0, 318.0]:
		var at := _beside(s, 1.6 if int(s) % 4 == 0 else -2.3, s)
		at.origin.y = 0.066
		_scatter("street", "manhole", at)
	var s := 9.0
	while s < line.length:
		for side: float in [-1.0, 1.0]:
			var at := _beside(s + side * 4.0, 5.3 * side)
			at.origin.y = 0.012
			_scatter("street", "drain", at)
		s += 31.0
	for spot: Vector2 in [Vector2(40, -9.4), Vector2(118, -10.4), Vector2(205, 10.3), Vector2(290, -10.3)]:
		_scatter("street", "hydrant", _beside(spot.x, spot.y + signf(spot.y) * 0.4))
	# A breaker's yard fills the ground inside the east bend, clear of the chimney's fall.
	for d: Array in [
		["dumpster", 39.4, -2.6, 0.4],
		["dumpster", 28.4, -9.8, 0.7],
		["crate", 34.0, -2.0, 0.2],
		["crate", 35.2, -2.4, 1.0],
		["pallet", 39.0, 0.5, 0.3],
		["pallet", 33.2, 2.6, 1.3]
	]:
		_scatter("street", d[0], Transform3D(Basis(Vector3.UP, d[3]), Vector3(d[1], 0, d[2])))
	for k in 2:
		_scatter(
			"street",
			"fence",
			Transform3D(Basis(Vector3.UP, 0.32), Vector3(23.0, 0, -6.5) + Vector3(cos(0.32), 0, -sin(0.32)) * k * 4.0)
		)
	for k in 14:
		var p := Vector3(36.5 + _rng.randfn(0.0, 1.3), 0, -0.5 + _rng.randfn(0.0, 1.1))
		_scatter("street", "tyre", Transform3D(Basis(Vector3.UP, k * 1.0), p + Vector3.UP * 0.2 * (k % 3)))
	# Yards: barrels, tyres, pallets and crates in heaps.
	for spot: Vector2 in [
		Vector2(47, -19),
		Vector2(79, -20),
		Vector2(80, -30),
		Vector2(20, -24),
		Vector2(288, -20),
		Vector2(255, -18),
		Vector2(36, 24),
		Vector2(108, 21),
		Vector2(140, 20),
		Vector2(180, 20),
		Vector2(213, 20),
		Vector2(334, 22),
		Vector2(356, 26)
	]:
		var mid := line.point(spot.x, spot.y)
		mid.y = 0.0
		if absf(line.project(mid).y) < 13.0 or _on_shortcut(mid, 8.0):
			continue
		for i in _rng.randi_range(4, 8):
			var p := mid + Vector3(_rng.randf_range(-2.4, 2.4), 0, _rng.randf_range(-2.4, 2.4))
			var turn := Basis(Vector3.UP, _rng.randf() * TAU)
			match _rng.randi_range(0, 4):
				0:
					_scatter("street", "barrel", Transform3D(turn, p + Vector3.UP * 0.44))
				1:
					for h in _rng.randi_range(1, 4):
						_scatter(
							"street", "tyre", Transform3D(turn, p + Vector3(_rng.randf() * 0.08, h * 0.2 - 0.2, 0))
						)
				2:
					for h in _rng.randi_range(1, 4):
						_scatter(
							"street",
							"pallet",
							Transform3D(turn.rotated(Vector3.UP, h * 0.06), p + Vector3.UP * (h * 0.15 - 0.15))
						)
				3:
					_scatter("street", "crate", Transform3D(turn, p))
				4:
					_scatter(
						"street", "barrel", Transform3D(turn * Basis(Vector3.RIGHT, PI * 0.5), p + Vector3.UP * 0.29)
					)
	# The drums that can be dropped wait on pallets with a few others.
	for spot: Vector2 in [Vector2(82.5, -10.9), Vector2(168.5, 10.9), Vector2(328.5, -10.9)]:
		var at := _beside(spot.x, spot.y)
		for h in 3:
			_scatter("street", "pallet", at.translated(Vector3.UP * (h * 0.15)))
		for q: Vector2 in [Vector2(-1.2, -0.7), Vector2(1.3, -0.4), Vector2(-0.8, -1.3)]:
			_scatter("street", "barrel", at.translated_local(Vector3(q.x, 0.44, q.y)))
	# Loose bricks: thick at the foot of walls, thin everywhere.
	for i in 1500:
		var p := line.point(
			_rng.randf() * line.length, _rng.randf_range(10.2, 30.0) * (-0.6 if _rng.randf() < 0.4 else 1.0)
		)
		if absf(line.project(p).y) < 10.0 or _is_taken(p, -3.0) or _on_shortcut(p, 4.0):
			continue
		if not _is_taken(p, 1.2) and _rng.randf() < 0.6:
			continue
		p.y = 0.0
		var b := Basis.from_euler(Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf() * TAU, _rng.randf_range(-0.3, 0.3)))
		var part: String = ["brick", "half", "half", "brick", "lump_0"][_rng.randi_range(0, 4)]
		_scatter("chimney_bits", part, Transform3D(b.scaled(Vector3.ONE * _rng.randf_range(0.8, 1.2)), p))
