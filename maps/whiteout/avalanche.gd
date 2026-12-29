class_name Avalanche
extends FairPiece
## Piece A. The mountain lets go. Snow runs down through the trees, over the top straight
## and into the chalet inside the first hairpin. It sets into a hump, and the road goes on
## over the top of it, higher than before.

const HEIGHT := 4.7
## The road starts to climb at x = CLIMB on the top straight and is down again LENGTH later.
const CLIMB := 14.0
const LENGTH := 84.0
const RAMP := 29.0
const LETS_GO := 0.9
const SETTLED := 4.6
const FALL := 5.6
## Road raised by less than this lifts the cars on it; more buries them.
const BURIES := 0.9
const CELL := 1.1
const FROM := Vector2(2, -136)
const COLS := 82
const ROWS := 114
const CHALET := Vector3(50, 0, -25.5)

var s_from := 0.0
var s_to := 0.0

var _map: Whiteout
var _line: TrackLine
var _snow: ShaderMaterial
var _sheet: MeshInstance3D
var _strip: MeshInstance3D
var _banks: Node3D
var _solid: StaticBody3D
var _strip_solid: StaticBody3D
var _walls: StaticBody3D
var _chalet: MeshInstance3D
var _chalet_body: StaticBody3D
var _chalet_home := Transform3D.IDENTITY
var _wreck: Array = []
## [node, home, rest, when]
var _trees: Array = []
var _scars: Array = []
var _base := PackedFloat32Array()
var _noise := FastNoiseLite.new()
var _raised := false
var _puff_at := 0.0


func setup(map: Whiteout) -> void:
	_map = map
	_line = map.routes.main
	index = 0
	title = "Avalanche"
	fall_seconds = FALL
	_settle = 1.5
	s_from = _line.project(Vector3(CLIMB, 0, -42)).x
	s_to = s_from + LENGTH
	for p in _line.pts:
		_base.append(p.y)
	_noise.seed = 21
	_noise.frequency = 0.09
	_noise.fractal_octaves = 3
	var mid := _line.point(s_from + LENGTH * 0.42)
	badge_standing = mid + Vector3(0, 3.0, -11.0)
	badge_down = mid + Vector3(0, HEIGHT + 2.4, 0)
	_outline()
	# Over the brow the bend starts: no faster than the snow lets a car hold on.
	map.routes.add_stretch(s_from + 4.0, s_to - 4.0, 1).speed_max = 25.0
	_build_snow()
	_build_road()
	_build_chalet()
	_build_lumps()
	Bus.piece_impact.connect(_on_impact)
	Bus.piece_falling.connect(_on_falling)
	Bus.piece_cracked.connect(_on_cracked)


func _outline() -> void:
	var s := s_from + 5.0
	var back: Array[Vector2] = []
	while s < s_to - 4.0:
		var a := _line.point(s, -8.0)
		var b := _line.point(s, 7.5)
		landing_zone.append(Vector2(a.x, a.z))
		back.append(Vector2(b.x, b.z))
		s += 6.0
	back.reverse()
	landing_zone.append_array(back)
	path_zone = PackedVector2Array([Vector2(28, -80), Vector2(72, -80), Vector2(74, -56), Vector2(24, -56)])


## How much higher the road is at s once the snow has set.
func lift(s: float) -> float:
	var along := _line.delta(s_from, s)
	if along <= 0.0 or along >= LENGTH:
		return 0.0
	return HEIGHT * smoothstep(0.0, RAMP, along) * (1.0 - smoothstep(LENGTH - RAMP, LENGTH, along))


## Depth of settled snow at a point.
func depth(x: float, z: float) -> float:
	var middle := lerpf(47.0, 54.0, smoothstep(-50.0, -130.0, z)) + 2.5 * sin(z * 0.07)
	var half := lerpf(29.0, 17.0, smoothstep(-52.0, -126.0, z))
	var side := 1.0 - smoothstep(0.62, 1.0, absf(x - middle) / half)
	var crown := smoothstep(-128.0, -112.0, z)
	var toe := 1.0 - smoothstep(-26.0, -13.0, z + 4.0 * _noise.get_noise_2d(x * 1.5, 7.0))
	var rough := 1.0 + 0.55 * _noise.get_noise_2d(x, z) + 0.22 * _noise.get_noise_2d(x * 3.3, z * 3.3)
	var deep := lerpf(1.9, 5.4, smoothstep(-74.0, -54.0, z)) * side * crown * toe * rough
	var off := _map.ground.off_road(x, z)
	if off < 13.0:
		var at := _line.project(Vector3(x, 0, z))
		var on := lift(at.x)
		if on <= 0.0:
			return minf(deep, 0.0) if off < 7.0 else deep * smoothstep(7.0, 12.0, off)
		return lerpf(on, maxf(deep, on * 0.25), smoothstep(7.4, 13.0, off))
	return deep


## Seconds after release at which the front gets there.
func arrival(x: float, z: float) -> float:
	var run := clampf((z + 126.0) / 82.0, 0.0, 2.0)
	var lag := absf(x - 48.0) / 29.0
	return LETS_GO + 2.75 * pow(run, 0.72) + 0.42 * lag * lag + 0.12 * _noise.get_noise_2d(x * 2.0, z * 2.0)


func reaches(p: Vector3) -> float:
	return arrival(p.x, p.z) + 0.1 if depth(p.x, p.z) > 0.35 else INF


func _build_snow() -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var data := PackedVector2Array()
	var colours := PackedColorArray()
	var index := PackedInt32Array()
	for j in ROWS:
		for i in COLS:
			var x := FROM.x + i * CELL
			var z := FROM.y + j * CELL
			var d := depth(x, z)
			var ground := _map.ground.height(x, z)
			var off := _map.ground.off_road(x, z)
			points.append(Vector3(x, ground + d - (0.35 if d < 0.05 else 0.0), z))
			data.append(Vector2(d, arrival(x, z)))
			colours.append(Color(smoothstep(6.5, 9.5, off) * smoothstep(0.4, 1.6, d), 0, 0))
	for j in ROWS:
		for i in COLS:
			var k := j * COLS + i
			var dx := points[k + (1 if i < COLS - 1 else 0)].y - points[k - (1 if i > 0 else 0)].y
			var dz := points[k + (COLS if j < ROWS - 1 else 0)].y - points[k - (COLS if j > 0 else 0)].y
			normals.append(Vector3(-dx, 2.0 * CELL, -dz).normalized())
			if i == COLS - 1 or j == ROWS - 1:
				continue
			if maxf(maxf(data[k].x, data[k + 1].x), maxf(data[k + COLS].x, data[k + COLS + 1].x)) < 0.05:
				continue
			index.append_array([k, k + 1, k + COLS, k + 1, k + COLS + 1, k + COLS])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = points
	a[Mesh.ARRAY_NORMAL] = normals
	a[Mesh.ARRAY_TEX_UV2] = data
	a[Mesh.ARRAY_COLOR] = colours
	a[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	_snow = ShaderMaterial.new()
	_snow.shader = load("res://maps/whiteout/avalanche.gdshader")
	for map: Array in [["normal_tex", "snow_n"], ["data_tex", "snow_d"], ["grime_tex", "grime"]]:
		_snow.set_shader_parameter(map[0], load("res://assets/textures/%s.webp" % map[1]))
	_sheet = TownKit.place(self, mesh, Transform3D.IDENTITY, _snow)
	_sheet.extra_cull_margin = 8.0
	_solid = TownKit.body(self, Car.LAYER_GROUND)
	_solid.set_meta(&"rough", true)
	_solid.set_meta(&"slick", Whiteout.SNOW_SLICK)
	TownKit.add_shape(_solid, TownKit.trimesh(mesh))


## The new road, its banks and its walls: laid along the line while it is raised.
func _build_road() -> void:
	_raise(true)
	var strip := RoadBuilder.sweep(
		_line, PackedVector2Array(Whiteout.CROWN), s_from + 0.5, s_to - 0.5, 1.2, s_from + 0.5
	)
	_strip = TownKit.place(self, strip, Transform3D.IDENTITY, _map.piste())
	_strip_solid = TownKit.body(self, Car.LAYER_GROUND)
	_strip_solid.set_meta(&"slick", Whiteout.SNOW_SLICK)
	TownKit.add_shape(_strip_solid, TownKit.trimesh(strip))
	_walls = TownKit.body(self, Car.LAYER_SCENERY)
	_map.add_walls(_walls, s_from + 3.0, s_to - 3.0)
	_banks = Node3D.new()
	add_child(_banks)
	SnowDressing.lay_banks(_banks, _map, s_from + 5.0, s_to - 5.0, 77)
	_raise(false)


func _raise(up: bool) -> void:
	if up == _raised:
		return
	_raised = up
	if up and state == State.FALLING:
		_float_cars()
	var step := _line.length / _line.pts.size()
	var i := [-1]
	_line.follow(
		func(_p: Vector3) -> float:
			i[0] += 1
			return _base[i[0]] + (lift(i[0] * step) if up else 0.0)
	)


## Cars on the thin ends of the slide come up with the snow.
func _float_cars() -> void:
	for car: Car in get_tree().get_nodes_in_group(&"cars"):
		var up := lift(car.spot.s)
		if not car.out and up > 0.0 and car.spot.off_road < 3.0:
			car.global_position.y += up + 0.05


func _build_chalet() -> void:
	var at := CHALET
	at.y = _map.ground.height(at.x, at.z) - 0.1
	_chalet_home = Transform3D(Basis(Vector3.UP, PI + 0.12), at)
	_chalet = TownKit.place(self, SnowDressing.part("chalets", "chalet_a"), _chalet_home)
	_chalet_body = TownKit.body(self, Car.LAYER_SCENERY)
	_chalet_body.set_meta(&"fade", _chalet)
	TownKit.add_shape(_chalet_body, TownKit.box(Vector3(10.4, 6.0, 8.0)), _chalet_home.translated_local(Vector3.UP * 3.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 40
	for i in 46:
		var id: String = "roof" if i == 0 else ["log_a", "log_b", "log_c"][i % 3]
		var p := CHALET + Vector3(rng.randfn(-1.0, 7.5), 0, rng.randfn(1.5, 3.4))
		if i == 0:
			p = CHALET + Vector3(4.0, 0, 3.0)
		if _map.ground.off_road(p.x, p.z) < 9.5:
			p.z = CHALET.z + rng.randf_range(0.0, 5.0)
		p.y = _map.ground.height(p.x, p.z) + maxf(depth(p.x, p.z), 0.0) + rng.randf_range(0.0, 0.22)
		var turn := Basis.from_euler(Vector3(0, rng.randf() * TAU, rng.randfn(0.0, 0.32)))
		if i == 0:
			turn = Basis.from_euler(Vector3(0.45, 0.7, 0.25))
			p.y += 0.3
		var from := _chalet_home * Vector3(rng.randf_range(-4, 4), rng.randf_range(0.8, 4.5), rng.randf_range(-3, 3))
		var when := arrival(CHALET.x, CHALET.z) + rng.randf_range(0.05, 0.35)
		var m := TownKit.place(self, SnowDressing.part("wreckage", id), Transform3D(turn, p))
		_wreck.append([m, Transform3D(turn, p), from, when, rng.randf_range(0.6, 1.0)])


## Blocks that ride on the front and are left lying on top.
func _build_lumps() -> void:
	_tumble = ShaderMaterial.new()
	_tumble.shader = load("res://maps/whiteout/snow_tumble.gdshader")
	_tumble.set_shader_parameter(&"normal_tex", load("res://assets/textures/snow_n.webp"))
	_tumble.set_shader_parameter(&"data_tex", load("res://assets/textures/snow_d.webp"))
	_bits = Node3D.new()
	add_child(_bits)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var lists := {"clod_a": [], "clod_b": [], "clod_c": []}
	for i in 1500:
		var p := Vector3(rng.randf_range(18, 80), 0, rng.randf_range(-100, -10))
		if i % 3 == 0:
			p.z = rng.randf_range(-62, -10)
		var d := depth(p.x, p.z)
		var off := _map.ground.off_road(p.x, p.z)
		if d < 0.25 or (off < 8.4 and lift(_line.project(p).x) > 0.0) or off < 7.0:
			continue
		var id := "clod_a" if i % 7 == 0 else ("clod_b" if i % 7 < 4 else "clod_c")
		p.y = _map.ground.height(p.x, p.z) + d
		var t0 := arrival(p.x, p.z) - 0.25
		var from := p + Vector3(rng.randf_range(-3, 3), rng.randf_range(0.5, 2.5), rng.randf_range(-13, -6))
		from.y = _map.ground.height(from.x, from.z) + 1.0
		TownKit.add_bit(lists[id], rng, p, from, t0, rng.randf_range(0.6, 1.1), 0.72)
	for id: String in lists:
		var node := TownKit.scatter(SnowDressing.part("snow", id), lists[id], _bits, _tumble)
		if id != "clod_c":
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# What charges 1 and 2 shake loose: small slides that stop on the verge.
	for stage in 2:
		var scar := Node3D.new()
		add_child(scar)
		_scars.append(scar)
		var list := []
		for i in 130:
			var s := s_from + 18.0 + (30.0 if stage else 0.0) + rng.randf_range(-9, 9)
			var out := rng.randf()
			var p := _line.point(s, -8.2 - 9.0 * out * out)
			p.x += (out - 0.3) * 3.0
			p.y = _map.ground.height(p.x, p.z)
			TownKit.add_bit(list, rng, p, Vector3.INF, -1.0, 0.01, 0.5 + 0.7 * rng.randf())
		var still := _tumble.duplicate() as ShaderMaterial
		still.set_shader_parameter(&"clock", 1.0)
		TownKit.scatter(SnowDressing.part("snow", "clod_b"), list, scar, still)


## A tree in the way. The snow lays it flat and carries it a little.
func take_tree(mesh: Mesh, home: Transform3D) -> void:
	var p := home.origin
	var when := reaches(p)
	var pick := fposmod(p.x * 1.37 + p.z * 0.71, 1.0)
	var to := p + Vector3((pick - 0.5) * 7.0, 0, 7.0 + 13.0 * pick)
	var off := _map.ground.off_road(to.x, to.z)
	if off < 12.0:
		to.z = p.z + 2.0
	to.y = _map.ground.height(to.x, to.z) + maxf(depth(to.x, to.z), 0.0) + 0.35
	var lie := Basis(Vector3.UP, (pick - 0.5) * 3.4) * Basis(Vector3.RIGHT, 1.42 + 0.2 * pick)
	var rest := Transform3D(lie * home.basis, to)
	# Three in four go under for good.
	var stays := pick < 0.3 and _map.ground.off_road(to.x, to.z) > 13.0
	_trees.append([TownKit.place(self, mesh, home), home, rest, when, stays])


func _pose(t: float) -> void:
	_live = _live or (t > 0.0 and t < FALL)
	_sheet.visible = t > LETS_GO
	_snow.set_shader_parameter(&"clock", t)
	_bits.visible = t > 0.0
	_tumble.set_shader_parameter(&"clock", t)
	# Tyres have not touched the new road yet: it shows as the powder clears.
	var out := smoothstep(SETTLED - 0.7, SETTLED - 0.1, t)
	_strip.visible = out > 0.0
	_strip.position.y = -0.4 * (1.0 - out)
	_banks.visible = out > 0.0
	_banks.position.y = -0.8 * (1.0 - out)
	var hit := arrival(CHALET.x, CHALET.z)
	var k := clampf((t - hit) / 0.45, 0.0, 1.0)
	_chalet.visible = k < 1.0
	_chalet.transform = Transform3D(
		Basis(Vector3.RIGHT, 0.5 * k * k) * _chalet_home.basis, _chalet_home.origin + Vector3(0, -4.0 * k * k, 3.0 * k)
	)
	for w: Array in _wreck:
		var when: float = w[3]
		var rest: Transform3D = w[1]
		var u := clampf((t - when) / float(w[4]), 0.0, 1.0)
		w[0].visible = t > when
		var spin := Basis(Vector3(0.3, 0.2, 1.0).normalized(), (1.0 - u) * 5.0)
		w[0].transform = Transform3D(spin * rest.basis, TownKit.arc(w[2], rest.origin, u, w[4], 14.0))
	for tree: Array in _trees:
		var home: Transform3D = tree[1]
		var rest: Transform3D = tree[2]
		var u := clampf((t - float(tree[3])) / 0.9, 0.0, 1.0)
		var turn := home.basis.orthonormalized().get_rotation_quaternion().slerp(
			rest.basis.orthonormalized().get_rotation_quaternion(), smoothstep(0.0, 0.7, u)
		)
		var p := home.origin.lerp(rest.origin, u)
		if not tree[4]:
			p.y -= 3.5 * smoothstep(0.4, 1.0, u)
		tree[0].visible = u < 1.0 or tree[4]
		tree[0].transform = Transform3D(Basis(turn).scaled(home.basis.get_scale()), p)
	_firm(t >= SETTLED)
	_pose_knocked(t)


## From the moment the snow stops it can be driven on.
func _firm(on: bool) -> void:
	TownKit.enable(_solid, on)
	TownKit.enable(_strip_solid, on)
	TownKit.enable(_walls, on)
	TownKit.enable(_chalet_body, not on)
	_raise(on)


func _show_cracks(stage: int) -> void:
	for i in _scars.size():
		_scars[i].visible = stage > i
	_pose(0.0)


func _hazards(t: float) -> Array[Hazard]:
	var out: Array[Hazard] = []
	if t > SETTLED + 0.05:
		return out
	var s := s_from + 2.0
	while s < s_to:
		var p := _line.point(s)
		if lift(s) > BURIES and t > arrival(p.x, p.z) + 0.05:
			out.append(Hazard.new(Transform3D(Basis.looking_at(_line.tangent(s)), p + Vector3.UP * 2.0), Vector3(7.5, 3.5, 1.2)))
		s += 4.0
	return out


func impacts() -> Array:
	var road := _line.point(s_from + LENGTH * 0.45) + Vector3.UP * 0.5
	return [
		[LETS_GO + 0.5, Vector3(52, 18, -90), 0.35],
		[arrival(road.x, road.z), road, 1.0],
		[arrival(CHALET.x, CHALET.z) + 0.1, CHALET + Vector3.UP * SnowGround.slope(CHALET.z), 0.7],
	]


func _set_down(down: bool) -> void:
	_start_clock(down)
	_firm(down)


## Rolling powder over the front, away from the road once it has crossed.
func _physics_process(dt: float) -> void:
	super(dt)
	var roar := 0.0
	if state == State.FALLING and _t > LETS_GO:
		roar = smoothstep(LETS_GO, LETS_GO + 1.0, _t) * (1.0 - smoothstep(SETTLED - 0.6, FALL, _t))
		_puff_at -= dt
		if _puff_at <= 0.0 and _t < SETTLED - 0.6:
			_puff_at = 0.07
			var run := pow(clampf((_t - LETS_GO) / 2.75, 0.0, 1.6), 1.0 / 0.72)
			var z := -126.0 + 82.0 * run
			for i in 3:
				var x := 48.0 + 26.0 * sin(_t * 31.0 + i * 2.1)
				var at := Vector3(x, _map.ground.height(x, z) + 2.0, z)
				if _map.ground.off_road(x, z) > 8.0:
					_powder(at, 3.2, 9)
	Sfx.loop_on(_sheet, &"slide", roar * 0.9, 0.7)


func _powder(at: Vector3, size: float, amount: int) -> void:
	Fx.dust(get_parent(), at, size, Color(0.86, 0.90, 0.96, 0.5), amount)


func _on_cracked(piece: int, stage: int) -> void:
	if piece != index:
		return
	for i in 4:
		_powder(_line.point(s_from + 12.0 + (30.0 if stage > 1 else 0.0) + i * 5.0, -12.0) + Vector3.UP, 1.4, 8)


func _on_falling(piece: int) -> void:
	if piece == index:
		for i in 5:
			var x := 40.0 + 6.0 * i
			_powder(Vector3(x, _map.ground.height(x, -112.0) + 1.0, -112.0), 3.0, 8)


func _on_impact(piece: int, at: Vector3, strength: float) -> void:
	if piece != index or strength < 0.6:
		return
	if at.distance_to(CHALET) < 12.0:
		Sfx.play(&"timber_collapse", at, strength)
	for i in 7:
		var a := TAU * i / 7.0
		var p := at + Vector3(cos(a) * 14.0, 1.5, sin(a) * 9.0)
		if _map.ground.off_road(p.x, p.z) > 7.0:
			_powder(p, 2.6, 9)
