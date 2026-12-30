class_name WaterTank
extends FairPiece
## Piece B. The legs of the red water tank buckle; it topples across the north road, bursts
## and comes to rest on the inner half. What was in it floods the near corner of the roof
## and stays in pools that take most of the grip away.

const STAND := Vector3(-19.5, 0, -37.2)
const LEGS := 2.5
const FLOOR_Y := 7.6
const LETS_GO := 0.9
const LANDS := 2.05
const STOPS := 3.3
const FALL := 5.4
## Where it ends up along the lap, how far across, and the lane it leaves.
const AT := 285.0
const LIES := -6.3
const FROM_S := 277.0
const TO_S := 293.0
const KEEP := -1.9
const FUNNEL := [
	Vector2(266.0, -11.0),
	Vector2(273.0, -6.2),
	Vector2(279.0, -2.9),
	Vector2(291.0, -2.9),
	Vector2(297.0, -6.2),
	Vector2(304.0, -11.0)
]
## Pools: distance along the lap, across it, size, seconds after which the flood fills it.
const POOLS := [
	[288.0, -2.0, Vector2(9.0, 4.6), 2.3],
	[330.0, -11.5, Vector2(12.0, 5.5), 3.0],
	[367.0, 0.4, Vector2(8.0, 4.8), 3.7],
	[7.0, 0.8, Vector2(7.6, 4.9), 3.9],
	[49.0, -0.6, Vector2(8.4, 4.9), 3.9]
]
## Share of the grip that wet concrete takes.
const SLICK := 0.45
const FLOOD_AT := Vector3(-35.0, 0, -4.0)

var _line: TrackLine
var _drum: MeshInstance3D
var _burst: MeshInstance3D
var _legs: Array[MeshInstance3D] = []
var _bent: Array[MeshInstance3D] = []
var _braces: MeshInstance3D
var _mid := Vector3.ZERO
var _rest := Transform3D.IDENTITY
var _way := Vector3.BACK
var _pools: Array[ShaderMaterial] = []
var _pool_nodes: Array[MeshInstance3D] = []
var _flood: ShaderMaterial
var _flood_node: MeshInstance3D
var _standing_body: StaticBody3D
var _down_body: StaticBody3D


func setup(map: TopDeck) -> void:
	index = 1
	title = "Water tank"
	fall_seconds = FALL
	_line = map.routes.main
	badge_standing = STAND + Vector3(0, 9.2, 3.9)
	badge_down = _line.point(AT, LIES) + Vector3.UP * 5.6
	var over := _line.point(AT, 0.0)
	_way = Vector3(over.x - STAND.x, 0, over.z - STAND.z).normalized()
	for p: Vector2 in [Vector2(272, 9.5), Vector2(275, -11), Vector2(285, -12), Vector2(296, -11), Vector2(294, 9.5)]:
		var at := _line.point(p.x, p.y)
		landing_zone.append(Vector2(at.x, at.z))
	map.routes.add_stretch(FROM_S - 6.0, TO_S + 6.0, 2).lat_min = KEEP
	# Bots know water when they see it.
	map.routes.add_stretch(355.0, 16.0, 2).speed_max = 14.0
	map.routes.add_stretch(40.0, 60.0, 2).speed_max = 17.0
	_build_art()
	_build_bodies()
	Bus.piece_impact.connect(_on_impact)
	Bus.piece_falling.connect(_on_falling)
	Bus.piece_cracked.connect(_on_cracked)


func reaches(p: Vector3) -> float:
	var on := _line.project(p)
	return LANDS - 0.05 if on.x > 276.0 and on.x < 294.0 and absf(on.y) < 13.0 else INF


func _build_art() -> void:
	_mid = STAND + Vector3.UP * (FLOOR_Y + 2.9)
	_drum = TownKit.place(self, DeckKit.part("tank", "drum"), Transform3D.IDENTITY)
	_burst = TownKit.place(self, DeckKit.part("tank", "drum_burst"), Transform3D.IDENTITY)
	_braces = TownKit.place(self, DeckKit.part("tank", "braces"), Transform3D(Basis(), STAND))
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var foot := Transform3D(Basis(), STAND + Vector3(c.x, 0, c.y) * LEGS)
		_legs.append(TownKit.place(self, DeckKit.part("tank", "leg"), foot))
		_bent.append(TownKit.place(self, DeckKit.part("tank", "leg_bent"), foot))
	# On its side with the flat it made for itself (+Z of the model) underneath.
	var along := _line.tangent(AT)
	along.y = 0.0
	along = along.normalized()
	var lie := Basis(Vector3.DOWN.cross(along) * -1.0, along, Vector3.DOWN).orthonormalized()
	_rest = Transform3D(lie, _line.point(AT, LIES) + Vector3.UP * 2.5)
	var wet := DeckKit.water()
	for i in POOLS.size():
		var p: Array = POOLS[i]
		var at := _line.point(p[0], p[1])
		var t := _line.tangent(p[0])
		var m := wet.duplicate() as ShaderMaterial
		_pools.append(m)
		var node := TownKit.place(
			self, DeckKit.pool(_line, at, p[2], atan2(t.z, t.x), i * 1.9), Transform3D.IDENTITY, m
		)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_pool_nodes.append(node)
	_flood = DeckKit.water(true)
	_flood.render_priority = 1
	_flood_node = TownKit.place(
		self, DeckKit.pool(_line, FLOOD_AT, Vector2(41.0, 36.0), 0.0, 4.0, 40), Transform3D.IDENTITY, _flood
	)
	_flood_node.position.y = 0.05
	_flood_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tumble = TownKit.tumbling("rust_metal", Vector3(0.95, 0.62, 0.5))
	_bits = Node3D.new()
	add_child(_bits)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var list := []
	for i in 130:
		var lat := rng.randf_range(-3.0, 9.0)
		if lat < 5.4 and i % 3:
			lat = 6.4 + rng.randf() * 4.0
		var p := _line.point(AT + rng.randfn(0.0, 5.5), lat) + Vector3.UP * 0.1
		TownKit.add_bit(
			list, rng, p, STAND + Vector3.UP * rng.randf_range(2, 8), LETS_GO + rng.randf() * 0.8, 1.1, 0.7
		)
	TownKit.scatter(DeckKit.part("rubble", "crumb_b"), list, _bits, _tumble)


func _build_bodies() -> void:
	_standing_body = TownKit.body(self, Car.LAYER_SCENERY)
	for leg in _legs:
		TownKit.add_shape(
			_standing_body, TownKit.box(Vector3(0.8, 7, 0.8)), leg.transform.translated(Vector3.UP * 3.5)
		)
	_standing_body.set_meta(&"fade", _drum)
	_down_body = TownKit.body(self, Car.LAYER_SCENERY)
	TownKit.bank_wall(_line, PackedVector2Array(FUNNEL), _down_body)
	var hull := CylinderShape3D.new()
	hull.radius = 3.0
	hull.height = 6.2
	TownKit.add_shape(_down_body, hull, _rest)
	TownKit.add_shape(
		_down_body, TownKit.box(Vector3(9.5, 1.6, 5.4)), Transform3D(Basis(), STAND + Vector3(-1.0, 0.8, 0))
	)
	_down_body.set_meta(&"fade", _burst)
	for i in POOLS.size():
		var pool := TownKit.body(_down_body, Car.LAYER_GROUND)
		pool.set_meta(&"slick", SLICK)
		pool.set_meta(&"surface", &"wet")
		TownKit.add_shape(pool, TownKit.trimesh(_pool_nodes[i].mesh))


func _pose(t: float) -> void:
	_live = _live or (t > 0.0 and t < FALL)
	var lean: float = [0.0, 0.02, 0.055][2 if t > 0.0 else _stage]
	lean += 0.16 * pow(clampf(t / LETS_GO, 0.0, 1.0), 2.0)
	var axis := Vector3.UP.cross(_way)
	var going := t > LETS_GO
	# The tank tips off its legs, turns once in the air and rolls to its place.
	var tip := Basis(axis, lean)
	var held := Transform3D(tip, STAND + tip * (_mid - STAND))
	var at := held
	if going:
		var hit := _line.point(AT, 0.6) + Vector3.UP * 3.3
		var flight := LANDS - LETS_GO
		var k := clampf((t - LETS_GO) / flight, 0.0, 1.0)
		var on_side := _rest.basis.rotated(_rest.basis.y.normalized(), -2.2)
		var q := tip.get_rotation_quaternion()
		if t < LANDS:
			at.origin = TownKit.arc(held.origin, hit, k, flight, 9.0)
			at.basis = Basis(q.slerp(on_side.get_rotation_quaternion(), smoothstep(0.0, 1.0, k)))
		else:
			var r := clampf((t - LANDS) / (STOPS - LANDS), 0.0, 1.0)
			var ease := 1.0 - (1.0 - r) * (1.0 - r)
			at.origin = hit.lerp(_rest.origin, ease) + Vector3.UP * 0.7 * absf(sin(PI * minf(r * 2.2, 1.0)))
			at.basis = _rest.basis.rotated(_rest.basis.y.normalized(), lerpf(-2.2, 0.0, ease))
	var burst := t >= LANDS
	_drum.visible = not burst
	_burst.visible = burst
	var middle := Transform3D(Basis(), Vector3(0, -2.9, 0))
	_drum.transform = at * middle
	_burst.transform = at * middle
	# Two legs fold out along the edge each way, none of them toward the road.
	for i in 4:
		var foot := _legs[i].position
		var side := -1.0 if i in [0, 3] else 1.0
		var k := clampf((t - LETS_GO - 0.1 - 0.07 * i) / 0.95, 0.0, 1.0)
		var turn := Basis(axis, lean * (1.0 - k))
		if i % 2:
			turn = Basis(Vector3.BACK, -side * 1.46 * k * k) * turn
		else:
			turn = Basis(Vector3.BACK, -side * 1.38 * k * k) * Basis(Vector3.RIGHT, -0.18 * k) * turn
		_legs[i].transform = Transform3D(turn, foot)
		_bent[i].transform = Transform3D(turn, foot)
		_legs[i].visible = not going
		_bent[i].visible = going
	var down := smoothstep(LETS_GO, LETS_GO + 0.8, t)
	_braces.transform = Transform3D(
		(
			Basis(axis, lean * (1.0 - down))
			* Basis(Vector3.RIGHT, -0.1 * down).scaled(Vector3(1.0 + 0.2 * down, 1.0 - 0.86 * down, 1.0))
		),
		STAND
	)
	for i in _pools.size():
		var full := smoothstep(float(POOLS[i][3]), float(POOLS[i][3]) + 0.9, t)
		_pools[i].set_shader_parameter(&"level", full * 1.06)
		_pool_nodes[i].visible = full > 0.0
	# A sheet of water runs out over the corner, then drains away and leaves the pools.
	var run := clampf((t - LANDS) / 2.0, 0.0, 1.0)
	_flood_node.visible = t > LANDS and t < FALL
	_flood.set_shader_parameter(&"level", 1.15 * sqrt(run))
	_flood.set_shader_parameter(&"gone", smoothstep(LANDS + 1.7, FALL - 0.1, t))
	_bits.visible = t > 0.0
	_tumble.set_shader_parameter(&"clock", t)
	_pose_knocked(t)


func _show_cracks(stage: int) -> void:
	_stage = stage
	_pose(0.0)


func _hazards(t: float) -> Array[Hazard]:
	var out: Array[Hazard] = []
	if t > LANDS - 0.3 and t < STOPS - 0.15:
		out.append(
			Hazard.new(Transform3D(_rest.basis, _burst.transform * Vector3(0, 2.9, 0)), Vector3(2.7, 3.2, 3.0))
		)
	return out


func impacts() -> Array:
	return [
		[LANDS, _line.point(AT, 0.6) + Vector3.UP * 0.6, 1.0],
		[LANDS + 0.55, _line.point(AT, -4.0) + Vector3.UP, 0.5],
	]


func _set_down(down: bool) -> void:
	_start_clock(down)
	TownKit.enable(_standing_body, not down)
	TownKit.enable(_down_body, down)


func _on_cracked(piece: int, stage: int) -> void:
	if piece == index:
		Fx.sparks(get_parent(), STAND + Vector3(0, 5.0, 2.5), 16 + 10 * stage)


func _on_falling(piece: int) -> void:
	if piece == index:
		Fx.sparks(get_parent(), STAND + Vector3(0, 7.0, 2.5), 40)


func _on_impact(piece: int, at: Vector3, strength: float) -> void:
	if piece != index:
		return
	Fx.sparks(get_parent(), at, 26)
	for k in 7 if strength > 0.9 else 3:
		var a := TAU * k / 7.0
		Fx.dust(
			get_parent(), at + Vector3(cos(a), 0.2, sin(a)) * 3.4, 1.0 + strength, Color(0.78, 0.84, 0.86, 0.5), 11
		)
