class_name Conveyor
extends FairPiece
## Piece B. The conveyor bridge breaks over the low road. The far half drops flat across the
## outer lane, the near half comes down on top of it, and there is just room to duck under
## on the infield side.

const MODEL := "conveyor"
## Length of one section of truss, as built.
const SEG := 7.736
## Where the line of the bridge meets the edge of the bench, and which way it runs.
const TOP_END := Vector2(66.0, -56.0)
const PER_Z := -0.19643
const BREAK_Z := 32.0
const BREAK_Y := 6.8
const DROP := 0.1843
const NEAR_DOWN: Array[float] = [0.20, 0.235, 0.29, 0.355, 0.42]
const FAR_DOWN: Array[float] = [-0.04, -0.10, -0.17]
## The far half slides this much back under the near one.
const SLIP := 0.75
const S := 200.5
const FROM_S := 194.0
const TO_S := 208.0
const KEEP := -0.9
const FALL := 3.2

var _line: TrackLine
var _way := Vector3.ZERO
var _near: Array[Node3D] = []
var _far: Array[Node3D] = []
var _loads: Array[MeshInstance3D] = []
var _torn: Array[MeshInstance3D] = []
var _hanging: MeshInstance3D
var _leg_b: MeshInstance3D
var _leg_b_bent: MeshInstance3D
var _leg_c: MeshInstance3D
var _heap: MeshInstance3D
var _hinge := Vector3.ZERO
var _far_end := Vector3.ZERO
var _standing_body: StaticBody3D
var _down_body: StaticBody3D


func setup(map: BlastPit) -> void:
	index = 1
	title = "Conveyor"
	fall_seconds = FALL
	_line = map.routes.main
	_way = Vector3(PER_Z, 0, 1).normalized()
	_hinge = _deck(BREAK_Z) - _direction(DROP) * SEG * 5.0
	_far_end = _deck(BREAK_Z) + _direction(DROP) * SEG * 3.0
	badge_standing = _deck(BREAK_Z - 3.0) + Vector3.UP * 4.5
	badge_down = _deck(BREAK_Z) * Vector3(1, 0, 1) + Vector3.UP * 5.0
	var side := _way.cross(Vector3.UP) * 3.2
	for q: Vector2 in [Vector2(1, 26.5), Vector2(1, 53), Vector2(-1, 53), Vector2(-1, 26.5)]:
		var p := _deck(q.y) + side * q.x
		landing_zone.append(Vector2(p.x, p.z))
	map.routes.add_stretch(FROM_S, TO_S, 2).lat_min = KEEP
	_build_standing()
	_build_moving()
	_build_bodies()
	_build_bits()
	Bus.piece_impact.connect(_on_impact)
	Bus.piece_falling.connect(_on_falling)
	Bus.piece_cracked.connect(_on_cracked)


## Underside of the bridge at world z, while it stands.
func _deck(z: float) -> Vector3:
	return Vector3(
		TOP_END.x + PER_Z * (z - TOP_END.y), BREAK_Y + (BREAK_Z - z) * tan(DROP) / _way.z, z
	)


## Along the bridge, dipping by `angle`.
func _direction(angle: float) -> Vector3:
	return _way * cos(angle) + Vector3.DOWN * sin(angle)


func _along(at: Vector3, angle: float) -> Transform3D:
	var z := _direction(angle)
	var x := Vector3.UP.cross(z).normalized()
	return Transform3D(Basis(x, z.cross(x), z), at)


static func part_of(id: String) -> Mesh:
	return TownKit.mesh(BlastPit.MODELS % MODEL, id)


func _section(at: Transform3D, k: int, loose: bool) -> Node3D:
	var node := Node3D.new()
	add_child(node)
	node.transform = at
	TownKit.place(node, part_of("seg"), Transform3D.IDENTITY)
	var rocks := TownKit.place(node, part_of("load_%d" % (k % 3)), Transform3D.IDENTITY)
	if loose:
		_loads.append(rocks)
	return node


func _foot(at: Vector3) -> Transform3D:
	return Transform3D(Basis.looking_at(-_way), Vector3(at.x, 0, at.z))


func _build_standing() -> void:
	var fixed := Node3D.new()
	add_child(fixed)
	for k in 5:
		var node := _section(_along(_hinge - _direction(DROP) * SEG * (5 - k), DROP), k, false)
		node.reparent(fixed)
	var top := _hinge - _direction(DROP) * SEG * 5.0
	TownKit.place(fixed, part_of("head"), Transform3D(Basis.looking_at(-_way), Vector3(top.x, 21.0, top.z)))
	TownKit.place(self, part_of("trestle_a"), _foot(_hinge))
	_heap = TownKit.place(self, part_of("heap"), Transform3D(Basis.from_scale(Vector3(1, 0.86, 1)), _far_foot()))
	# High over the ledge road it only ever hides a car from the lens.
	var body := TownKit.body(self, Car.LAYER_SCENERY)
	body.set_meta(&"fade", fixed)
	var mid := _along(_hinge - _direction(DROP) * SEG * 2.5, DROP)
	TownKit.add_shape(body, TownKit.box(Vector3(4.0, 2.4, SEG * 5.0)), mid.translated_local(Vector3.UP * 1.2))
	var legs := TownKit.body(self, Car.LAYER_SCENERY)
	TownKit.add_shape(legs, TownKit.box(Vector3(5.0, 6.0, 4.4)), _foot(_hinge).translated(Vector3.UP * 3.0))


func _far_foot() -> Vector3:
	var p := _far_end + _way * 3.4
	return Vector3(p.x, -0.1, p.z)


func _build_moving() -> void:
	for k in 5:
		_near.append(_section(Transform3D.IDENTITY, k + 1, true))
	for k in 3:
		_far.append(_section(Transform3D.IDENTITY, k, true))
	_torn.append(TownKit.place(_near[4], part_of("torn_a"), Transform3D(Basis(), Vector3(0, 0, SEG))))
	_torn.append(TownKit.place(_far[0], part_of("torn_b"), Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)))
	_hanging = TownKit.place(_near[4], part_of("hanging"), Transform3D(Basis(), Vector3(0, 0, SEG)))
	var b := _hinge + _direction(DROP) * SEG * 3.0
	_leg_b = TownKit.place(self, part_of("trestle_b"), _foot(b))
	_leg_b_bent = TownKit.place(self, part_of("trestle_b_bent"), _foot(b))
	_leg_c = TownKit.place(self, part_of("trestle_c"), _foot(_deck(39.46)))


func _build_bodies() -> void:
	_standing_body = TownKit.body(self, Car.LAYER_SCENERY)
	var mid := _along(_hinge.lerp(_far_end, 0.5), DROP)
	TownKit.add_shape(_standing_body, TownKit.box(Vector3(4.0, 2.4, SEG * 8.0)), mid.translated_local(Vector3.UP * 1.2))
	var shown := Node3D.new()
	add_child(shown)
	for n: Node3D in _near + _far:
		n.reparent(shown)
	_standing_body.set_meta(&"fade", shown)
	var legs := TownKit.body(self, Car.LAYER_SCENERY)
	TownKit.add_shape(legs, TownKit.box(Vector3(4.4, 5.0, 3.6)), _leg_b.transform.translated(Vector3.UP * 2.5))
	_down_body = TownKit.body(self, Car.LAYER_SCENERY)
	# The far half on the ground, its end cut back to a wedge so cars glance off toward the gap.
	var wedge := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for q: Vector2 in [
		Vector2(194.5, -6.8), Vector2(198.6, KEEP - 0.35), Vector2(202.6, KEEP - 0.35), Vector2(207.0, -6.8),
		Vector2(207.0, -10.5), Vector2(195.0, -10.5)
	]:
		points.append(_line.point(q.x, q.y))
		points.append(_line.point(q.x, q.y) + Vector3.UP * 2.6)
	wedge.points = points
	TownKit.add_shape(_down_body, wedge)


func _build_bits() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	_tumble = TownKit.tumbling("boulder", Vector3(1.22, 1.06, 0.90))
	_bits = Node3D.new()
	add_child(_bits)
	var lists := [[], [], [], []]
	for i in 230:
		var z := rng.randf_range(12.0, 52.0)
		var from := _deck(z) + Vector3.UP * 2.3
		var p := from + _way.cross(Vector3.UP) * (2.0 + absf(rng.randfn(0, 1.7))) * (1.0 if rng.randf() < 0.5 else -1.0)
		var on := _line.project(p)
		var inside := on.y > KEEP - 0.3 and on.y < 6.3
		if inside and rng.randf() < 0.6:
			continue
		p.y = 0.1
		TownKit.add_bit(
			lists[i % 4], rng, p, from, rng.randf_range(0.35, 1.3), rng.randf_range(0.7, 1.1),
			rng.randf_range(0.35, 0.7) if inside else rng.randf_range(0.6, 1.5)
		)
	for k in 4:
		TownKit.scatter(Landslide.part_of("chip_%d" % k), lists[k], _bits, _tumble)


func reaches(p: Vector3) -> float:
	var along := (p - _deck(p.z)).dot(_way.cross(Vector3.UP))
	return 1.2 if p.z > 28.0 and p.z < 55.0 and absf(along) < 3.0 else INF


func _pose(t: float) -> void:
	_live = _live or (t > 0.0 and t < FALL)
	# First the far half, off its trestle; then the near half swings down on to it.
	var far := clampf((t - 0.35) / 0.95, 0.0, 1.0)
	var near := clampf((t - 0.85) / 1.0, 0.0, 1.0)
	far *= far
	near *= near
	var far_jolt := _ring(t - 1.3) * 0.02
	var near_jolt := _ring(t - 1.85) * 0.025
	var sag: float = [0.0, 0.012, 0.03][_stage if t <= 0.0 else 2]
	var at := _hinge
	for k in 5:
		var angle := lerpf(DROP + sag * k * 0.5, NEAR_DOWN[k], near) - near_jolt * k * 0.4
		_near[k].transform = _along(at, angle)
		at += _direction(angle) * SEG
	var angles: Array[float] = []
	var foot := _far_end - _way * SLIP * far
	for k in 3:
		angles.append(lerpf(DROP - sag * (3 - k) * 0.6, FAR_DOWN[k], far) + far_jolt * (3 - k) * 0.4)
		foot -= _direction(angles[k]) * SEG
	for k in 3:
		_far[k].transform = _along(foot, angles[k])
		foot += _direction(angles[k]) * SEG
	for m in _torn:
		m.visible = t > 0.3
	_hanging.visible = near > 0.3
	for m in _loads:
		m.visible = t < 0.75
	_leg_b.visible = near < 0.45
	_leg_b_bent.visible = not _leg_b.visible
	# The outer trestle goes over sideways, away from the road.
	var tip := clampf((t - 0.3) / 1.1, 0.0, 1.0)
	var home := _foot(_deck(39.46))
	_leg_c.transform = Transform3D(Basis(_way, 1.45 * tip * tip) * home.basis, home.origin + Vector3.UP * 0.3 * tip)
	_bits.visible = t > 0.0
	_tumble.set_shader_parameter(&"clock", t)
	_pose_knocked(t)


## A shudder after a blow, dying away inside a second.
static func _ring(t: float) -> float:
	return 0.0 if t <= 0.0 or t > 1.0 else sin(t * 21.0) * (1.0 - t) * (1.0 - t)


func _show_cracks(stage: int) -> void:
	_stage = stage
	_pose(0.0)


func _hazards(t: float) -> Array[Hazard]:
	var out: Array[Hazard] = []
	if t > 0.95 and t < 2.1:
		var mid := _along(_deck(41.0) * Vector3(1, 0, 1) + Vector3.UP * 1.2, 0.0)
		out.append(Hazard.new(mid, Vector3(2.4, 1.6, 10.5)))
	if t > 1.5 and t < 2.1:
		# Only its low end reaches a car; nearer the infield there is room beneath.
		out.append(Hazard.new(_along(_deck(29.6) * Vector3(1, 0, 1) + Vector3.UP * 1.6, 0.0), Vector3(2.2, 1.6, 2.2)))
	return out


func impacts() -> Array:
	return [
		[1.3, _deck(38.0) * Vector3(1, 0, 1) + Vector3.UP * 0.5, 0.8],
		[1.85, _deck(31.0) * Vector3(1, 0, 1) + Vector3.UP, 1.0]
	]


func _set_down(down: bool) -> void:
	_start_clock(down)
	TownKit.enable(_standing_body, not down)
	TownKit.enable(_down_body, down)


func _process(dt: float) -> void:
	super(dt)


func _physics_process(dt: float) -> void:
	super(dt)
	if state != State.DOWN:
		return
	# No collision over the gap, or a reset could set a car on top; so clear the view by hand.
	var goal := 0.0
	for car: Car in get_tree().get_nodes_in_group(&"cars"):
		if not car.out and absf(_line.delta(car.spot.s, S)) < 6.0:
			goal = 0.55
	for n: Node3D in [_near[3], _near[4]]:
		for m in n.get_children():
			var art := m as GeometryInstance3D
			art.transparency = move_toward(art.transparency, goal, dt * 2.5)


func _puff(at: Vector3, size: float, amount: int) -> void:
	Fx.dust(get_parent(), at, size, Color(0.76, 0.62, 0.46, 0.42), amount)


func _on_cracked(piece: int, stage: int) -> void:
	if piece == index:
		Fx.sparks(get_parent(), _deck(BREAK_Z), 14 + 8 * stage)
		_puff(_deck(BREAK_Z) + Vector3.UP * 2.0, 0.7, 8)


func _on_falling(piece: int) -> void:
	if piece == index:
		Fx.sparks(get_parent(), _deck(BREAK_Z), 30)
		_puff(_deck(BREAK_Z) + Vector3.UP * 2.0, 1.0, 10)


func _on_impact(piece: int, at: Vector3, strength: float) -> void:
	if piece != index:
		return
	Fx.sparks(get_parent(), at, 24)
	for k: float in [-6.0, 0.0, 6.0]:
		_puff(at + _way * k, 0.9 + strength * 0.6, 10)
