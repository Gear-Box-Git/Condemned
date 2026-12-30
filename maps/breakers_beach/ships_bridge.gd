class_name ShipsBridge
extends BeachPiece
## Piece A. The bridge block breaks loose, slides across the deck, goes over the side and
## ploughs through the sand until its wheelhouse hangs over the inside of the lower road.

const HOME := Vector3(-37.0, 12.4, -17.6)
const FALL := 4.9
const HITS := 3.15
## Where along the lap the wheelhouse roof ends up, and how far across the road.
const ROAD_X := -27.5
const ROOF_LAT := 2.2
const ROOF := 14.75
## The lane it leaves.
const KEEP := 1.5
## Time, then share of the way across from deck to rest, height, tilt in degrees.
const KEYS := [
	[0.0, 0.0, 12.4, 0.0],
	[0.7, 0.015, 12.4, 1.0],
	[1.6, 0.24, 12.35, 6.0],
	[2.2, 0.40, 11.6, 24.0],
	[2.75, 0.53, 8.7, 58.0],
	[3.15, 0.62, 5.0, 86.0],
	[3.4, 0.69, 5.15, 88.0],
	[3.9, 0.87, 4.35, 91.0],
	[4.6, 0.99, 4.1, 92.6],
	[4.9, 1.0, 4.05, 92.6]
]
## The crushed block in its own metres: from, to.
const BLOCKS := [
	[Vector3(-10, -0.3, -6.5), Vector3(10, 5.8, 5.2)],
	[Vector3(-9.2, 5.8, -5.6), Vector3(8.4, 11.6, 5.0)],
	[Vector3(-1.4, 11.6, -4.7), Vector3(7.3, 14.9, 5.0)]
]

var s := 0.0

var _line: TrackLine
var _rest := Transform3D.IDENTITY
var _yaw := 0.0
var _whole: MeshInstance3D
var _bent: MeshInstance3D
var _furrow: MeshInstance3D
## What it tears open in the deck.
var _scar: MeshInstance3D
var _banks: Array[MeshInstance3D] = []
var _down_body: StaticBody3D


func setup(map: GameMap, glass: SeeThrough) -> void:
	index = 0
	title = "Ship's bridge"
	fall_seconds = FALL
	_line = map.routes.main
	s = _line.project(Vector3(ROAD_X, 0, 35)).x
	var right := _line.right(s)
	# It lies with its top toward the road: local up runs across the road, local +Z is down.
	_yaw = atan2(-right.x, -right.z)
	var foot := _line.point(s, ROOF_LAT + ROOF) - _line.tangent(s) * -2.6
	_rest = Transform3D(Basis(), foot)
	_rest = _frame(FALL)
	badge_standing = HOME + Vector3(0, 9.0, 7.5)
	badge_down = _line.point(s, 11.0) + Vector3.UP * 10.0
	for p: Vector2 in [
		Vector2(-12, KEEP - 0.4),
		Vector2(9, KEEP - 0.4),
		Vector2(13, 9),
		Vector2(13, 18),
		Vector2(-14, 18),
		Vector2(-14, 9)
	]:
		var at := _line.point(s + p.x, p.y)
		landing_zone.append(Vector2(at.x, at.z))
	path_zone = PackedVector2Array([Vector2(-46, -2), Vector2(-26, -2), Vector2(-20, 14), Vector2(-40, 14)])
	map.routes.add_stretch(s - 14.0, s + 14.0, 1).lat_max = KEEP
	_whole = TownKit.place(self, art("bridge", "bridge"), Transform3D(Basis(), HOME))
	_bent = TownKit.place(self, art("bridge", "bridge_bent"), _rest)
	# As wide as the deck under it, so the two dissolve together.
	glass.watch(_whole, [AABB(Vector3(-20, -1.6, -8), Vector3(38, 22, 16))])
	glass.watch(_bent, [AABB(Vector3(-10, -0.3, -6.5), Vector3(20, 15.2, 11.5))])
	var hole := Vector3(HOME.x, 0, HOME.z)
	_scar = TownKit.place(self, art("ship", "scar"), Transform3D(Basis(), hole))
	glass.watch(_scar, [AABB(Vector3(-18, ShipHull.DECK - 1.6, -15), Vector3(36, 3.2, 30))])
	_build_sand()
	_build_body()
	Bus.piece_impact.connect(_on_impact)
	Bus.piece_falling.connect(_on_falling)
	Bus.piece_cracked.connect(_on_cracked)


func _frame(t: float) -> Transform3D:
	var k := keyed(KEYS, 1, t)
	var at := HOME.lerp(_rest.origin, k)
	at.x = lerpf(HOME.x, _rest.origin.x, smoothstep(0.2, 1.0, k))
	at.y = keyed(KEYS, 2, t)
	var turn := Basis(Vector3.UP, _yaw * smoothstep(0.3, 1.0, k))
	var tip := deg_to_rad(keyed(KEYS, 3, t))
	# It comes to rest on one shoulder.
	var roll := (
		-0.13 * smoothstep(0.55, 1.0, k)
		+ 0.03 * sin(t * 5.0) * smoothstep(0.2, 1.0, t) * (1.0 - smoothstep(2.0, 3.0, t))
	)
	return Transform3D(turn * Basis(Vector3.RIGHT, tip) * Basis(Vector3.BACK, roll), at)


func _build_sand() -> void:
	# The furrow it ploughed, and the wave of sand it stopped behind.
	var from := Vector3(-34, 0, 6)
	var way := _rest.origin - from
	way.y = 0.0
	_furrow = TownKit.place(
		self,
		mound(Vector3(12.0, 1.0, way.length() * 0.8), 9, Color(1, 1, 0)),
		Transform3D(Basis(Vector3.UP, atan2(way.x, way.z)), from + way * 0.55),
		dug_sand()
	)
	var path := PackedVector2Array(
		[
			Vector2(s - 22.0, 11.0),
			Vector2(s - 13.0, 5.6),
			Vector2(s - 7.0, KEEP + 1.4),
			Vector2(s + 6.0, KEEP + 1.2),
			Vector2(s + 13.0, 7.0)
		]
	)
	_banks.append(TownKit.place(self, TownKit.bank(_line, path, 1.5, 0.75), Transform3D.IDENTITY, dug_sand()))
	_down_body = TownKit.body(self, Car.LAYER_SCENERY)
	TownKit.bank_wall(_line, path, _down_body)
	var spots := PackedVector3Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	for i in 260:
		var p := _line.point(
			s + rng.randfn(0.0, 9.0), rng.randf_range(-5.0, 5.0) if i % 4 == 0 else rng.randf_range(2.0, 26.0)
		)
		p.y = 0.06
		spots.append(p)
	_throw_scrap(spots, AABB(Vector3(-38, 1, 2), Vector3(20, 7, 14)), Vector2(HITS - 0.2, HITS + 1.1), 32)


func _build_body() -> void:
	for b: Array in BLOCKS:
		block(_down_body, _rest, b[0], b[1])


func _show_cracks(stage: int) -> void:
	_stage = stage
	_pose(0.0)


func _pose(t: float) -> void:
	_live = _live or (t > 0.0 and t < FALL)
	var at := _frame(t)
	if t <= 0.0:
		# Charges at its foot: it lists toward the beach, and shifts.
		var lean: float = [0.0, 0.022, 0.055][_stage]
		at = Transform3D(
			Basis(Vector3.RIGHT, lean) * Basis(Vector3.BACK, lean * 0.4), HOME + Vector3(0, -lean * 3.0, lean * 16.0)
		)
	_whole.transform = at
	_bent.transform = at
	_whole.visible = t < HITS
	_bent.visible = not _whole.visible
	_scar.visible = t > 0.6
	var up := clampf((t - HITS) / 1.3, 0.0, 1.0)
	_furrow.visible = up > 0.0
	_furrow.scale.y = maxf(up, 0.02)
	for b in _banks:
		b.visible = t > HITS + 0.5
		b.position.y = lerpf(-1.2, 0.0, smoothstep(HITS + 0.5, FALL - 0.3, t))
	_bits.visible = t > 0.0
	_tumble.set_shader_parameter(&"clock", t)
	_pose_knocked(t)


func _hazards(t: float) -> Array[Hazard]:
	var out: Array[Hazard] = []
	if t < 2.6 or t > FALL - 0.1:
		return out
	var at := _frame(t)
	for b: Array in BLOCKS:
		var half: Vector3 = (b[1] - b[0]) * 0.5
		out.append(Hazard.new(at.translated_local((b[0] + b[1]) * 0.5), half))
	return out


func impacts() -> Array:
	var first := _frame(HITS)
	return [
		[1.9, Vector3(HOME.x, 12.0, -3.0), 0.4],
		[HITS, first * Vector3(0, 7, 5.0), 1.0],
		[HITS + 0.85, _line.point(s, 4.0) + Vector3.UP, 0.55],
	]


func _set_down(down: bool) -> void:
	_start_clock(down)
	TownKit.enable(_down_body, down)


func _on_cracked(piece: int, stage: int) -> void:
	if piece == index:
		Fx.sparks(get_parent(), HOME + Vector3(-4.0 + 6.0 * stage, 0.4, 6.8), 24)
		_puff(HOME + Vector3(3.0 * stage, 0.3, 7.0), 1.0, 12)


func _on_falling(piece: int) -> void:
	if piece == index:
		for x: float in [-7.0, 0.0, 7.0]:
			_puff(HOME + Vector3(x, 0.4, 6.0), 1.1, 9)
			Fx.sparks(get_parent(), HOME + Vector3(x, 0.3, 6.6), 18)


func _on_impact(piece: int, at: Vector3, strength: float) -> void:
	if piece != index:
		return
	for k: float in [-8.0, -2.5, 2.5, 8.0]:
		_puff(at + Vector3(k, -0.5, 0), 1.2 + strength, 11)
