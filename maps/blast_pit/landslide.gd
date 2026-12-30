class_name Landslide
extends FairPiece
## Piece A. Boulders stacked on the bench let go, bury the ledge road in three heaps to
## weave between, and pour a ramp of scree down the drop: a second way on.

const MODEL := "rocks"
const FROM_S := 35.0
const TO_S := 80.0
const FALL := 5.4
const GRAVITY := 17.0
## Metres out from the centre line of the edge they slide over, and how high it is.
const LIP := 9.4
const BENCH := 21.0
## When the scree starts to pile up, and for how long.
const POUR := Vector2(1.9, 2.0)

var _map: BlastPit
var _line: TrackLine
var _frame: Shards
var _paths: Array[Dictionary] = []
var _scree: MeshInstance3D
var _rubble: MeshInstance3D
var _bank_body: StaticBody3D
var _down_body: StaticBody3D
var _ground_body: StaticBody3D


func setup(map: BlastPit) -> void:
	_map = map
	index = 0
	title = "Rock Face"
	fall_seconds = FALL
	_line = map.routes.main
	badge_standing = _line.point(56.0, -14.0) + Vector3.UP * 13.0
	badge_down = _line.point(56.0, -3.0) + Vector3.UP * 4.5
	var s := FROM_S
	while s <= TO_S:
		var p := _line.point(s, 8.4)
		landing_zone.append(Vector2(p.x, p.z))
		s += 6.0
	while s > FROM_S - 1.0:
		s -= 6.0
		var p := _line.point(s, -8.6)
		landing_zone.append(Vector2(p.x, p.z))
	var plan: Dictionary = map.layout
	_add_routes(plan)
	_build_boulders(plan)
	_build_bodies(plan)
	_build_bits()
	Bus.piece_impact.connect(_on_impact)
	Bus.piece_falling.connect(_on_falling)
	Bus.piece_cracked.connect(_on_cracked)


func _add_routes(plan: Dictionary) -> void:
	for i: Array in plan["islands"]:
		var st := _map.routes.add_stretch(i[0] - 1.5, i[1] + 1.5, 1)
		if i[2] < 0.0:
			st.lat_min = i[3]
		else:
			st.lat_max = i[3]
	_map.routes.add_stretch(FROM_S - 2.0, TO_S - 3.0, 1).speed_max = 20.0
	# Past the second heap, start back early: the third comes up on the outside.
	_map.routes.add_stretch(56.0, 66.0, 1).lat_min = -3.6
	var way := PackedVector3Array()
	for p: Array in plan["way_down"]:
		way.append(Vector3(p[0], p[1], p[2]))
	var b := _map.routes.add_branch(&"scree", way, 3.2, 1)
	b.speed = 22.0
	b.appeal = 0.7


func _build_boulders(plan: Dictionary) -> void:
	var parts := TownKit.parts(BlastPit.MODELS % MODEL)
	var chunks := []
	for b: Dictionary in plan["boulders"]:
		var home := Vector3(b.home[0], b.home[1], b.home[2])
		var rest := Vector3(b.rest[0], b.rest[1], b.rest[2])
		var axis := Vector3(b.axis[0], b.axis[1], b.axis[2]).normalized()
		var lie := Basis(Vector3.UP, b.yaw)
		var on := _line.project(home)
		var end := _line.project(rest)
		var lip := _line.point(on.x, -LIP + 0.4)
		lip.y = BENCH + float(b.radius) * 0.7
		# It first meets the ground short of where it stops, then bowls on.
		var hit := _line.point(lerpf(on.x, end.x, 0.7), clampf(end.y - 3.4, -7.0, 5.0))
		hit.y = BlastPit.TOP + float(b.radius) * 0.7
		var stages := [
			0.75 + 0.02 * (absf(on.y) - LIP), sqrt(2.0 * (lip.y - hit.y) / GRAVITY), 0.75 + 0.045 * hit.distance_to(rest)
		]
		# Turned back by every roll it is about to make, so it comes to rest square.
		var spin := Basis(axis, -float(b.turns))
		chunks.append([b.name, parts[b.name]["mesh"], Transform3D(spin * lie, home)])
		_paths.append({
			"home": home, "lip": lip, "hit": hit, "rest": rest, "axis": axis, "lie": lie, "turns": float(b.turns),
			"start": float(b.start), "stages": stages, "loose": fposmod(home.x * 0.71 + home.y * 0.37, 1.0)
		})
	_frame = Shards.new()
	add_child(_frame)
	_frame.build(chunks, AABB(Vector3(-50, -2, -72), Vector3(110, 42, 78)))
	for k in (plan["stay"] as Array).size():
		var q: Array = plan["stay"][k]
		var turn := Basis(Vector3.UP, k * 2.1).scaled(Vector3.ONE * float(q[3]))
		TownKit.place(self, parts["rock_%d" % (k % 7)]["mesh"], Transform3D(turn, Vector3(q[0], q[1], q[2])))
	_scree = TownKit.place(self, parts["scree"]["mesh"], Transform3D.IDENTITY)
	_rubble = TownKit.place(self, parts["rubble"]["mesh"], Transform3D.IDENTITY)


func _build_bodies(plan: Dictionary) -> void:
	_bank_body = TownKit.body(self, Car.LAYER_GROUND)
	_bank_body.set_meta(&"rough", true)
	TownKit.add_shape(_bank_body, TownKit.trimesh(_map.loose_berm.mesh))
	_ground_body = TownKit.body(self, Car.LAYER_GROUND)
	_ground_body.set_meta(&"rough", true)
	_ground_body.set_meta(&"surface", &"rubble")
	TownKit.add_shape(_ground_body, TownKit.trimesh(_scree.mesh))
	TownKit.add_shape(_ground_body, TownKit.trimesh(_rubble.mesh))
	# One smooth block inside each heap, its ends drawn to a point so cars glance off.
	_down_body = TownKit.body(self, Car.LAYER_SCENERY)
	for i: Array in plan["islands"]:
		var side: float = i[2]
		var edge: float = i[3]
		var block := ConvexPolygonShape3D.new()
		var points := PackedVector3Array()
		for q: Vector2 in [
			Vector2(i[0] - 4.0, side * 7.8),
			Vector2(i[0] + 1.0, edge + side * 2.0),
			Vector2(i[0] + 4.0, edge),
			Vector2(i[1] - 3.6, edge),
			Vector2(i[1] - 1.6, edge + side * 1.0),
			Vector2(i[1] + 2.0, side * 6.6),
			Vector2(i[1] + 1.0, side * 8.8),
			Vector2(i[0] - 3.8, side * 8.8)
		]:
			points.append(_line.point(q.x, q.y) + Vector3.DOWN)
			points.append(_line.point(q.x, q.y) + Vector3.UP * 2.6)
		block.points = points
		TownKit.add_shape(_down_body, block)
	# Boulders either side of the scree.
	for b: Dictionary in plan["boulders"]:
		if b.kind == "scree":
			var ball := SphereShape3D.new()
			ball.radius = float(b.radius) * 0.85
			TownKit.add_shape(_down_body, ball, Transform3D(Basis(), Vector3(b.rest[0], b.rest[1], b.rest[2])))


func _build_bits() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 505
	_tumble = TownKit.tumbling("boulder", Vector3(1.22, 1.06, 0.90))
	_bits = Node3D.new()
	add_child(_bits)
	var lists := [[], [], [], []]
	var way := _map.routes.branches[0].line
	for i in 760:
		var s := rng.randf_range(FROM_S - 3.0, TO_S + 3.0)
		var from := _line.point(s + rng.randf_range(-3, 3), -rng.randf_range(9.5, 18.0))
		from.y = BENCH + rng.randf_range(0.0, 8.0)
		var lands := rng.randf_range(1.5, 3.2)
		var p: Vector3
		var size := rng.randf_range(0.7, 1.9)
		if i % 3 == 0:  # down the scree and out over the floor
			var d := rng.randf_range(0.18, 0.55) * way.length
			var off := (4.0 + absf(rng.randfn(0.0, 3.6))) * (1.0 if rng.randf() < 0.5 else -1.0)
			if i % 15 == 0:
				off = rng.randf_range(-3.0, 3.0)
				size *= 0.45
			p = way.point(d, off)
			var on := _line.project(p)
			if on.y < 9.0:
				continue
			p.y = maxf(p.y - maxf(absf(off) - 4.4, 0.0) * 0.62, 0.0) + 0.08
			lands += 0.7
		else:
			var lat := rng.randf_range(-8.8, 8.4)
			var lane := _map.routes.lane(s, 1, 0.0)
			var inside := lat > lane.x - 0.2 and lat < lane.y + 0.2
			if inside and rng.randf() < 0.72:
				continue
			size *= 0.5 if inside else 1.0
			p = _line.point(s, lat)
			var deep := maxf(lane.x - lat, lat - lane.y)
			p.y += 0.1 + (0.0 if inside else minf(deep * 0.42, 1.0)) * rng.randf_range(0.7, 1.3)
		var flight := rng.randf_range(1.0, 1.5)
		TownKit.add_bit(lists[i % 4], rng, p, from, maxf(lands - flight, 0.25), flight, size)
	for k in 4:
		TownKit.scatter(part_of("chip_%d" % k), lists[k], _bits, _tumble)


static func part_of(id: String) -> Mesh:
	return TownKit.mesh(BlastPit.MODELS % MODEL, id)


## Along the edge over the road, everything light goes with the first boulders.
func reaches(p: Vector3) -> float:
	var on := _line.project(p)
	return 0.7 if on.x > FROM_S - 3.0 and on.x < TO_S + 3.0 and on.y < -8.0 and on.y > -26.0 else INF


func _boulder_at(b: Dictionary, t: float) -> Transform3D:
	var k := t - float(b.start)
	var home: Vector3 = b.home
	if k <= 0.0:
		# After each charge the front of the stack has crept out over the edge.
		var creep := [0.0, 0.16, 0.42][_stage if t <= 0.0 else 2] as float * float(b.loose)
		var out := (b.lip - home) as Vector3
		out.y = 0.0
		var lean := Basis(b.axis, -float(b.turns) + creep * 0.35)
		return Transform3D(lean * b.lie, home + out.normalized() * creep + Vector3.DOWN * creep * 0.25)
	var d: Array = b.stages
	var p: Vector3
	var rolled: float
	if k < d[0]:
		var u: float = k / d[0]
		p = home.lerp(b.lip, u * u)
		rolled = 0.22 * u * u
	elif k < d[0] + d[1]:
		var u: float = (k - d[0]) / d[1]
		p = (b.lip as Vector3).lerp(b.hit, u)
		p.y = lerpf(b.lip.y, b.hit.y, u * u)
		rolled = 0.22 + 0.38 * u
	else:
		var u := clampf((k - d[0] - d[1]) / d[2], 0.0, 1.0)
		var ease_out := 1.0 - (1.0 - u) * (1.0 - u)
		p = (b.hit as Vector3).lerp(b.rest, ease_out)
		p.y = lerpf(b.hit.y, b.rest.y, u * u if b.rest.y < b.hit.y - 1.0 else ease_out)
		p.y += absf(sin(u * PI * 2.0)) * (1.0 - u) * 1.3
		rolled = 0.6 + 0.4 * ease_out
	return Transform3D(Basis(b.axis, -float(b.turns) * (1.0 - rolled)) * b.lie, p)


func _pose(t: float) -> void:
	_live = _live or (t > 0.0 and t < FALL)
	for i in _paths.size():
		_frame.place(i, _boulder_at(_paths[i], t))
	var up := smoothstep(POUR.x, POUR.x + POUR.y, t)
	_scree.visible = up > 0.0
	_scree.transform = Transform3D(Basis.from_scale(Vector3(1.0, maxf(up, 0.02), 1.0)), Vector3.DOWN * (1.0 - up) * 0.6)
	var spread := smoothstep(1.5, 2.7, t)
	_rubble.visible = spread > 0.0
	_rubble.position.y = -1.6 * (1.0 - spread)
	_map.loose_berm.visible = t < 2.0
	_bits.visible = t > 0.0
	_tumble.set_shader_parameter(&"clock", t)
	_pose_knocked(t)


func _show_cracks(stage: int) -> void:
	_stage = stage
	_pose(0.0)


func _hazards(t: float) -> Array[Hazard]:
	var out: Array[Hazard] = []
	if t < 1.75 or t > 4.2:
		return out
	var s := FROM_S + 2.0
	while s < TO_S:
		var at := _line.point(s, 0.0) + Vector3.UP * 1.5
		out.append(Hazard.new(Transform3D(Basis.looking_at(_line.tangent(s)), at), Vector3(8.0, 2.2, 2.2)))
		s += 4.0
	return out


func impacts() -> Array:
	return [
		[1.8, _line.point(56.0, -2.0) + Vector3.UP, 0.7],
		[2.35, _line.point(44.0, -3.0) + Vector3.UP, 1.0],
		[2.9, _line.point(68.0, -2.0) + Vector3.UP, 0.8],
		[3.5, Vector3(-13.0, 6.0, -27.0), 0.7],
		[4.3, Vector3(2.0, 2.0, -18.0), 0.4]
	]


func _set_down(down: bool) -> void:
	_start_clock(down)
	TownKit.enable(_bank_body, not down)
	TownKit.enable(_ground_body, down)
	TownKit.enable(_down_body, down)


func _puff(at: Vector3, size: float, amount: int) -> void:
	Fx.dust(get_parent(), at, size, Color(0.76, 0.62, 0.46, 0.42), amount)


func _on_cracked(piece: int, stage: int) -> void:
	if piece == index:
		for s: float in [46.0, 56.0, 66.0]:
			_puff(_line.point(s, -10.0) + Vector3.UP * 11.0, 0.8 + 0.3 * stage, 9)


func _on_falling(piece: int) -> void:
	if piece == index:
		for s: float in [42.0, 51.0, 60.0, 69.0]:
			_puff(_line.point(s, -11.0) + Vector3.UP * 11.5, 1.3, 9)


func _on_impact(piece: int, at: Vector3, strength: float) -> void:
	if piece != index:
		return
	for k: float in [-9.0, -3.0, 3.0, 9.0]:
		_puff(at + _line.tangent(56.0) * k, 1.0 + strength, 11)
