class_name RoofSlab
extends FairPiece
## Piece A. The east half of the roof lets go of its columns and tilts down one floor, in
## three slabs that fold as they land. The cars parked on it slide to the far end and pile
## up on the inside of the bend. Road, walls and wreckage on the slabs go down with them.

const F := DeckKit.FOLDS
## Height of each fold line once it is down, and how far the row sags after a charge.
const DOWN := [0.0, -2.7, -5.1, -5.6]
const SAG := [0.0, 0.3, 0.75, 1.0]
const LETS_GO := 0.9
const LANDS := 2.2
const FALL := 5.0
const GAP := 0.32
## Where the pile lies on the bend, along the lap, and the lane it leaves.
const PILE_FROM := 145.0
const PILE_TO := 167.0
const KEEP := -0.6
const FUNNEL := [
	Vector2(136.0, -10.5),
	Vector2(143.0, -4.6),
	Vector2(148.0, -1.7),
	Vector2(164.0, -1.7),
	Vector2(169.0, -4.6),
	Vector2(176.0, -10.5)
]
## The roof's edge that the first cars go through: from, to.
const BREACH := Vector2(-4.5, 7.5)
## Model, stall x, stall z, then where it ends: x, height, z, roll, turn, pitch.
const CARS := [
	["saloon_red", 51.9, -2.9, 65.7, 0.02, 9.6, 0.05, 0.4, 0.0],
	["pickup_blue", 51.9, 2.5, 65.5, 0.05, 5.6, 0.0, 1.35, 0.04],
	["saloon_white", 48.8, -2.9, 65.9, 0.02, 1.4, 0.0, -0.35, 0.0],
	["saloon_silver", 48.8, 2.5, 65.6, 0.04, -2.9, 0.06, 1.75, 0.0],
	["pickup_olive", 45.7, -2.9, 64.9, 1.05, 7.6, 0.32, 2.3, 0.2],
	["saloon_navy", 45.7, 2.5, 62.2, 0.02, 9.9, 0.0, 1.9, 0.0],
	["saloon_yellow", 42.6, 2.5, 61.7, 0.03, 5.4, 0.0, 0.85, 0.0],
	["pickup_sand", 39.5, -2.9, 61.5, 0.02, 1.2, 0.0, 1.5, 0.0],
	["saloon_red", 39.5, 2.5, 64.4, 1.22, 2.9, -0.42, 0.75, -0.12],
	["saloon_silver", 36.4, -2.9, 61.0, 0.03, -3.0, 0.0, 1.05, 0.0],
	["pickup_blue", 33.3, 2.5, 63.7, 1.1, -1.4, 0.3, 2.7, 0.34],
	["saloon_white", 30.2, -2.9, 62.4, 1.12, 6.6, 3.0, 1.2, 0.08],
	["saloon_navy", 30.2, 2.5, 48.6, 0.0, 7.4, 0.0, 0.75, 0.0],
	["pickup_olive", 27.1, -2.9, 33.0, 0.0, -4.2, 0.0, 0.5, 0.0]
]

var panels: Array[Node3D] = []
## Loose things that stand on a slab without being part of this piece: [node, slab].
var riders: Array = []

var _map: TopDeck
var _line: TrackLine
var _cars: Array[MeshInstance3D] = []
var _home: Array[Transform3D] = []
var _rest: Array[Transform3D] = []
var _legs: MultiMesh
var _leg_at: Array[Vector3] = []
var _cracks: Array[MeshInstance3D] = []
var _bars: Array[MeshInstance3D] = []
var _pile_body: StaticBody3D
var _stall_body: StaticBody3D
var _wall: Array = []
var _wall_body: StaticBody3D
var _heights := [0.0, 0.0, 0.0, 0.0]


func setup(map: TopDeck) -> void:
	_map = map
	_line = map.routes.main
	index = 0
	title = "Roof slab"
	fall_seconds = FALL
	badge_standing = Vector3(42, 4.6, 0)
	badge_down = Vector3(45, 0.5, 0)
	landing_zone = PackedVector2Array(
		[Vector2(58, -7), Vector2(68.4, -7), Vector2(68.6, 3), Vector2(67.8, 13), Vector2(58, 13)]
	)
	path_zone = PackedVector2Array([Vector2(26, -6), Vector2(56, -7), Vector2(56, 11), Vector2(26, 6)])
	map.routes.add_stretch(PILE_FROM - 7.0, PILE_TO, 1).lat_min = KEEP
	# It tapers off, and the ramp's rubble may begin on the other side right behind it.
	map.routes.add_stretch(PILE_TO, PILE_TO + 3.5, 1).lat_min = KEEP - 1.6
	# With the ramp down too it is a tight left and right.
	var both := map.routes.add_stretch(PILE_TO - 8.0, PILE_TO + 8.0, 1 | 4)
	both.speed_max = 13.0
	both.lat_max = 2.6
	for i in 3:
		var n := Node3D.new()
		n.name = "Slab%d" % (i + 1)
		add_child(n)
		panels.append(n)
	_build_cars()
	_build_columns()
	_build_cracks()
	_build_bits()
	Bus.piece_impact.connect(_on_impact)
	Bus.piece_falling.connect(_on_falling)
	Bus.piece_cracked.connect(_on_cracked)


## Something at rest on the standing roof, taken down with whatever it stands on.
func carry(at: Transform3D) -> Transform3D:
	var i := DeckKit.section(at.origin.x)
	return at if i == 0 else panels[i - 1].transform * at


func height(x: float) -> float:
	for i in 3:
		if x <= F[i]:
			return _heights[i] if i == 0 else remap(x, F[i - 1], F[i], _heights[i - 1], _heights[i])
	return remap(minf(x, F[3]), F[2], F[3], _heights[2], _heights[3])


## For the solo job: no parked cars on the slabs, and the wall already out at the far end.
func clear_for_job() -> void:
	for m in _cars:
		m.visible = false
	TownKit.enable(_stall_body, false)
	for w: Array in _wall:
		w[0].visible = false
	TownKit.enable(_wall_body, false)


## Wall panels at the end of the roof that the first cars take with them.
func claim_wall(mesh: Mesh, at: Transform3D) -> bool:
	if at.origin.z < BREACH.x or at.origin.z > BREACH.y:
		return false
	if _wall_body == null:
		_wall_body = TownKit.body(panels[2], Car.LAYER_SCENERY)
	TownKit.add_shape(_wall_body, TownKit.box(Vector3(4.1, 3.2, 0.5)), at.translated_local(Vector3.UP * 1.6))
	var k := _wall.size()
	var out := Transform3D(
		Basis.from_euler(Vector3(1.3 + k * 0.5, 0.4 * k - 0.5, 0.3)) * at.basis,
		Vector3(TopDeck.ROOF.end.x + 5.0 + 2.2 * k, TopDeck.STREET + 0.4, at.origin.z + 1.5 * k - 1.5)
	)
	_wall.append([TownKit.place(self, mesh, at), at, out])
	return true


func _build_cars() -> void:
	_stall_body = TownKit.body(self, Car.LAYER_SCENERY)
	_pile_body = TownKit.body(panels[2], Car.LAYER_SCENERY)
	TownKit.bank_wall(_line, PackedVector2Array(FUNNEL), _pile_body)
	var lone := TownKit.body(_pile_body, Car.LAYER_SCENERY)
	lone.top_level = true
	for i in CARS.size():
		var c: Array = CARS[i]
		var m := TownKit.place(self, DeckKit.part("parked", c[0]), Transform3D.IDENTITY)
		_cars.append(m)
		var facing := 0.0 if c[2] < 0.0 else PI
		_home.append(Transform3D(Basis(Vector3.UP, facing + 0.03 * sin(i * 2.7)), Vector3(c[1], 0.0, c[2])))
		var turn := Basis(Vector3.UP, c[7]) * Basis(Vector3.RIGHT, c[8]) * Basis(Vector3.BACK, c[6])
		_rest.append(Transform3D(turn, Vector3(c[3], c[4] + (1.4 if absf(c[6]) > 2.0 else 0.0), c[5])))
		var hull := TownKit.box(Vector3(1.8, 1.5, 4.4))
		TownKit.add_shape(_stall_body, hull, _home[i].translated_local(Vector3.UP * 0.9))
		if c[3] < 58.0:
			var shape := TownKit.add_shape(lone, hull)
			shape.set_meta(&"rest", _rest[i].translated_local(Vector3.UP * 0.9))
		else:
			TownKit.add_shape(_pile_body, hull, _rest[i].translated_local(Vector3.UP * 0.9))
	_pile_body.set_meta(&"lone", lone)


func _build_columns() -> void:
	_legs = MultiMesh.new()
	_legs.transform_format = MultiMesh.TRANSFORM_3D
	_legs.mesh = DeckKit.part("edge", "column")
	for x: float in [17.0, 29.0, 41.0, 53.0, 65.0, 78.5]:
		for z: float in [-41.0, -28.0, -14.0, 0.0, 14.0, 28.0, 41.5]:
			_leg_at.append(Vector3(x, 0, z))
	_legs.instance_count = _leg_at.size()
	var node := MultiMeshInstance3D.new()
	node.multimesh = _legs
	node.custom_aabb = AABB(Vector3(8, -8, -45), Vector3(82, 9, 90))
	add_child(node)


func _build_cracks() -> void:
	var z := Vector2(TopDeck.ROOF.position.y + 0.4, TopDeck.ROOF.end.y - 0.4)
	var ink := DeckKit.flat()
	# [x, width, stage it opens at, slab]
	for c: Array in [
		[F[0], 0.10, 1, 0], [F[1], 0.09, 2, 1], [F[2], 0.09, 2, 2], [22.0, 0.06, 2, 1], [47.0, 0.06, 3, 2]
	]:
		var m := TownKit.place(
			_map.part(c[3]), DeckKit.crack(c[0], z.x, z.y, c[1], int(c[0])), Transform3D.IDENTITY, ink
		)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.set_meta(&"stage", c[2])
		_cracks.append(m)
	for i in 3:
		for k in 14:
			var at := Vector3(F[i] - 0.05, 0.0, z.x + 3.2 + k * 6.05)
			_bars.append(TownKit.place(_map.part(i), DeckKit.part("rubble", "bars"), Transform3D(Basis(), at)))


func _build_bits() -> void:
	_tumble = TownKit.tumbling("concrete", Vector3(1.35, 1.35, 1.35))
	_bits = Node3D.new()
	add_child(_bits)
	var rng := RandomNumberGenerator.new()
	rng.seed = 61
	for i in 3:
		var holder := Node3D.new()
		_map.part(i + 1).add_child(holder)
		holder.set_meta(&"bits", true)
		var lists := {"crumb_a": [], "crumb_b": []}
		for k in 260:
			var z := rng.randf_range(TopDeck.ROOF.position.y + 1.0, TopDeck.ROOF.end.y - 1.0)
			var p := Vector3(F[i] + 0.2 + absf(rng.randfn(0.0, 1.1)), 0.05, z)
			var off := absf(_line.project(p).y)
			if off < 5.7 and k % 4 != 0:
				continue
			var from := p + Vector3(-0.5, 0.3, rng.randf_range(-0.4, 0.4))
			var id := "crumb_b" if off < 5.7 or rng.randf() < 0.6 else "crumb_a"
			TownKit.add_bit(lists[id], rng, p, from, LETS_GO + rng.randf() * 1.3, rng.randf_range(0.4, 0.9), 0.9)
		for id: String in lists:
			TownKit.scatter(DeckKit.part("rubble", id), lists[id], holder, _tumble)


static func _drop(t: float) -> float:
	if t <= LETS_GO:
		return 0.05 * smoothstep(0.0, LETS_GO, t)
	var k := clampf((t - LETS_GO) / (LANDS - LETS_GO), 0.0, 1.0)
	var since := maxf(t - LANDS, 0.0)
	return lerpf(0.05, 1.0, k * k) - 0.025 * exp(-since * 5.0) * absf(sin(since * 11.0))


func _pose(t: float) -> void:
	_live = _live or (t > 0.0 and t < FALL)
	var f := _drop(t)
	var sag: float = [0.0, 0.07, 0.2][2 if t > 0.0 else _stage] * (1.0 - f)
	for i in 4:
		_heights[i] = DOWN[i] * f - SAG[i] * sag
	var x := F[0] + GAP * f
	for i in 3:
		var a := atan2(_heights[i + 1] - _heights[i], F[i + 1] - F[i])
		var turn := Basis(Vector3.BACK, a)
		panels[i].transform = Transform3D(turn, Vector3(x, _heights[i], 0) - turn * Vector3(F[i], 0, 0))
		x += (F[i + 1] - F[i]) * cos(a)
	for r: Array in riders:
		(r[0] as Node3D).transform = panels[r[1]].transform
	# Each column leans inward just as far as the slab above it needs.
	for i in _leg_at.size():
		var p := _leg_at[i]
		var a := acos(clampf(1.0 + height(p.x) / 5.55, 0.0, 1.0))
		var foot := Vector3(p.x, TopDeck.FLOOR - 0.35 * f, p.z)
		var turn := Basis(Vector3.BACK, a)
		_legs.set_instance_transform(i, Transform3D(turn, foot + turn * Vector3(0, 5.55, 0)))
	for i in _cars.size():
		_cars[i].transform = _car_at(i, t)
	var lone: StaticBody3D = _pile_body.get_meta(&"lone")
	for shape: Node in lone.get_children():
		(shape as Node3D).transform = carry(shape.get_meta(&"rest"))
	for m in _cracks:
		var stage: int = m.get_meta(&"stage")
		m.visible = t > 0.0 or _stage >= stage
	for m in _bars:
		m.visible = t > LETS_GO
	for w: Array in _wall:
		var start := LANDS + 0.35
		var from := carry(w[1])
		w[0].transform = Coaster._throw(from, w[2], start, 1.3, t, 9.0) if t > start else from
	_tumble.set_shader_parameter(&"clock", t)
	for p in panels:
		for n in p.get_children():
			if n.has_meta(&"bits"):
				n.visible = t > 0.0
	_pose_knocked(t)
	_follow()


func _car_at(i: int, t: float) -> Transform3D:
	var k := _slide(i, t)
	if k <= 0.0:
		return carry(_home[i])
	var from := _home[i]
	var to := _rest[i]
	var way := k * k
	var p := from.origin.lerp(to.origin, way)
	# They slew round on the way and are only thrown up by what stops them.
	var w := smoothstep(0.1, 1.0, k)
	var q := from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), w)
	p.y = to.origin.y * smoothstep(0.78, 1.0, k) + sin(PI * smoothstep(0.7, 1.0, k)) * (0.35 + to.origin.y * 0.5)
	return carry(Transform3D(Basis(q), p))


## How far through its slide a car is, 0 to 1. The far ones go first.
func _slide(i: int, t: float) -> float:
	var x: float = CARS[i][1]
	var start := LETS_GO + 0.75 + (52.0 - x) * 0.012
	var seconds := sqrt(2.0 * _home[i].origin.distance_to(_rest[i].origin) / 13.0)
	return clampf((t - start) / minf(seconds, FALL - 0.1 - start), 0.0, 1.0)


## Everything that is not a child of a slab but has to know where the ground went.
func _follow() -> void:
	_line.follow(func(p: Vector3) -> float: return height(p.x))
	if not is_inside_tree():
		return
	for pick: Node3D in get_tree().get_nodes_in_group(&"pickups"):
		if _map.is_ancestor_of(pick) or pick.get_parent() == _map.get_parent():
			var home: Vector3 = pick.get_meta(&"home", pick.position)
			pick.set_meta(&"home", home)
			pick.transform = carry(Transform3D(Basis(), home))
	if _map.ramp and _map.ramp.is_node_ready():
		_map.ramp.refresh()


func _show_cracks(stage: int) -> void:
	_stage = stage
	_pose(0.0)


func _hazards(t: float) -> Array[Hazard]:
	var out: Array[Hazard] = []
	for i in _cars.size():
		var k := _slide(i, t)
		if k > 0.12 and k < 1.0:
			out.append(Hazard.new(_car_at(i, t).translated(Vector3.UP * 0.8), Vector3(0.7, 1.0, 1.7)))
	return out


func impacts() -> Array:
	return [
		[LANDS, Vector3(70, DOWN[3] + 0.3, 0), 1.0],
		[LANDS + 0.75, Vector3(65, DOWN[3] + 1.0, 4), 0.55],
		[LANDS + 1.35, Vector3(63, DOWN[3] + 1.0, 0), 0.4],
	]


func _set_down(down: bool) -> void:
	_start_clock(down)
	TownKit.enable(_stall_body, not down)
	TownKit.enable(_pile_body, down)
	if _wall_body:
		TownKit.enable(_wall_body, not down)


func _on_cracked(piece: int, stage: int) -> void:
	if piece == index:
		for z: float in [-30.0, -10.0, 10.0, 30.0]:
			Fx.dust(get_parent(), Vector3(F[stage - 1], 0.3, z), 0.8 + 0.2 * stage, Color(0.62, 0.6, 0.56, 0.4), 9)


func _on_falling(piece: int) -> void:
	if piece == index:
		for z: float in [-36.0, -18.0, 0.0, 18.0, 36.0]:
			Fx.dust(get_parent(), Vector3(F[0], 0.2, z), 1.2, Color(0.62, 0.6, 0.56, 0.45), 9)


func _on_impact(piece: int, at: Vector3, strength: float) -> void:
	if piece != index:
		return
	if strength < 0.9:
		Fx.sparks(get_parent(), at, 20)
		Fx.dust(get_parent(), at, 0.9, Color(0.5, 0.47, 0.42, 0.4), 8)
		return
	# Air driven out from under the slab, round its edges and never across the road.
	for x: float in [40.0, 56.0, 72.0]:
		for z: float in [TopDeck.ROOF.position.y - 1.0, TopDeck.ROOF.end.y + 1.0]:
			Fx.dust(get_parent(), Vector3(x, height(x) - 0.6, z), 2.4, Color(0.62, 0.6, 0.56, 0.5), 14)
	for z: float in [-30.0, -10.0, 10.0, 30.0]:
		Fx.dust(get_parent(), Vector3(TopDeck.ROOF.end.x + 1.5, DOWN[3], z), 2.4, Color(0.62, 0.6, 0.56, 0.5), 14)
