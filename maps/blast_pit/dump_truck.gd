class_name DumpTruck
extends FairPiece
## Piece C. The giant dump truck loses its brakes, runs backwards across the infield, trips
## on the edge of the low road and goes over on its side, load and all, across half of it.

const MODEL := "truck"
const S := 268.0
## Metres across the road of its centre line when it trips; it is this wide and this high.
const TRIP := 10.2
const HALF_WIDE := 3.3
const RUN := 16.5
## Which way it is pointing where it was parked.
const PARKED := Vector3(0.55, 0, -0.83)
const ROLLS := 2.1
const LANDS := 3.35
const FALL := 4.3
const FROM_S := 259.5
const TO_S := 276.5
const KEEP := -0.1
const AXLES := [
	[Vector3(-2.55, 1.62, -3.3), 1.0], [Vector3(2.55, 1.62, -3.3), 1.0], [Vector3(-2.75, 1.62, 2.9), 1.0],
	[Vector3(2.75, 1.62, 2.9), 1.0], [Vector3(-1.4, 1.62, 2.9), 1.0], [Vector3(1.4, 1.62, 2.9), 1.0]
]

var _line: TrackLine
var _truck: Node3D
var _load: MeshInstance3D
var _wheels: Array[MeshInstance3D] = []
var _chocks: Array[MeshInstance3D] = []
var _heap: MeshInstance3D
var _body: AnimatableBody3D
var _down_body: StaticBody3D
var _end := Vector3.ZERO
var _facing := Vector3.ZERO


func setup(map: BlastPit) -> void:
	index = 2
	title = "Dump Truck"
	fall_seconds = FALL
	_line = map.routes.main
	_end = _line.point(S, TRIP)
	_facing = -_line.tangent(S)
	_facing.y = 0.0
	_facing = _facing.normalized()
	var parked := _place(0.0)
	badge_standing = parked.origin + Vector3.UP * 8.0
	badge_down = _line.point(S, 4.0) + Vector3.UP * 8.0
	for q: Vector2 in [
		Vector2(260.5, 9.0), Vector2(260.5, -0.6), Vector2(268, -1.6), Vector2(275.5, -0.6), Vector2(275.5, 9.0)
	]:
		var p := _line.point(q.x, q.y)
		landing_zone.append(Vector2(p.x, p.z))
	for q: Vector2 in [Vector2(-3.4, -5), Vector2(3.4, -5)]:
		var p := parked * Vector3(q.x, 0, q.y)
		path_zone.append(Vector2(p.x, p.z))
	for q: Vector2 in [Vector2(263, 9.2), Vector2(273, 9.2)]:
		var p := _line.point(q.x, q.y)
		path_zone.append(Vector2(p.x, p.z))
	map.routes.add_stretch(FROM_S - 2.5, TO_S + 2.5, 4).lat_max = KEEP
	_build_art()
	_build_bodies()
	_build_bits()
	Bus.piece_impact.connect(_on_impact)
	Bus.piece_falling.connect(_on_falling)
	Bus.piece_cracked.connect(_on_cracked)


static func part_of(id: String) -> Mesh:
	return TownKit.mesh(BlastPit.MODELS % MODEL, id)


func _build_art() -> void:
	_truck = Node3D.new()
	add_child(_truck)
	for id: String in ["chassis", "tub"]:
		TownKit.place(_truck, part_of(id), Transform3D.IDENTITY)
	_load = TownKit.place(_truck, part_of("load"), Transform3D.IDENTITY)
	for a: Array in AXLES:
		_wheels.append(TownKit.place(_truck, part_of("wheel"), Transform3D(Basis(), a[0])))
	var parked := _place(0.0)
	var wedge := TownKit.mesh(BlastPit.MODELS % "yard", "chock")
	for x: float in [-2.75, 2.75]:
		var at := parked * Transform3D(Basis(Vector3.UP, PI), Vector3(x, 0.0, 4.75))
		_chocks.append(TownKit.place(self, wedge, at))
	var heaped := Transform3D(Basis.looking_at(_line.right(S)), _line.point(S + 1.0, 1.9))
	var spill := FairPiece.mound(Vector3(6.4, 0.75, 2.6), 21)
	_heap = TownKit.place(self, spill, heaped, MatLib.get_material(&"pit_ground"))


func _build_bodies() -> void:
	_body = AnimatableBody3D.new()
	_body.sync_to_physics = false
	_body.collision_layer = Car.LAYER_SCENERY
	_body.collision_mask = 0
	_body.set_meta(&"fade", _truck)
	_truck.add_child(_body)
	TownKit.add_shape(_body, TownKit.box(Vector3(6.6, 5.0, 11.4)), Transform3D(Basis(), Vector3(0, 3.3, 0.2)))
	# Down, a wedge at each end turns cars out toward the open half.
	_down_body = TownKit.body(self, Car.LAYER_SCENERY)
	_down_body.set_meta(&"fade", _truck)
	var block := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for q: Vector2 in [
		Vector2(258.6, 6.8), Vector2(262.6, KEEP + 1.0), Vector2(264.0, KEEP + 0.35), Vector2(272.5, KEEP + 0.35),
		Vector2(274.0, KEEP + 1.0), Vector2(277.4, 6.8), Vector2(276.0, 9.0), Vector2(260.0, 9.0)
	]:
		points.append(_line.point(q.x, q.y))
		points.append(_line.point(q.x, q.y) + Vector3.UP * 5.0)
	block.points = points
	TownKit.add_shape(_down_body, block)


func _build_bits() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	_tumble = TownKit.tumbling("boulder", Vector3(1.22, 1.06, 0.90))
	_bits = Node3D.new()
	add_child(_bits)
	var lists := [[], [], [], []]
	for i in 300:
		var s := S + rng.randfn(1.0, 3.8)
		var lat := rng.randf_range(-4.5, 1.6) if i % 5 == 0 else rng.randf_range(-0.2, 3.6)
		var inside := lat < KEEP
		var p := _line.point(s, lat)
		p.y = 0.12 if inside else 0.15 + rng.randf() * 0.75 * clampf(lat / 1.6, 0.0, 1.0)
		var from := _line.point(s + rng.randf_range(-1, 1), 4.5 + rng.randf_range(-1.0, 1.0))
		from.y = rng.randf_range(2.5, 5.0)
		var size := rng.randf_range(0.3, 0.7) if inside else rng.randf_range(0.8, 2.3)
		TownKit.add_bit(lists[i % 4], rng, p, from, rng.randf_range(2.75, 3.2), rng.randf_range(0.45, 0.8), size)
	for k in 4:
		TownKit.scatter(Landslide.part_of("chip_%d" % k), lists[k], _bits, _tumble)


## Where it stands, on its wheels, `t` seconds into its run.
func _place(t: float) -> Transform3D:
	var u := clampf(t / ROLLS, 0.0, 1.0)
	var gone := u * u
	var from := PARKED.normalized()
	var to := _facing
	# Straight back at first, then round in line with the road.
	var a := _end + from * RUN
	var corner := _end + to * 5.5 + from * 1.0
	var p := a.lerp(corner, gone).lerp(corner.lerp(_end, gone), gone)
	var face := from.slerp(to, smoothstep(0.35, 1.0, gone))
	return Transform3D(Basis.looking_at(face), Vector3(p.x, 0.0, p.z))


func reaches(p: Vector3) -> float:
	var on := _line.project(p)
	if on.x > FROM_S and on.x < TO_S + 1.0 and on.y > 5.0 and on.y < 15.0:
		return ROLLS - 0.15
	return INF


func _pose(t: float) -> void:
	_live = _live or (t > 0.0 and t < FALL)
	var at := _place(t)
	var tip := clampf((t - ROLLS) / (LANDS - ROLLS), 0.0, 1.0)
	var angle := PI * 0.5 * pow(tip, 2.3)
	if t > LANDS:
		var after := t - LANDS
		angle -= absf(sin(after * 7.5)) * 0.045 * maxf(1.0 - after * 1.6, 0.0)
	if t <= 0.0:
		# Each charge lets it down on its springs and off its chocks a little.
		at.origin -= at.basis.z * -0.16 * _stage
		at = at * Transform3D(Basis(Vector3.BACK, 0.02 * _stage), Vector3.ZERO)
	if angle > 0.0:
		# Over the outer edge of its wheels; its left or right side is whichever faces the road.
		var toward := -_line.right(S)
		var edge := at.origin + toward * HALF_WIDE
		var turn := Basis(Vector3.UP.cross(toward).normalized(), angle)
		at = Transform3D(turn * at.basis, edge + turn * (at.origin - edge))
		at.origin += toward * 0.35 * smoothstep(0.0, 1.0, tip)
	_truck.transform = at
	var rolled := RUN * pow(clampf(t / ROLLS, 0.0, 1.0), 2.0) / 1.62
	var spun := rolled + 5.0 * (1.0 - exp(-maxf(t - ROLLS, 0.0) * 1.2))
	for i in _wheels.size():
		_wheels[i].transform = Transform3D(Basis(Vector3.RIGHT, spun), AXLES[i][0])
	for i in _chocks.size():
		var home := _place(0.0) * Transform3D(Basis(Vector3.UP, PI), Vector3(-2.75 + 5.5 * i, 0.0, 4.75))
		var k := clampf(t / 0.7, 0.0, 1.0)
		var out := home.basis.x * (1.7 if i == 0 else -1.7) * k
		_chocks[i].transform = Transform3D(Basis(Vector3.UP, k * 2.0) * home.basis, home.origin + out)
	_load.visible = t < 2.95
	_heap.visible = t > 2.9
	_heap.scale.y = clampf((t - 2.9) / 0.5, 0.02, 1.0)
	_bits.visible = t > 0.0
	_tumble.set_shader_parameter(&"clock", t)
	_pose_knocked(t)


func _show_cracks(stage: int) -> void:
	_stage = stage
	_pose(0.0)


func _hazards(t: float) -> Array[Hazard]:
	var out: Array[Hazard] = []
	if t < 0.15 or t > LANDS + 0.25:
		return out
	var at := _truck.transform
	out.append(Hazard.new(at.translated_local(Vector3(0, 3.1, 0)), Vector3(3.1, 3.0, 5.7)))
	if t > 3.0:
		var rocks := _line.point(S, 0.6) + Vector3.UP
		out.append(Hazard.new(Transform3D(Basis.looking_at(_line.tangent(S)), rocks), Vector3(1.2, 1.2, 5.5)))
	return out


func _physics_process(dt: float) -> void:
	super(dt)
	if state == State.FALLING:
		# Tyres and brakes dragging, louder as it gathers way, cut short when it goes over.
		var pace := clampf(_t / ROLLS, 0.0, 1.0) * float(_t < LANDS)
		Sfx.loop_on(_truck, &"slide", pace * 0.8, 0.65 + 0.3 * pace)


func impacts() -> Array:
	return [
		[ROLLS, _line.point(S, 7.5) + Vector3.UP * 0.5, 0.4], [LANDS, _line.point(S, 2.5) + Vector3.UP * 0.5, 1.0],
		[LANDS + 0.42, _line.point(S + 3.0, 2.5) + Vector3.UP * 0.5, 0.35]
	]


func _set_down(down: bool) -> void:
	_start_clock(down)
	TownKit.enable(_body, not down)
	TownKit.enable(_down_body, down)


func _puff(at: Vector3, size: float, amount: int) -> void:
	Fx.dust(get_parent(), at, size, Color(0.76, 0.62, 0.46, 0.42), amount)


func _on_cracked(piece: int, stage: int) -> void:
	if piece == index:
		var at := _place(0.0)
		Fx.sparks(get_parent(), at * Vector3(2.7, 0.6, 4.4), 10 + 8 * stage)
		_puff(at * Vector3(0, 0.5, 4.5), 0.8, 10)


func _on_falling(piece: int) -> void:
	if piece == index:
		_puff(_place(0.0) * Vector3(0, 0.4, 4.5), 1.1, 12)


func _on_impact(piece: int, at: Vector3, strength: float) -> void:
	if piece != index:
		return
	if strength > 0.9:
		Fx.sparks(get_parent(), at, 30)
	for k: float in [-5.0, 0.0, 5.0]:
		_puff(at + _line.tangent(S) * k, 0.8 + strength, 11)
