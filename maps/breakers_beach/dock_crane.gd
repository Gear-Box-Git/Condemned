class_name DockCrane
extends BeachPiece
## Piece C. The gantry's landward legs fold, its girders swing down on the pair that stays
## up, and the propeller it was carrying is flung into the end of the right bend.

const X := 68.0
const HALF_X := 8.0
const HIGH := 20.0
## Where the two pairs of legs stand.
const SEA_Z := -31.0
const LAND_Z := 23.5
const RAIL := 1.15
const FALL := 4.6
const LEGS_GO := 0.45
const SLAM := 2.35
## Girder tilt at rest.
const TILT := 0.352
## Trolley: metres along the girders while it works and after it has run away.
const PARKED := 38.0
const JAMMED := 49.5
const DROP := 11.6
const LETS_GO := 1.75
const LANDS := 2.95
## The propeller's place in the road, metres across.
const PROP_X := 66.0
const PROP_LAT := 3.0
const KEEP := 0.0

var s := 0.0

var _line: TrackLine
var _frame_sea: MeshInstance3D
var _frame_land: MeshInstance3D
var _legs: Array[MeshInstance3D] = []
var _girders: Array[MeshInstance3D] = []
var _girders_bent: Array[MeshInstance3D] = []
var _ties: Array[MeshInstance3D] = []
var _trolley: MeshInstance3D
var _hook: MeshInstance3D
var _cable: MeshInstance3D
var _prop: MeshInstance3D
var _prop_rest := Transform3D.IDENTITY
var _bank: MeshInstance3D
var _crater: MeshInstance3D
var _standing_body: StaticBody3D
var _down_body: StaticBody3D


func setup(map: GameMap, glass: SeeThrough) -> void:
	index = 2
	title = "Dockside crane"
	fall_seconds = FALL
	_line = map.routes.main
	s = _line.project(Vector3(PROP_X, 0, 33)).x
	badge_standing = Vector3(X, 15.0, LAND_Z)
	badge_down = _line.point(s, PROP_LAT) + Vector3.UP * 5.5
	for p: Vector2 in [Vector2(-5, KEEP - 0.3), Vector2(5, KEEP - 0.3), Vector2(6, 6.5), Vector2(-6, 6.5)]:
		var at := _line.point(s + p.x, p.y)
		landing_zone.append(Vector2(at.x, at.z))
	path_zone = PackedVector2Array(
		[Vector2(39, 21.5), Vector2(58, 21.5), Vector2(58, 11), Vector2(78, 11), Vector2(78, 25.6), Vector2(39, 25.6)]
	)
	map.routes.add_stretch(s - 13.0, s + 9.0, 4).lat_max = KEEP
	_build_art(glass)
	_build_bodies()
	Bus.piece_impact.connect(_on_impact)
	Bus.piece_falling.connect(_on_falling)
	Bus.piece_cracked.connect(_on_cracked)


func _build_art(glass: SeeThrough) -> void:
	_frame_sea = TownKit.place(self, art("crane", "frame"), Transform3D(Basis(), Vector3(X, 0, SEA_Z)))
	_frame_land = TownKit.place(self, art("crane", "frame"), Transform3D(Basis(), Vector3(X, 0, LAND_Z)))
	for side: float in [-1.0, 1.0]:
		var home := Transform3D(Basis(), Vector3(X + side * HALF_X, HIGH, SEA_Z))
		_girders.append(TownKit.place(self, art("crane", "girder"), home))
		_girders_bent.append(TownKit.place(self, art("crane", "girder_bent"), home))
		_legs.append(TownKit.place(self, art("crane", "leg_bent"), Transform3D.IDENTITY))
		for g: MeshInstance3D in [_girders[-1], _girders_bent[-1]]:
			glass.watch(g, [AABB(Vector3(-1.4, -1.2, -4.0), Vector3(2.8, 3.4, 59.0))])
	for i in 2:
		_ties.append(TownKit.place(self, art("crane", "tie"), Transform3D.IDENTITY))
	glass.watch(_ties[0], [AABB(Vector3(-8, -0.8, -0.6), Vector3(16, 1.6, 1.2))])
	_trolley = TownKit.place(self, art("crane", "trolley"), Transform3D.IDENTITY)
	glass.watch(_trolley, [AABB(Vector3(-8.6, 0, -1.8), Vector3(17.2, 4, 3.6))])
	_hook = TownKit.place(self, art("crane", "hook"), Transform3D.IDENTITY)
	_cable = TownKit.place(self, art("crane", "cable"), Transform3D.IDENTITY)
	_prop = TownKit.place(self, art("crane", "propeller"), Transform3D.IDENTITY)
	var at := _line.point(s, PROP_LAT)
	at.y = 1.75
	# Square to the traffic, leaning back, one blade buried.
	_prop_rest = Transform3D(
		Basis.looking_at(_line.tangent(s)) * Basis(Vector3.RIGHT, 0.42) * Basis(Vector3.BACK, 0.62), at
	)
	var path := PackedVector2Array(
		[
			Vector2(s - 17.0, 9.5),
			Vector2(s - 10.0, 5.2),
			Vector2(s - 4.0, 1.9),
			Vector2(s - 1.0, 1.7),
			Vector2(s + 3.0, 2.6),
			Vector2(s + 9.0, 7.0)
		]
	)
	_bank = TownKit.place(self, TownKit.bank(_line, path, 1.4, 0.7), Transform3D.IDENTITY, dug_sand())
	_crater = TownKit.place(
		self,
		mound(Vector3(3.6, 0.75, 3.0), 23, Color(1, 1, 0)),
		Transform3D(Basis(), Vector3(at.x, 0, at.z)),
		dug_sand()
	)
	_down_body = TownKit.body(self, Car.LAYER_SCENERY)
	TownKit.bank_wall(_line, path, _down_body)
	var rng := RandomNumberGenerator.new()
	rng.seed = 71
	var spots := PackedVector3Array()
	for i in 170:
		var p := Vector3(rng.randf_range(44, 80), 0.05, rng.randf_range(12, 25))
		if i % 4 == 0:
			p = _line.point(s + rng.randfn(0.0, 6.0), rng.randf_range(-5.2, 6.0)) + Vector3.UP * 0.05
		spots.append(p)
	_throw_scrap(spots, AABB(Vector3(58, 6, 4), Vector3(20, 12, 18)), Vector2(1.6, 2.9), 72)


func _build_bodies() -> void:
	for side: float in [-1.0, 1.0]:
		var sea := TownKit.body(self, Car.LAYER_SCENERY)
		var foot := Vector3(X + side * (HALF_X + 0.8), 5.0, SEA_Z)
		TownKit.add_shape(sea, TownKit.box(Vector3(2.4, 11, 2.4)), Transform3D(Basis(), foot))
	_standing_body = TownKit.body(self, Car.LAYER_SCENERY)
	for side: float in [-1.0, 1.0]:
		var foot := Vector3(X + side * (HALF_X + 0.8), 5.0, LAND_Z)
		TownKit.add_shape(_standing_body, TownKit.box(Vector3(2.4, 11, 2.4)), Transform3D(Basis(), foot))
	block(_down_body, _prop_rest, Vector3(-2.5, -2.2, -0.7), Vector3(2.5, 2.6, 0.7))
	for i in 2:
		block(_down_body, _leg_frame(i, FALL), Vector3(-0.5, -0.9, -0.9), Vector3(18.8, 1.1, 0.9))
		var g := _girder_frame(i, FALL)
		block(_down_body, g, Vector3(-0.8, -1.0, 44.0), Vector3(1.0, 1.2, 55.0))
	block(_down_body, _trolley_frame(FALL), Vector3(-8.6, -0.8, -1.7), Vector3(8.6, 3.8, 1.7))


## Tilt of the girders: they hang on for a moment, then come down like a gate.
func _tilt(i: int, t: float) -> float:
	var start := LEGS_GO + 0.35 + i * 0.1
	var k := clampf((t - start) / (SLAM + i * 0.1 - start), 0.0, 1.0)
	var a := TILT * pow(k, 2.2)
	var after := t - SLAM - i * 0.1
	if after > 0.0:
		a -= 0.022 * absf(sin(after / 0.38 * PI)) * maxf(1.0 - after / 0.76, 0.0)
	return a


func _girder_frame(i: int, t: float) -> Transform3D:
	var side := -1.0 if i == 0 else 1.0
	var a := _tilt(i, t)
	var sag: float = 0.0 if t > 0.0 else [0.0, 0.006, 0.016][_stage]
	return Transform3D(Basis(Vector3.RIGHT, a + sag), Vector3(X + side * HALF_X, HIGH, SEA_Z))


## Each landward leg folds at the knee and lies down to the west.
func _leg_frame(i: int, t: float) -> Transform3D:
	var side := -1.0 if i == 0 else 1.0
	var k := clampf((t - LEGS_GO - i * 0.12) / 1.45, 0.0, 1.0)
	var a := lerpf(PI * 0.5, PI + 0.015, pow(k, 2.0))
	var foot := Vector3(X + side * (HALF_X + 0.8), lerpf(0.6, 0.85, k), LAND_Z + (0.35 if i == 0 else -0.5) * k)
	return Transform3D(Basis(Vector3.UP, 0.05 * (1 - 2 * i) * k) * Basis(Vector3.BACK, a), foot)


func _trolley_frame(t: float) -> Transform3D:
	var run := lerpf(PARKED, JAMMED, pow(clampf((t - 1.0) / 1.55, 0.0, 1.0), 2.0))
	var a := _girder_frame(0, t)
	var b := _girder_frame(1, t)
	var p := a * Vector3(0, RAIL, run)
	var q := b * Vector3(0, RAIL, run)
	var x := (q - p).normalized()
	var z := a.basis.z.lerp(b.basis.z, 0.5).normalized()
	var turn := Basis(x, z.cross(x), z).orthonormalized()
	turn = turn * Basis(Vector3.UP, 0.05 * smoothstep(2.3, 2.7, t))
	return Transform3D(turn, (p + q) * 0.5)


func _prop_frame(t: float) -> Transform3D:
	var from := _hang(minf(t, LETS_GO))
	if t <= LETS_GO:
		return from
	var k := clampf((t - LETS_GO) / (LANDS - LETS_GO), 0.0, 1.0)
	var turn := from.basis.get_rotation_quaternion().slerp(_prop_rest.basis.get_rotation_quaternion(), k)
	# It lands on edge and rocks back.
	var rock := 0.0
	if t > LANDS:
		var u := (t - LANDS) / (FALL - LANDS)
		rock = 0.30 * sin(u * PI * 2.5) * (1.0 - u) * (1.0 - u)
	var at := TownKit.arc(from.origin, _prop_rest.origin, k, LANDS - LETS_GO, 11.0)
	return Transform3D(Basis(turn) * Basis(Vector3.RIGHT, rock), at)


## The propeller on its cable, swinging out as the trolley runs.
func _hang(t: float) -> Transform3D:
	var top := _trolley_frame(t).origin
	var swing := 0.62 * smoothstep(1.0, LETS_GO, t) + 0.03 * float(_stage) * float(t <= 0.0)
	var down := Basis(Vector3.RIGHT, -swing) * (Vector3.DOWN * DROP)
	return Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, -swing), top + down)


func _show_cracks(stage: int) -> void:
	_stage = stage
	_pose(0.0)


func _pose(t: float) -> void:
	_live = _live or (t > 0.0 and t < FALL)
	var folding := t > LEGS_GO
	var lean: float = [0.0, 0.012, 0.03][_stage]
	_frame_land.visible = not folding
	_frame_land.transform = Transform3D(
		Basis(Vector3.BACK, lean) * Basis(Vector3.RIGHT, lean * 0.5), Vector3(X, 0, LAND_Z)
	)
	# The sea-side legs are pulled over a little and stay so.
	var pull := 0.05 * smoothstep(1.2, SLAM, t)
	_frame_sea.transform = Transform3D(Basis(Vector3.RIGHT, pull), Vector3(X, 0, SEA_Z))
	for i in 2:
		_legs[i].visible = folding
		_legs[i].transform = _leg_frame(i, t)
		var g := _girder_frame(i, t)
		g.origin.z += pull * HIGH * 0.9
		_girders[i].transform = g
		_girders_bent[i].transform = g
		_girders[i].visible = t < SLAM
		_girders_bent[i].visible = not _girders[i].visible
	_ties[0].transform = Transform3D(Basis(), _girder_frame(0, t) * Vector3(HALF_X, 0, -2.5))
	var end := _girder_frame(0, t)
	_ties[1].transform = Transform3D(end.basis, end * Vector3(HALF_X, 0, 54.0))
	_trolley.transform = _trolley_frame(t)
	_prop.transform = _prop_frame(t)
	var held := t <= LETS_GO
	var hub := _hang(minf(t, LETS_GO))
	_hook.visible = held
	_cable.visible = held
	_hook.transform = hub
	var up := hub * Vector3(0, 5.0, 0)
	var top := _trolley.transform.origin
	var rope := TownKit.stretched(up, top)
	_cable.transform = rope
	_crater.visible = t > LANDS
	_crater.scale.y = clampf((t - LANDS) / 0.2, 0.02, 1.0)
	_bank.visible = t > LANDS
	_bank.position.y = lerpf(-1.0, 0.0, smoothstep(LANDS, LANDS + 0.5, t))
	_bits.visible = t > 0.0
	_tumble.set_shader_parameter(&"clock", t)
	_pose_knocked(t)


func _hazards(t: float) -> Array[Hazard]:
	var out: Array[Hazard] = []
	if t > LETS_GO and t < LANDS + 0.4:
		out.append(Hazard.new(Transform3D(Basis(), _prop.transform.origin), Vector3(2.6, 2.6, 2.6)))
	if t > 1.3 and t < SLAM + 0.2:
		for i in 2:
			out.append(Hazard.new(_girder_frame(i, t).translated_local(Vector3(0, 0, 45)), Vector3(1.0, 1.2, 10.0)))
			out.append(Hazard.new(_leg_frame(i, t).translated_local(Vector3(9.3, 0, 0)), Vector3(9.3, 1.0, 1.0)))
		out.append(Hazard.new(_trolley.transform.translated_local(Vector3.UP * 1.5), Vector3(8.6, 2.0, 1.7)))
	return out


func impacts() -> Array:
	return [
		[LEGS_GO + 1.45, Vector3(50, 1, LAND_Z), 0.6],
		[SLAM, Vector3(X, 1, LAND_Z - 1.0), 1.0],
		[LANDS, _prop_rest.origin, 0.8],
	]


func _set_down(down: bool) -> void:
	_start_clock(down)
	TownKit.enable(_standing_body, not down)
	TownKit.enable(_down_body, down)


func _on_cracked(piece: int, stage: int) -> void:
	if piece == index:
		for side: float in [-1.0, 1.0]:
			var at := Vector3(X + side * HALF_X, 1.0, LAND_Z)
			Fx.sparks(get_parent(), at, 22)
			_puff(at, 0.8 + 0.3 * stage, 10)


func _on_falling(piece: int) -> void:
	if piece == index:
		for side: float in [-1.0, 1.0]:
			Fx.sparks(get_parent(), Vector3(X + side * HALF_X, 7.0, LAND_Z), 26)


func _on_impact(piece: int, at: Vector3, strength: float) -> void:
	if piece != index:
		return
	for k: float in [-7.0, -2.0, 2.0, 7.0] if strength > 0.9 else [-1.5, 1.5]:
		_puff(at + Vector3(k, -0.3, 0), 1.1 + strength, 11)
	Fx.sparks(get_parent(), at, 20)
