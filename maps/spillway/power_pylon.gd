class_name PowerPylon
extends FairPiece
## Piece B. The lattice tower inside the uphill bend folds at its feet and comes down
## across the road. Its head stops short of the outer edge: one narrow way round.

const FOOT := Vector3(-48.6, 0.4, 6.6)
const TALL := 30.0
## Where it lies across the lap and the lane it leaves.
const AT := 338.0
const FROM_S := 327.0
const TO_S := 349.0
const KEEP := -1.35
const LANDS := 2.3
const FALL := 3.5
const FUNNEL := [
	Vector2(325.0, 7.2),
	Vector2(330.5, 1.6),
	Vector2(333.0, -1.0),
	Vector2(343.0, -1.0),
	Vector2(346.0, 1.8),
	Vector2(352.0, 7.2)
]

var _line: TrackLine
var _tower: MeshInstance3D
var _bent: MeshInstance3D
var _stub: MeshInstance3D
var _wires: MeshInstance3D
var _limp: MeshInstance3D
var _rails: Array = []
var _axis := Vector3.RIGHT
var _facing := Basis.IDENTITY
var _full := 1.45
var _standing_body: StaticBody3D
var _down_body: StaticBody3D


func setup(map: GameMap) -> void:
	index = 1
	title = "Power pylon"
	fall_seconds = FALL
	_line = map.routes.main
	var over := _line.point(AT)
	var way := Vector3(over.x - FOOT.x, 0, over.z - FOOT.z)
	# The head rests on the road, which is higher than the feet.
	_full = PI * 0.5 - atan2(over.y + 0.55 - FOOT.y, way.length())
	way = way.normalized()
	_facing = Basis(Vector3.UP.cross(way), Vector3.UP, way)
	_axis = _facing.x
	badge_standing = FOOT + Vector3(0, 15.0, 0) + way * 2.5
	badge_down = _line.point(AT, 5.0) + Vector3.UP * 4.2
	for p: Vector2 in [
		Vector2(331, 8), Vector2(331, -1.4), Vector2(336, -2.4), Vector2(341, -2.4), Vector2(345, -1.4), Vector2(345, 8)
	]:
		var at := _line.point(p.x, p.y)
		landing_zone.append(Vector2(at.x, at.z))
	var side := Vector2(way.z, -way.x) * 3.0
	var foot := Vector2(FOOT.x, FOOT.z)
	landing_zone.append(foot + side * (1.0 if side.dot(landing_zone[5] - landing_zone[0]) > 0.0 else -1.0))
	landing_zone.append(foot - side * (1.0 if side.dot(landing_zone[5] - landing_zone[0]) > 0.0 else -1.0))
	var pinch := map.routes.add_stretch(FROM_S - 3.0, TO_S + 4.0, 2)
	pinch.lat_max = KEEP
	pinch.speed_max = 21.0
	_build_art(way)
	_build_bodies()
	Bus.piece_impact.connect(_on_impact)
	Bus.piece_cracked.connect(_on_cracked)
	Bus.piece_falling.connect(_on_falling)


## A length of crash barrier the tower comes down on.
func claims_rail(node: MeshInstance3D, s: float, lat: float) -> bool:
	if lat < 0.0 or s < 330.0 or s > 347.0:
		return false
	_rails.append(node)
	return true


func reaches(p: Vector3) -> float:
	var on := _line.project(p)
	return LANDS - 0.05 if on.x > 332.0 and on.x < 344.0 and on.y > -2.0 and on.y < 22.0 else INF


func _build_art(way: Vector3) -> void:
	for part: String in ["feet", "stub"]:
		var m := TownKit.place(self, DamKit.part("pylon", part), Transform3D(_facing, FOOT))
		if part == "stub":
			_stub = m
	_tower = TownKit.place(self, DamKit.part("pylon", "tower"), Transform3D(_facing, FOOT))
	_bent = TownKit.place(self, DamKit.part("pylon", "tower_bent"), Transform3D(_facing, FOOT))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var far := far_pylon()
	for arm: Vector2 in [Vector2(5.9, 17.0), Vector2(5.05, 21.2), Vector2(4.2, 25.4)]:
		for side: float in [-1.0, 1.0]:
			var here := FOOT + _facing * Vector3(side * arm.x, arm.y, 0)
			DamKit.cable(st, here, far * Vector3(side * arm.x, arm.y, 0), 6.0, 0.035)
	for side: float in [-1.0, 1.0]:
		DamKit.cable(
			st, FOOT + _facing * Vector3(side * 5.9, 17.0, 0), Vector3(38.0, 8.6, -2.0 + side * 2.0), 5.0, 0.035
		)
	_wires = TownKit.place(self, st.commit(), Transform3D.IDENTITY, DamKit.plain(Color(0.05, 0.05, 0.05)))
	_wires.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Afterwards they lie about in loops on the grass.
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 5:
		var p := FOOT + way * (14.0 + i * 2.2) + Vector3.UP * 0.9
		var turn := rng.randf() * TAU
		for k in 11:
			turn += rng.randf_range(-0.7, 0.9)
			var q := p + Vector3(cos(turn), 0, sin(turn)) * 1.3
			q.y = lerpf(p.y, 0.55 + 0.028 * maxf(q.distance_to(FOOT) - 10.0, 0.0) * 4.0, 0.5)
			DamKit.cable(st, p, q, 0.0, 0.03)
			p = q
	_limp = TownKit.place(self, st.commit(), Transform3D.IDENTITY, _wires.material_override)
	_limp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Glass from the insulators, earth and paint flakes round the head.
	_tumble = TownKit.tumbling("rust_metal", Vector3(1.0, 0.8, 0.7))
	_bits = Node3D.new()
	add_child(_bits)
	var list := []
	for i in 110:
		var lat := rng.randf_range(-3.6, 8.0)
		var p := _line.point(AT + rng.randfn(0.0, 3.6), lat) + Vector3.UP * 0.06
		TownKit.add_bit(list, rng, p, p + Vector3.UP * 0.4, LANDS, rng.randf_range(0.3, 0.7), 0.42)
	TownKit.scatter(DamKit.part("gate", "crumb"), list, _bits, _tumble)


## The next tower down the valley, which never falls.
static func far_pylon() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, 1.25), Vector3(-96.0, 9.0, 118.0))


func _build_bodies() -> void:
	_standing_body = TownKit.body(self, Car.LAYER_SCENERY)
	TownKit.add_shape(_standing_body, TownKit.box(Vector3(6.4, 4, 6.4)), Transform3D(_facing, FOOT + Vector3.UP * 2.0))
	_down_body = TownKit.body(self, Car.LAYER_SCENERY)
	TownKit.bank_wall(_line, PackedVector2Array(FUNNEL), _down_body)
	var mid := _rest() * Vector3(0, TALL * 0.4, 0)
	TownKit.add_shape(_down_body, TownKit.box(Vector3(3.0, 17.0, 2.4)), Transform3D(_rest().basis, mid))


func _rest() -> Transform3D:
	return Transform3D(Basis(_axis, _full) * _facing, FOOT)


func _pose(t: float) -> void:
	_live = _live or (t > 0.0 and t < FALL)
	var k := clampf(t / LANDS, 0.0, 1.0)
	# Slow to leave, then all at once, with one bounce when it is down.
	var a := _full * (0.10 * k + 0.90 * pow(k, 3.4))
	if t > LANDS:
		var u := clampf((t - LANDS) / 0.55, 0.0, 1.0)
		a -= 0.05 * sin(u * PI) * (1.0 - u * 0.4)
	a = maxf(a, [0.0, 0.018, 0.05][_stage] if t <= 0.0 else 0.0)
	if t > 0.0:
		a = maxf(a, 0.05 * (1.0 - k))
	var at := Transform3D(Basis(_axis, a) * _facing, FOOT)
	_tower.transform = at
	_bent.transform = at
	_tower.visible = t < LANDS
	_bent.visible = t >= LANDS
	_stub.visible = t >= LANDS
	_wires.visible = t < 0.35
	_limp.visible = t >= LANDS
	for i in _rails.size():
		(_rails[i] as Node3D).visible = t < LANDS
	_bits.visible = t > 0.0
	_tumble.set_shader_parameter(&"clock", t)
	_pose_knocked(t)


func _show_cracks(stage: int) -> void:
	_stage = stage
	_pose(0.0)


func _hazards(t: float) -> Array[Hazard]:
	var out: Array[Hazard] = []
	if t < LANDS - 0.25 or t > LANDS + 0.5:
		return out
	var lat := -0.2
	while lat < 9.0:
		var at := _line.point(AT, lat) + Vector3.UP * 1.0
		out.append(Hazard.new(Transform3D(Basis.looking_at(_line.tangent(AT)), at), Vector3(0.9, 1.6, 4.2)))
		lat += 1.8
	return out


func impacts() -> Array:
	return [
		[LANDS, _line.point(AT, 2.5) + Vector3.UP * 0.6, 0.9],
		[LANDS + 0.55, _line.point(AT, 0.0) + Vector3.UP * 0.4, 0.4],
	]


func _set_down(down: bool) -> void:
	_start_clock(down)
	TownKit.enable(_standing_body, not down)
	TownKit.enable(_down_body, down)


func _on_cracked(piece: int, stage: int) -> void:
	if piece == index:
		Fx.sparks(get_parent(), FOOT + Vector3.UP * (2.0 + stage), 30)
		Fx.dust(get_parent(), FOOT, 1.2, Color(0.5, 0.45, 0.36, 0.4), 12)


func _on_falling(piece: int) -> void:
	if piece == index:
		for y: float in [17.0, 21.0, 25.0]:
			Fx.sparks(get_parent(), FOOT + Vector3.UP * y, 24)


func _on_impact(piece: int, at: Vector3, strength: float) -> void:
	if piece != index:
		return
	Fx.sparks(get_parent(), at, 40)
	for lat: float in [0.0, 5.0, 11.0, 17.0]:
		Fx.dust(
			get_parent(),
			_line.point(AT, lat) * Vector3(1, 0, 1) + Vector3.UP * lerpf(3.5, 0.8, lat / 17.0),
			0.9 + strength,
			Color(0.5, 0.45, 0.36, 0.42),
			10
		)
