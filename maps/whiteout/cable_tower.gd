class_name CableTower
extends FairPiece
## Piece B. The middle tower of the cable car buckles and falls towards the bottom straight.
## Its two cabins are flung off the cable and end up in the road, one on each side.

const FOOT := Vector3(-3, 0, 30.5)
const TOP := 17.0
## The towers that stay: west beyond the first hairpin, east outside the right-hand ones.
const WEST := Vector3(-88, 0, -56)
const EAST := Vector3(98, 0, 10)
const LETS_GO := 0.8
const LANDS := 2.7
const FALL := 4.3
## Way the mast falls, turned from due south.
const TURN := 0.07
## Cabins: along the cable from the mast, where it lands (x on the bottom straight, metres
## right of the line), how it lies, when it hits.
const CABINS := [
	[-0.17, -5.0, 3.35, Vector3(0.10, 0.5, 0.08), 3.05],
	[0.2, 32.0, -3.35, Vector3(-0.12, -0.35, 0.14), 2.75]
]
## Metres left beside a cabin, measured from the middle.
const KEEP := 1.3

var _map: Whiteout
var _line: TrackLine
var _mast: MeshInstance3D
var _bent: MeshInstance3D
var _cabins: Array[MeshInstance3D] = []
var _wrecks: Array[MeshInstance3D] = []
var _rest: Array[Transform3D] = []
var _cables: Array[ShaderMaterial] = []
var _standing_body: StaticBody3D
var _down_body: StaticBody3D
var _foot := FOOT
var _heads: Array[Vector3] = []


func setup(map: Whiteout) -> void:
	_map = map
	_line = map.routes.main
	index = 1
	title = "Cable car"
	fall_seconds = FALL
	_foot.y = map.ground.height(FOOT.x, FOOT.z) + 0.1
	badge_standing = _foot + Vector3.UP * 7.5
	badge_down = _foot + Vector3(1.2, 3.2, 11.0)
	for end: Vector3 in [WEST, EAST]:
		_heads.append(Vector3(end.x, map.ground.height(end.x, end.z) + TOP, end.z))
	_build_art()
	_build_bodies()
	_zones()
	Bus.piece_impact.connect(_on_impact)
	Bus.piece_falling.connect(_on_falling)
	Bus.piece_cracked.connect(_on_cracked)


func _zones() -> void:
	var spots := []
	for i in 2:
		spots.append(_line.project(_rest[i].origin).x)
		var lane := _map.routes.add_stretch(spots[i] - 4.5, spots[i] + 4.5, 2)
		if CABINS[i][2] > 0.0:
			lane.lat_max = KEEP
		else:
			lane.lat_min = -KEEP
	var s: float = spots[1] - 5.0
	var back: Array[Vector2] = []
	while s < spots[0] + 6.0:
		var near_a: bool = absf(s - spots[1]) < 7.0
		var a := _line.point(s, -5.6 if near_a else 0.5)
		var b := _line.point(s, -0.5 if near_a else 5.8)
		landing_zone.append(Vector2(a.x, a.z))
		back.append(Vector2(b.x, b.z))
		s += 3.0
	back.reverse()
	landing_zone.append_array(back)
	path_zone = PackedVector2Array([Vector2(-7, 33), Vector2(1, 33), Vector2(2, 49), Vector2(-8, 49)])


func reaches(p: Vector3) -> float:
	var on := p - FOOT
	return LANDS - 0.2 if absf(on.x) < 3.2 and on.z > 1.0 and on.z < TOP + 2.0 else INF


## The mast at t: tipping about its feet, slowly and then not.
func _mast_at(t: float) -> Transform3D:
	var lean: float = [0.0, 0.018, 0.05][_stage if t <= 0.0 else 2]
	var k := clampf((t - LETS_GO) / (LANDS - LETS_GO), 0.0, 1.0)
	var a := lean + 0.06 * smoothstep(0.0, LETS_GO, t) + 1.45 * k * k * k
	# It lies on its own thickness and rocks once.
	var since := maxf(t - LANDS, 0.0)
	a -= 0.05 * exp(-since * 4.0) * absf(sin(since * 9.0))
	return Transform3D(Basis(Vector3.UP, TURN) * Basis(Vector3.RIGHT, a), _foot + Vector3(0, 0.62 + 0.3 * k, 0))


## Where the cable rests on the cross-arm.
func _head(t: float) -> Vector3:
	return _mast_at(t) * Vector3(0, TOP + 0.5, 0)


## A point `f` of the way from the mast's head to an end tower, on the hanging cable.
func _on_cable(i: int, f: float, t: float) -> Vector3:
	var a := _head(t)
	var b := _heads[i] + Vector3.UP * 0.5
	return a.lerp(b, f) + Vector3.DOWN * _sag(t) * 4.0 * f * (1.0 - f)


func _sag(t: float) -> float:
	return 2.2 + 3.0 * smoothstep(LETS_GO, LANDS, t)


func _build_art() -> void:
	TownKit.place(self, SnowDressing.part("cable", "footing"), Transform3D(Basis(Vector3.UP, TURN), _foot))
	_mast = TownKit.place(self, SnowDressing.part("cable", "tower"), Transform3D.IDENTITY)
	_bent = TownKit.place(self, SnowDressing.part("cable", "tower_bent"), Transform3D.IDENTITY)
	for i in 2:
		var c: Array = CABINS[i]
		_cabins.append(TownKit.place(self, SnowDressing.part("cable", "cabin"), Transform3D.IDENTITY))
		_wrecks.append(TownKit.place(self, SnowDressing.part("cable", "cabin_wreck"), Transform3D.IDENTITY))
		var s := _line.project(Vector3(c[1], 0, 57)).x
		var p := _line.point(s, c[2]) + Vector3.UP * 0.02
		var lie: Vector3 = c[3]
		_rest.append(Transform3D(Basis.from_euler(lie) , p))
		var end := Vector3(_heads[i].x, _heads[i].y - TOP, _heads[i].z)
		var turn := atan2(-(_foot.z - end.z), _foot.x - end.x)
		TownKit.place(self, SnowDressing.part("cable", "footing"), Transform3D(Basis(Vector3.UP, turn), end))
		TownKit.place(self, SnowDressing.part("cable", "tower"), Transform3D(Basis(Vector3.UP, turn), end))
	var tube := _unit_cable()
	for i in 2:
		for side: float in [-2.1, 2.1]:
			var m := ShaderMaterial.new()
			m.shader = load("res://maps/whiteout/cable.gdshader")
			m.set_shader_parameter(&"side", side)
			var node := TownKit.place(self, tube, Transform3D.IDENTITY, m)
			node.custom_aabb = AABB(Vector3(-110, -2, -80), Vector3(230, 50, 150))
			_cables.append(m)
	_tumble = TownKit.tumbling("concrete", Vector3(1.4, 1.4, 1.4))
	_bits = Node3D.new()
	add_child(_bits)
	var rng := RandomNumberGenerator.new()
	rng.seed = 14
	var list := []
	for i in 260:
		var which := i % 3
		var p := Vector3.ZERO
		var from := Vector3.ZERO
		var when := LANDS
		if which == 2:
			p = _foot + Vector3(rng.randfn(0, 2.2), 0, rng.randf_range(-3, 5))
			from = _foot + Vector3(rng.randf_range(-1.6, 1.6), 0.7, -1.5)
			when = LETS_GO + rng.randf() * 0.5
		else:
			p = _rest[which].origin + Vector3(rng.randfn(0, 3.0), 0, rng.randfn(0, 1.6))
			from = _rest[which].origin + Vector3.UP * 1.2
			when = float(CABINS[which][4]) + rng.randf() * 0.2
		p.y = _map.ground.height(p.x, p.z) + (0.17 if absf(_line.project(p).y) < 5.7 else 0.0)
		TownKit.add_bit(list, rng, p, from, when, rng.randf_range(0.4, 0.8), 0.3)
	TownKit.scatter(SnowDressing.part("snow", "clod_c"), list, _bits, _tumble)


## A tube one unit long, bent to shape by cable.gdshader. UV.x is the way along it.
static func _unit_cable() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 40
	for i in rings + 1:
		for k in 5:
			var a := TAU * k / 4.0
			st.set_uv(Vector2(i / float(rings), 0))
			st.set_normal(Vector3(0, cos(a), sin(a)))
			st.add_vertex(Vector3(0, cos(a), sin(a)))
	for i in rings:
		for k in 4:
			var a := i * 5 + k
			for v: int in [a, a + 5, a + 1, a + 1, a + 5, a + 6]:
				st.add_index(v)
	return st.commit()


func _build_bodies() -> void:
	_standing_body = TownKit.body(self, Car.LAYER_SCENERY)
	TownKit.add_shape(
		_standing_body, TownKit.box(Vector3(2.4, TOP, 2.4)), Transform3D(Basis(), _foot + Vector3.UP * TOP * 0.5)
	)
	_standing_body.set_meta(&"fade", _mast)
	for i in 2:
		var hung := TownKit.body(_standing_body, Car.LAYER_SCENERY)
		hung.set_meta(&"fade", _cabins[i])
		TownKit.add_shape(hung, TownKit.box(Vector3(3.2, 2.4, 2.1)), _hanging(i, 0.0).translated_local(Vector3.UP * 1.1))
	_down_body = TownKit.body(self, Car.LAYER_SCENERY)
	for i in 2:
		TownKit.add_shape(_down_body, TownKit.box(Vector3(3.2, 2.6, 2.1)), _rest[i].translated_local(Vector3.UP * 1.1))


func _hanging(i: int, t: float) -> Transform3D:
	var c: Array = CABINS[i]
	var p := _on_cable(i, absf(c[0]), t)
	var way := (_heads[i] - _head(0.0)) * Vector3(1, 0, 1)
	var swing := 0.35 * smoothstep(LETS_GO, LETS_GO + 0.8, t)
	var turn := Basis(Vector3.UP, atan2(-way.z, way.x)) * Basis(Vector3.RIGHT, swing * (1.0 if i == 0 else -1.0))
	return Transform3D(turn, p + turn * Vector3(0, -5.1, 0))


func _pose(t: float) -> void:
	_live = _live or (t > 0.0 and t < FALL)
	var at := _mast_at(t)
	_mast.transform = at
	_bent.transform = at
	_mast.visible = t < LANDS
	_bent.visible = t >= LANDS
	for i in 2:
		_pose_cabin(i, t)
	for i in 4:
		var end := i / 2
		var b := _heads[end] + Vector3.UP * 0.55
		var a := _head(t)
		var sag := _sag(t)
		# Once its cabin has torn off, the cables on that side go with it.
		if t > LETS_GO:
			var hit: float = CABINS[end][4]
			var k := smoothstep(hit - 0.5, hit, t)
			a = a.lerp(_rest[end] * Vector3(1.6, 1.2, 0.0), k)
		_cables[i].set_shader_parameter(&"from", a)
		_cables[i].set_shader_parameter(&"to", b)
		_cables[i].set_shader_parameter(&"sag", sag)
		_cables[i].set_shader_parameter(&"level", 2.1 * (1.0 - smoothstep(LETS_GO + 0.6, LANDS, t)))
	_bits.visible = t > 0.0
	_tumble.set_shader_parameter(&"clock", t)
	_pose_knocked(t)


func _pose_cabin(i: int, t: float) -> void:
	var hit: float = CABINS[i][4]
	var rest := _rest[i]
	var tears := LETS_GO + 0.85
	_cabins[i].visible = t < hit
	_wrecks[i].visible = t >= hit
	_wrecks[i].transform = rest
	if t <= tears:
		_cabins[i].transform = _hanging(i, t)
		return
	var from := _hanging(i, tears)
	var u := clampf((t - tears) / (hit - tears), 0.0, 1.0)
	var q := from.basis.get_rotation_quaternion().slerp(rest.basis.get_rotation_quaternion(), smoothstep(0.0, 1.0, u))
	# It comes down short of where it stops, and skids the last few metres.
	var short := rest.origin + (from.origin - rest.origin) * Vector3(0.10, 0, 0.10)
	if t < hit:
		_cabins[i].transform = Transform3D(q, TownKit.arc(from.origin, short, u, hit - tears, 6.0))
		return
	var s := clampf((t - hit) / 0.8, 0.0, 1.0)
	var slide := 1.0 - (1.0 - s) * (1.0 - s)
	var hop := absf(sin(PI * minf(s * 1.6, 1.0))) * 0.45 * (1.0 - s)
	var spin := Basis(Vector3.UP, (1.0 - slide) * (0.9 if i == 0 else -0.9))
	_wrecks[i].transform = Transform3D(spin * rest.basis, short.lerp(rest.origin, slide) + Vector3.UP * hop)


func _show_cracks(stage: int) -> void:
	_stage = stage
	_pose(0.0)


func _hazards(t: float) -> Array[Hazard]:
	var out: Array[Hazard] = []
	for i in 2:
		var hit: float = CABINS[i][4]
		if t > hit - 0.25 and t < hit + 0.7:
			var node := _cabins[i] if t < hit else _wrecks[i]
			out.append(Hazard.new(node.transform.translated_local(Vector3.UP * 0.9), Vector3(1.3, 1.2, 0.8)))
	return out


func impacts() -> Array:
	return [
		[LANDS, _foot + Vector3(1.0, 0.4, TOP - 1.0), 0.8],
		[CABINS[1][4], _rest[1].origin + Vector3.UP * 0.5, 0.7],
		[CABINS[0][4], _rest[0].origin + Vector3.UP * 0.5, 0.9],
	]


func _set_down(down: bool) -> void:
	_start_clock(down)
	TownKit.enable(_standing_body, not down)
	TownKit.enable(_down_body, down)


func _snow_puff(at: Vector3, size: float, amount: int) -> void:
	Fx.dust(get_parent(), at, size, Color(0.86, 0.90, 0.96, 0.45), amount)


func _on_cracked(piece: int, stage: int) -> void:
	if piece == index:
		Fx.sparks(get_parent(), _foot + Vector3(0, 1.0, 1.5), 20)
		_snow_puff(_foot + Vector3(1.5, 0.5, -1.5), 0.8 + 0.3 * stage, 10)


func _on_falling(piece: int) -> void:
	if piece == index:
		Fx.sparks(get_parent(), _foot + Vector3(1.2, 1.0, -1.5), 26)
		Fx.sparks(get_parent(), _head(0.0), 26)


func _on_impact(piece: int, at: Vector3, strength: float) -> void:
	if piece != index:
		return
	Fx.sparks(get_parent(), at, int(26 * strength))
	_snow_puff(at, 1.5, 12)
	if at.z < 50.0:
		for i in 5:
			_snow_puff(_foot + Vector3(0.3 * i, 0.4, 3.0 + 3.0 * i), 1.4, 8)
