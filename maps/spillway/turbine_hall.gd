class_name TurbineHall
extends FairPiece
## Piece C. The turbine hall blows up. Two pieces of its roof come down on the downhill
## road, one on each side, and what is left of it burns at the foot of the slope.

const AT := Vector3(46.0, -0.1, -2.0)
const BLOWS := 0.55
const FALL := 3.8
## In the road: model, distance, across, turn, tilt, height, seconds in the air.
const IN_ROAD := [
	["roof_a", 168.0, 2.75, 1.45, 0.10, 0.72, 1.9],
	["roof_b", 193.0, -2.75, 1.7, -0.12, 0.74, 2.3],
]
const KEEP_LEFT := Vector3(163.0, 173.0, -0.75)
const KEEP_RIGHT := Vector3(188.0, 198.0, 0.75)
## Landing beside it: model, place, turn, tilt.
const BESIDE := [
	["roof_c", Vector3(57.0, 0.35, 10.5), 0.7, 0.35, 1.3],
	["casing", Vector3(63.5, 1.1, 7.5), 0.3, 1.35, 1.6],
	["cowl", Vector3(33.0, 0.5, 12.0), 0.0, 1.9, 1.2],
	["beam", Vector3(42.0, 1.5, 5.5), 0.6, 0.5, 1.0],
	["beam", Vector3(51.5, 1.7, 1.5), 2.0, -0.6, 1.0],
	["beam", Vector3(48.0, 1.2, -5.0), 1.1, 0.45, 0.9],
]
const FIRES := [
	[Vector3(-4.5, 0.3, 0.5), Vector2(3.6, 5.4)],
	[Vector3(1.0, 0.4, -1.5), Vector2(4.2, 6.6)],
	[Vector3(5.6, 0.3, 1.6), Vector2(3.0, 4.2)],
	[Vector3(-1.6, 0.2, 3.6), Vector2(2.2, 3.0)],
]

var _line: TrackLine
var _whole: MeshInstance3D
var _ruin: Node3D
var _flying: Array = []
var _flames: Array[MeshInstance3D] = []
var _glow: OmniLight3D
var _smoke: GPUParticles3D
var _wisps: Array[GPUParticles3D] = []
var _standing_body: StaticBody3D
var _down_body: StaticBody3D


func setup(map: GameMap) -> void:
	index = 2
	title = "Turbine hall"
	fall_seconds = FALL
	_line = map.routes.main
	badge_standing = AT + Vector3(0, 9.6, 6.5)
	badge_down = AT + Vector3(2.0, 6.0, 5.0)
	for p: Vector2 in [
		Vector2(163, 6.6),
		Vector2(163, -1.2),
		Vector2(173, -1.2),
		Vector2(187, -6.6),
		Vector2(199, -6.6),
		Vector2(199, 1.2),
		Vector2(184, 6.6)
	]:
		var at := _line.point(p.x, p.y)
		landing_zone.append(Vector2(at.x, at.z))
	path_zone = PackedVector2Array([Vector2(34, -10), Vector2(58, -10), Vector2(68, 12), Vector2(34, 14)])
	var first := map.routes.add_stretch(KEEP_LEFT.x, KEEP_LEFT.y, 4)
	first.lat_max = KEEP_LEFT.z
	first.speed_max = 20.0
	var second := map.routes.add_stretch(KEEP_RIGHT.x, KEEP_RIGHT.y, 4)
	second.lat_min = KEEP_RIGHT.z
	second.speed_max = 20.0
	_build_art()
	_build_bodies()
	Bus.piece_impact.connect(_on_impact)
	Bus.piece_falling.connect(_on_falling)
	Bus.piece_cracked.connect(_on_cracked)


func _road_rest(r: Array) -> Transform3D:
	var p := _line.point(r[1], r[2]) + Vector3.UP * float(r[5])
	# Square to the slope of the road first, then turned and tipped.
	var along := _line.tangent(r[1])
	var side := _line.right(r[1])
	var bed := Basis(side, side.cross(along) * -1.0, -along).orthonormalized()
	if bed.y.y < 0.0:
		bed = Basis(side, -bed.y, along).orthonormalized()
	return Transform3D(bed * Basis(Vector3.UP, float(r[3]) - PI * 0.5) * Basis(Vector3.BACK, r[4]), p)


func _build_art() -> void:
	_whole = TownKit.place(self, DamKit.part("hall", "hall"), Transform3D(Basis(), AT))
	_ruin = Node3D.new()
	add_child(_ruin)
	TownKit.place(_ruin, DamKit.part("hall", "ruin"), Transform3D(Basis(), AT))
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	# The heap: big lumps inside the walls, spilling out to the front.
	var piles := [[], [], []]
	for i in 64:
		var p := Vector3(rng.randfn(0.0, 4.6), 0, rng.randfn(1.2, 2.9))
		var high := maxf(1.0 - Vector2(p.x / 9.0, (p.z - 0.5) / 6.5).length(), 0.0)
		p.y = 0.25 + high * rng.randf_range(0.4, 2.3)
		var turn := Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU)
		piles[i % 3].append(Transform3D(turn.scaled(Vector3.ONE * rng.randf_range(0.7, 1.35)), AT + p))
	for k in 3:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = DamKit.part("hall", "lump_%d" % k)
		mm.instance_count = piles[k].size()
		for i in piles[k].size():
			mm.set_instance_transform(i, piles[k][i])
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		_ruin.add_child(node)
	for r: Array in IN_ROAD:
		var from := Transform3D(Basis(), AT + Vector3(4.0 if r[0] == "roof_a" else -3.0, 7.4, 1.0))
		_flying.append([TownKit.place(self, DamKit.part("hall", r[0]), from), from, _road_rest(r), BLOWS, r[6], 2])
	for i in BESIDE.size():
		var b: Array = BESIDE[i]
		var from := Transform3D(Basis(), AT + Vector3(-6.0 + i * 2.6, 5.0, 0.0))
		var turn := Basis(Vector3.UP, b[2]) * Basis(Vector3.RIGHT, b[3])
		_flying.append(
			[TownKit.place(self, DamKit.part("hall", b[0]), from), from, Transform3D(turn, b[1]), BLOWS, b[4], 1]
		)
	_tumble = TownKit.tumbling("concrete", Vector3(1.05, 1.08, 1.1))
	_bits = Node3D.new()
	add_child(_bits)
	var list := []
	for i in 420:
		var to: Vector3
		var from := AT + Vector3(rng.randf_range(-9, 9), rng.randf_range(1, 7.5), rng.randf_range(-5, 6))
		var flight := rng.randf_range(1.0, 1.9)
		var size := rng.randf_range(0.8, 1.7)
		if i % 5 < 2:  # on the road, light and low, thicker by the slabs
			var r: Array = IN_ROAD[i % 2]
			var near := i % 3 > 0
			var s: float = r[1] + (rng.randfn(0.0, 3.4) if near else rng.randf_range(-10, 24))
			to = _line.point(s, rng.randf_range(-6.4, 6.4)) + Vector3.UP * 0.07
			size = 0.65 if not near else 0.95
		else:
			var a := rng.randf() * TAU
			var d := 7.0 + absf(rng.randfn(0.0, 5.0))
			to = AT + Vector3(cos(a) * d * 1.35, 0.1, absf(sin(a)) * d)
			to.y = 0.0 if to.x < 60.0 else (to.x - 60.0) * 0.4
		TownKit.add_bit(list, rng, to, from, BLOWS + rng.randf() * 0.1, flight, size)
	TownKit.scatter(DamKit.part("hall", "crumb"), list, _bits, _tumble)
	for i in FIRES.size():
		_flames.append(TownKit.flame(self, AT + (FIRES[i][0] as Vector3), FIRES[i][1], i * 0.37))
	_flames.append(TownKit.flame(self, Vector3(63.5, 0.9, 8.6), Vector2(1.7, 2.3), 0.81))
	_glow = OmniLight3D.new()
	_glow.light_color = Color(1.0, 0.5, 0.18)
	_glow.omni_range = 17.0
	_glow.position = AT + Vector3(0, 3.2, 3.0)
	add_child(_glow)
	# It leans away from the roads, over the river.
	_smoke = DamKit.smoke(
		self, AT + Vector3(0, 3.0, 0), 4.2, Color(0.035, 0.033, 0.03, 0.85), 80, Vector3(-1.5, 0.5, 1.1)
	)
	for x: float in [-5.4, 1.6]:
		_wisps.append(
			DamKit.smoke(self, AT + Vector3(x, 9.2, 0.4), 0.9, Color(0.4, 0.39, 0.37, 0.3), 16, Vector3(-1.2, 0.0, 0.7))
		)


func _build_bodies() -> void:
	_standing_body = TownKit.body(self, Car.LAYER_SCENERY)
	TownKit.add_shape(_standing_body, TownKit.box(Vector3(20.6, 8, 12.6)), Transform3D(Basis(), AT + Vector3.UP * 4.0))
	_down_body = TownKit.body(self, Car.LAYER_SCENERY)
	TownKit.add_shape(_down_body, TownKit.box(Vector3(19, 3, 13)), Transform3D(Basis(), AT + Vector3(0, 1.5, 0.6)))
	TownKit.add_shape(
		_down_body, TownKit.box(Vector3(3.4, 3, 5.0)), Transform3D(Basis(Vector3.UP, 0.3), Vector3(63.5, 1.4, 7.5))
	)
	for r: Array in IN_ROAD:
		var rest := _road_rest(r)
		TownKit.add_shape(_down_body, TownKit.box(Vector3(4.6, 2.2, 5.9)), rest)
	# Shoulders that turn a car aside instead of stopping it dead.
	TownKit.bank_wall(
		_line,
		PackedVector2Array([Vector2(158, 7.0), Vector2(164.5, 0.6), Vector2(166, -0.35), Vector2(170, -0.35)]),
		_down_body
	)
	TownKit.bank_wall(
		_line,
		PackedVector2Array([Vector2(183, -7.0), Vector2(189.5, -0.6), Vector2(191, 0.35), Vector2(195, 0.35)]),
		_down_body
	)


func _pose(t: float) -> void:
	_live = _live or (t > 0.0 and t < FALL)
	var blown := t >= BLOWS
	_whole.visible = not blown
	_ruin.visible = blown
	# It shakes itself loose first.
	var shake := smoothstep(0.0, BLOWS, t) if not blown else 0.0
	_whole.position = AT + Vector3(sin(t * 71.0), absf(sin(t * 53.0)), cos(t * 63.0)) * 0.07 * shake
	for f: Array in _flying:
		var node: MeshInstance3D = f[0]
		var from: Transform3D = f[1]
		var to: Transform3D = f[2]
		var seconds: float = f[4]
		node.visible = blown
		var k := clampf((t - float(f[3])) / seconds, 0.0, 1.0)
		var turns := Basis(
			Vector3(0.7, 0.2, 0.68).normalized(), (1.0 - k) * TAU * float(f[5]) * (1.0 if k > 0.0 else 0.0)
		)
		node.transform = Transform3D(to.basis * turns, TownKit.arc(from.origin, to.origin, k, seconds, 16.0))
	for i in _flames.size():
		# The one by the casing waits for it to land.
		_flames[i].visible = blown if i < FIRES.size() else t > BLOWS + 1.6
		var size: Vector2 = FIRES[i][1] if i < FIRES.size() else Vector2(1.7, 2.3)
		var grow := lerpf(2.0, 1.0, smoothstep(BLOWS, FALL, t))
		_flames[i].scale = Vector3(size.x * grow, size.y * grow, 1.0)
	_glow.light_energy = 0.0 if not blown else lerpf(9.0, 3.0, smoothstep(BLOWS, FALL, t))
	_glow.visible = blown
	_smoke.visible = t > BLOWS + 0.4
	_smoke.emitting = _smoke.visible
	for i in _wisps.size():
		_wisps[i].visible = not blown and _stage > i
		_wisps[i].emitting = _wisps[i].visible
	_bits.visible = blown
	_tumble.set_shader_parameter(&"clock", t)
	_pose_knocked(t)


func _show_cracks(stage: int) -> void:
	_stage = stage
	_pose(0.0)


func _hazards(t: float) -> Array[Hazard]:
	var out: Array[Hazard] = []
	for r: Array in IN_ROAD:
		var lands: float = BLOWS + r[6]
		if t > lands - 0.12 and t < lands + 0.4:
			out.append(Hazard.new(_road_rest(r), Vector3(2.5, 1.7, 3.2)))
	if t > BLOWS and t < BLOWS + 0.5:
		out.append(Hazard.new(Transform3D(Basis(), AT + Vector3.UP * 3.0), Vector3(13.0, 4.5, 10.0)))
	return out


func impacts() -> Array:
	return [
		[BLOWS, AT + Vector3.UP * 5.0, 1.0],
		[BLOWS + IN_ROAD[0][6], _road_rest(IN_ROAD[0]).origin, 0.7],
		[BLOWS + IN_ROAD[1][6], _road_rest(IN_ROAD[1]).origin, 0.7],
	]


func _set_down(down: bool) -> void:
	_start_clock(down)
	TownKit.enable(_standing_body, not down)
	TownKit.enable(_down_body, down)


func _on_cracked(piece: int, stage: int) -> void:
	if piece != index:
		return
	for x: float in [-7.0, 0.0, 7.0]:
		Fx.dust(get_parent(), AT + Vector3(x, 2.5, 7.0), 0.9 + 0.3 * stage, Color(0.4, 0.38, 0.35, 0.5), 10)
	Fx.sparks(get_parent(), AT + Vector3(2.0, 4.0, 6.6), 30)


func _on_falling(piece: int) -> void:
	if piece == index:
		Fx.sparks(get_parent(), AT + Vector3(-3.0, 4.0, 6.6), 40)


func _on_impact(piece: int, at: Vector3, strength: float) -> void:
	if piece != index:
		return
	if strength > 0.9:
		# The bank plays the bang, so only the look of it here.
		for p: Vector3 in [Vector3(-5, 2, 2), Vector3(4, 3, 0), Vector3(0, 5, 3)]:
			Fx.explosion(get_parent(), AT + p, 2.6)
	else:
		Fx.dust(get_parent(), at, 1.8, Color(0.6, 0.57, 0.52, 0.5), 18)
		Fx.sparks(get_parent(), at, 20)
