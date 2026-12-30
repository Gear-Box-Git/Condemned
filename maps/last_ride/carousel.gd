class_name Carousel
extends FairPiece
## Piece C. The carousel winds up, tears off its bearing, waltzes across the middle of the
## map and digs itself into the left loop, its deck over the inner lane.

const HOME := Vector3(48, 0, -11)
const REST := Vector3(-27.5, 0.62, 13.3)
const DECK := 6.6
const TILT := 0.16
const FREE := 1.3
const LANDS := 6.0
const FALL := 6.7
const TURNS := 5.4
## Metres of lap it narrows, and what is left of the inner lane.
const FROM_S := 229.0
const TO_S := 249.0
const KEEP := 1.2
## Horses it throws off: when, then where they end up and how they lie.
const THROWN := [
	[2.3, Vector3(28.5, 0.3, 1.5), Vector3(1.5, 0.4, 0)],
	[3.2, Vector3(4.5, 0.3, 14.5), Vector3(-1.45, 2.0, 0.1)],
	[4.1, Vector3(-9.0, 0.28, -1.5), Vector3(1.4, 4.0, 0.2)],
	[4.9, Vector3(-20.0, 0.3, 3.2), Vector3(-1.5, 1.0, 0)],
	[5.7, Vector3(-37.2, 0.3, 14.5), Vector3(1.5, 5.2, 0)],
	[5.8, Vector3(-32.6, 0.32, 5.0), Vector3(1.3, 3.0, 0.4)]
]

var _line: TrackLine
var _ride: MeshInstance3D
var _broken: MeshInstance3D
var _stub: MeshInstance3D
var _heap: MeshInstance3D
var _horses: Array[MeshInstance3D] = []
var _standing_body: StaticBody3D
var _down_body: StaticBody3D


func setup(map: GameMap) -> void:
	index = 2
	title = "Carousel"
	fall_seconds = FALL
	_line = map.routes.main
	badge_standing = HOME + Vector3.UP * 7.0
	badge_down = REST + Vector3.UP * 6.0
	for i in 20:
		landing_zone.append(Vector2(REST.x, REST.z + 0.6) + Vector2.from_angle(TAU * i / 20.0) * 8.0)
	var way := Vector2(REST.x - HOME.x, REST.z - HOME.z).normalized()
	var side := way.orthogonal() * 7.0
	var a := Vector2(HOME.x, HOME.z)
	var b := Vector2(REST.x, REST.z)
	path_zone = PackedVector2Array([a + side, b + side, b - side, a - side])
	map.routes.add_stretch(FROM_S, TO_S, 4).lat_max = KEEP
	_build_art()
	_build_bodies()
	Bus.piece_impact.connect(_on_impact)
	Bus.piece_falling.connect(_on_falling)
	Bus.piece_cracked.connect(_on_cracked)


func _way(t: float) -> float:
	return smoothstep(FREE - 0.5, LANDS + 0.5, t) if t < LANDS else 1.0


## Where the ride is at t. Its origin is the ground under its middle.
func ride_at(t: float) -> Transform3D:
	if t <= 0.0:
		var lean: float = [0.0, 0.03, 0.075][_stage]
		var tip := Basis(Vector3(0.6, 0, 0.8), lean) * Basis(Vector3.UP, _stage * 0.35)
		return Transform3D(tip, HOME + Vector3.UP * (0.02 + lean * 3.2))
	# Turning speed climbs, holds, and dies as it digs in.
	var turn := _stage * 0.35 + TURNS * TAU * (smoothstep(-0.6, LANDS + 0.4, t) - smoothstep(-0.6, LANDS + 0.4, 0.0))
	var k := _way(t)
	var p := HOME.lerp(Vector3(REST.x, 0, REST.z), k)
	var sway := Vector3(REST.z - HOME.z, 0, HOME.x - REST.x).normalized()
	p += sway * sin(k * TAU) * 1.1
	# A coin's wobble: the low side runs round faster and faster.
	var circling := t * 2.6 + 0.25 * t * t
	var free := smoothstep(FREE - 0.3, FREE + 0.8, t)
	var settle := smoothstep(LANDS - 0.7, LANDS, t)
	var lean := lerpf(0.075, 0.12, free) * (1.0 - settle)
	var tip := Basis(Vector3(cos(circling), 0, sin(circling)), lean) * Basis(Vector3.RIGHT, TILT * settle)
	if t > LANDS:
		var u := (t - LANDS) / (FALL - LANDS)
		tip = Basis(Vector3.RIGHT, 0.045 * sin(u * TAU) * (1.0 - u)) * tip
	p.y = lerpf(DECK * lean - 0.3 * free, REST.y, settle)
	return Transform3D(tip * Basis(Vector3.UP, turn), p)


func reaches(p: Vector3) -> float:
	if Vector2(p.x - REST.x, p.z - REST.z).length() < 9.6:
		return LANDS - 0.3
	var t := FREE
	while t < LANDS:
		var at := ride_at(t).origin
		if Vector2(p.x - at.x, p.z - at.z).length() < 7.6:
			return t
		t += 0.05
	return INF


func _build_art() -> void:
	TownKit.place(self, part("carousel", "plinth"), Transform3D(Basis(), HOME + Vector3.DOWN * 0.02))
	_stub = TownKit.place(self, part("carousel", "stub"), Transform3D(Basis(), HOME))
	_ride = TownKit.place(self, part("carousel", "ride"), Transform3D.IDENTITY)
	_broken = TownKit.place(self, part("carousel", "ride_broken"), Transform3D.IDENTITY)
	_broken.set_instance_shader_parameter(&"alive", 0.6)
	for i in THROWN.size():
		_horses.append(TownKit.place(self, part("carousel", "horse_a" if i % 2 else "horse_b"), Transform3D.IDENTITY))
	# Earth it ploughed up, and what holds its high side off the ground.
	_heap = TownKit.place(
		self,
		mound(Vector3(7.4, 1.7, 4.6), 9, Color(0.72, 0.62, 0.55)),
		Transform3D(Basis(Vector3.UP, 0.1), REST * Vector3(1, 0, 1) + Vector3(0, 0, -4.6)),
		MatLib.get_material(&"dirt")
	)
	_tumble = TownKit.tumbling("wood_boards", Vector3(1.25, 0.85, 0.65))
	_bits = Node3D.new()
	add_child(_bits)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var lists := {"plank_1": [], "plank_3": []}
	for i in 380:
		var late := i % 5 < 3
		var t0 := LANDS - rng.randf() * 0.4 if late else rng.randf_range(FREE, LANDS)
		var at := ride_at(t0).origin
		var a := rng.randf() * TAU
		var r := DECK + absf(rng.randfn(0.0, 1.8)) if late else rng.randf() * 7.0
		var p := Vector3(at.x + cos(a) * r, 0.05, at.z + sin(a) * r)
		var from := Vector3(at.x + cos(a) * 5.5, rng.randf_range(0.5, 4.5), at.z + sin(a) * 5.5)
		TownKit.add_bit(
			lists["plank_1" if i % 6 == 0 else "plank_3"], rng, p, from, t0, rng.randf_range(0.5, 1.0), 0.8
		)
	for id: String in lists:
		TownKit.scatter(part("coaster", id), lists[id], _bits, _tumble)


func _build_bodies() -> void:
	_standing_body = TownKit.body(self, Car.LAYER_SCENERY)
	_down_body = TownKit.body(self, Car.LAYER_SCENERY)
	for pair: Array in [[_standing_body, HOME], [_down_body, REST * Vector3(1, 0, 1)]]:
		var disc := CylinderShape3D.new()
		disc.radius = DECK
		disc.height = 4.0
		TownKit.add_shape(pair[0], disc, Transform3D(Basis(), (pair[1] as Vector3) + Vector3.UP * 2.0))
	_standing_body.set_meta(&"fade", _ride)
	_down_body.set_meta(&"fade", _broken)


func _pose(t: float) -> void:
	_live = _live or (t > 0.0 and t < FALL)
	var hit := t >= LANDS - 0.25
	_ride.visible = not hit
	_broken.visible = hit
	var at := ride_at(t)
	_ride.transform = at
	_broken.transform = at
	_ride.set_instance_shader_parameter(&"alive", 0.6 if t > 0.0 else [1.0, 0.85, 0.6][_stage])
	_stub.visible = t > FREE - 0.2
	_heap.visible = t > LANDS - 0.9
	_heap.scale.y = clampf((t - LANDS + 0.9) / 0.9, 0.02, 1.0)
	for i in _horses.size():
		var h: Array = THROWN[i]
		var start: float = h[0]
		_horses[i].visible = t > start
		var turn: Vector3 = h[2]
		var rest := Transform3D(
			Basis(Vector3.UP, turn.y) * Basis(Vector3.BACK, turn.x) * Basis(Vector3.RIGHT, turn.z), h[1]
		)
		var gone := ride_at(minf(t, start))
		var from := Transform3D(gone.basis, gone * Vector3(5.35, 2.2, 0.0))
		_horses[i].transform = Coaster._throw(from, rest, start, 0.9, t, 14.0)
	_bits.visible = t > 0.0
	_tumble.set_shader_parameter(&"clock", t)
	_pose_knocked(t)


func _show_cracks(stage: int) -> void:
	_stage = stage
	_pose(0.0)


func _hazards(t: float) -> Array[Hazard]:
	var out: Array[Hazard] = []
	if t < FREE or t > LANDS + 0.1:
		return out
	var at := ride_at(t).origin + Vector3.UP * 2.0
	for turn: float in [0.0, PI * 0.25]:
		out.append(Hazard.new(Transform3D(Basis(Vector3.UP, turn), at), Vector3(4.7, 3.0, 4.7)))
	return out


func impacts() -> Array:
	return [
		[FREE, HOME + Vector3.UP * 0.5, 0.45],
		[LANDS, REST + Vector3(0, 0.4, 3.0), 1.0],
	]


## Its deck grinds over the ground all the way across.
func _physics_process(dt: float) -> void:
	super(dt)
	var grind := 0.0
	if state == State.FALLING and _t > FREE:
		grind = 0.8 * (1.0 - smoothstep(LANDS - 0.4, FALL, _t))
	Sfx.loop_on(_ride, &"slide", grind, 0.9 + 0.25 * grind)


func _set_down(down: bool) -> void:
	_start_clock(down)
	TownKit.enable(_standing_body, not down)
	TownKit.enable(_down_body, down)


func _puff(at: Vector3, size: float, amount: int) -> void:
	Fx.dust(get_parent(), at, size, Color(0.52, 0.42, 0.34, 0.45), amount)


func _on_cracked(piece: int, stage: int) -> void:
	if piece == index:
		_puff(HOME + Vector3(5.0, 0.4, 4.0), 0.7 + 0.3 * stage, 10)
		Fx.sparks(get_parent(), HOME + Vector3(0, 5.0, 0), 20)


func _on_falling(piece: int) -> void:
	if piece == index:
		Fx.sparks(get_parent(), HOME + Vector3(0, 1.0, 2.0), 26)


func _on_impact(piece: int, at: Vector3, strength: float) -> void:
	if piece != index:
		return
	Fx.sparks(get_parent(), at, int(24 * strength))
	if strength < 0.9:
		_puff(at, 1.4, 12)
		return
	for i in 6:
		var a := TAU * i / 6.0
		_puff(REST + Vector3(cos(a) * 6.0, 0.2, sin(a) * 6.0), 1.7, 10)
