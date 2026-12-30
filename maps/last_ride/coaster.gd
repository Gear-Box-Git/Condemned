class_name Coaster
extends FairPiece
## Piece B. The tall section of the wooden coaster folds toward the back straight. Its
## timbers bury the outer lane, a length of track lies across the whole road as a bump to
## take flat out, and the train ends up all over the place.

const Z := -45.0
const CUT := Vector2(20.0, 47.0)
## Where the track lies across the road.
const TRACK_S := 170.0
const FROM_S := 156.0
const TO_S := 182.0
## Timbers fill the road from here outward.
const KEEP := 2.3
const LETS_GO := 0.55
const FALL := 4.6
## The straight lengths: name, middle of each while it stands, then distance along the
## crossing line from the middle of the road (minus is north), and height there.
const LENGTHS := [["flat_a", 25.0, -11.4, 0.62], ["flat_b", 34.0, 0.6, 0.02], ["flat_c", 42.5, -19.0, 1.5]]
## Banks inside the wreckage that steer strays along it: metres of lap, metres across.
const FUNNEL := [
	Vector2(152.0, 11.4), Vector2(158.0, 6.4), Vector2(163.0, 3.7), Vector2(177.0, 3.7), Vector2(183.0, 11.4)
]
## Rest of each train car: place, then roll, turn, pitch.
const SPILL := [
	[Vector3(33.4, 0.62, -15.4), Vector3(1.45, 0.5, 0.0)],
	[Vector3(27.2, 0.05, -12.6), Vector3(0.12, 2.3, 0.1)],
	[Vector3(38.6, 1.0, -33.2), Vector3(-0.5, 1.2, 0.35)],
	[Vector3(44.6, 0.62, -34.6), Vector3(-1.5, 2.6, 0.0)],
	[Vector3(22.6, 0.3, -31.6), Vector3(3.0, 0.4, 0.1)]
]
const MODEL := "coaster"

var _line: TrackLine
var _frame: Shards
var _rest: Array[Transform3D] = []
var _when: Array[Vector2] = []
var _mid: MeshInstance3D
var _lengths: Array[MeshInstance3D] = []
var _length_home: Array[Transform3D] = []
var _length_rest: Array[Transform3D] = []
var _train: Array[MeshInstance3D] = []
var _train_home: Array[Transform3D] = []
var _heap: MeshInstance3D
var _down_body: StaticBody3D
var _standing_body: StaticBody3D


func setup(map: GameMap) -> void:
	index = 1
	title = "Coaster"
	fall_seconds = FALL
	_line = map.routes.main
	badge_standing = Vector3(38, height(38) - 4.0, Z + 3.0)
	badge_down = _line.point(TRACK_S, 9.0) + Vector3.UP * 4.0
	for p: Vector2 in [
		Vector2(183, 13),
		Vector2(180, 2.2),
		Vector2(173, 1.6),
		Vector2(172.5, -8),
		Vector2(167.5, -8),
		Vector2(166, 1.6),
		Vector2(157, 2.2),
		Vector2(152, 13)
	]:
		var at := _line.point(p.x, p.y)
		landing_zone.append(Vector2(at.x, at.z))
	landing_zone.append(Vector2(48, Z + 2))
	landing_zone.append(Vector2(20, Z + 2))
	map.routes.add_stretch(FROM_S, TO_S, 2).lat_max = KEEP
	_build_standing()
	_build_art()
	_build_bodies()
	Bus.piece_impact.connect(_on_impact)
	Bus.piece_falling.connect(_on_falling)
	Bus.piece_cracked.connect(_on_cracked)


## The same curve as tools/blender/fair_coaster.py.
static func height(x: float) -> float:
	const KEYS := [
		Vector2(-112, 2.5),
		Vector2(-80, 17),
		Vector2(-46, 6),
		Vector2(-16, 14.5),
		Vector2(12, 5),
		Vector2(43, 20),
		Vector2(80, 6.5),
		Vector2(106, 12),
		Vector2(118, 9)
	]
	for i in KEYS.size() - 1:
		if x <= KEYS[i + 1].x:
			var k := inverse_lerp(KEYS[i].x, KEYS[i + 1].x, maxf(x, KEYS[i].x))
			return lerpf(KEYS[i].y, KEYS[i + 1].y, (1.0 - cos(k * PI)) * 0.5)
	return KEYS[-1].y


func reaches(p: Vector3) -> float:
	var on := _line.project(p)
	if on.x > 150.0 and on.x < 185.0 and on.y > 1.0:
		return LETS_GO + 1.9
	return INF


func _build_standing() -> void:
	var at := Transform3D(Basis(), Vector3(0, 0, Z))
	for id: String in TownKit.parts(MODELS % MODEL):
		if id.begins_with("west") or id.begins_with("east") or id in ["track_west", "track_east"]:
			TownKit.place(self, part(MODEL, id), at)
	_mid = TownKit.place(self, part(MODEL, "track_mid"), at)
	var parts := TownKit.parts(MODELS % MODEL)
	var chunks := []
	for id: String in parts:
		if id.begins_with("chunk"):
			chunks.append([id, parts[id]["mesh"], at * Transform3D(Basis(), parts[id]["at"])])
	_frame = Shards.new()
	add_child(_frame)
	_frame.build(chunks, AABB(Vector3(10, -1, Z - 8), Vector3(48, 26, 44)))


func _build_art() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var layers := {}
	for i in _frame.names.size():
		var id := _frame.names[i]
		var home := _frame.homes[i].origin
		var bits := id.split("_")
		var level := int(bits[2])
		# Folded flat about its feet, then heaped so nothing lands inside the lane.
		var reach := clampf(home.y * 0.72 + (1.5 if bits[3] == "f" else -1.0), 0.5, 13.0)
		var p := Vector3(home.x + rng.randf_range(-1.2, 1.2), 0, Z + 3.0 + reach)
		var on := _line.project(p, TRACK_S, 40.0)
		var clear := KEEP + 3.2
		if on.y < clear:
			var q := _line.point(clampf(on.x, FROM_S + 4.0, TO_S - 4.0), clear + rng.randf() * 0.8)
			p.x = q.x
			p.z = q.z
		var bin := "%d_%d" % [int(p.x / 6.0), int(p.z / 5.0)]
		var layer: int = layers.get(bin, 0)
		layers[bin] = layer + 1
		p.y = 0.3 + layer * 0.34
		var turn := (
			Basis(Vector3.UP, rng.randf_range(-0.45, 0.45))
			* Basis.from_euler(Vector3(PI * 0.5 + rng.randf_range(-0.22, 0.08), 0, rng.randf_range(-0.1, 0.1)))
		)
		_rest.append(Transform3D(turn, p))
		var start := LETS_GO + (home.x - CUT.x) / 27.0 * 0.45 + rng.randf() * 0.12
		_when.append(Vector2(start, minf(1.15 + 0.22 * level, FALL - 0.4 - start)))
	var across := _line.right(TRACK_S)
	for l: Array in LENGTHS:
		var m := TownKit.place(self, part(MODEL, l[0]), Transform3D.IDENTITY)
		_lengths.append(m)
		var slope := (height(l[1] + 4.0) - height(l[1] - 4.0)) / 8.0
		_length_home.append(Transform3D(Basis(Vector3.BACK, atan(slope)), Vector3(l[1], height(l[1]), Z)))
		var way := across.rotated(Vector3.UP, 0.75 if l[0] == "flat_c" else 0.0)
		var tip: float = {"flat_a": 0.09, "flat_b": 0.0, "flat_c": 0.12}[l[0]]
		var flat := Basis(-way, Vector3.UP, (-way).cross(Vector3.UP)) * Basis(Vector3.BACK, tip)
		var at := _line.point(TRACK_S) + across * -float(l[2])
		at.y = l[3]
		_length_rest.append(Transform3D(flat, at))
	for i in SPILL.size():
		var x := 24.0 + i * 3.0
		var slope := atan((height(x + 1.0) - height(x - 1.0)) / 2.0)
		_train.append(TownKit.place(self, part(MODEL, "car_front" if i == 0 else "car"), Transform3D.IDENTITY))
		_train_home.append(
			Transform3D(Basis(Vector3.BACK, slope), Vector3(x, height(x) + 0.3, Z)).translated_local(
				Vector3.UP * 0.02
			)
		)
	# Splintered boards: a carpet of them where it lands, some trodden flat in the lane.
	_tumble = TownKit.tumbling("wood_boards", Vector3(1.05, 0.8, 0.62))
	_bits = Node3D.new()
	add_child(_bits)
	var lists := {"plank_0": [], "plank_1": [], "plank_2": [], "plank_3": []}
	for i in 900:
		var in_lane := i % 7 == 0
		var s := rng.randf_range(FROM_S - 3.0, TO_S + 2.0)
		var lat := rng.randf_range(-5.4, KEEP) if in_lane else KEEP + 0.7 + absf(rng.randfn(0.0, 6.5))
		if i % 11 == 0:  # packed against the track where it crosses the road
			s = TRACK_S + rng.randf_range(1.2, 2.6) * (1.0 if rng.randf() < 0.5 else -1.0)
			lat = rng.randf_range(-6.0, 5.0)
		var p := _line.point(s, lat)
		p.y = 0.07 if in_lane or i % 11 == 0 else 0.1 + rng.randf() * 0.5 * smoothstep(3.0, 7.0, lat)
		var from := Vector3(rng.randf_range(CUT.x, CUT.y), rng.randf_range(4.0, 17.0), Z + rng.randf_range(0, 6))
		var kind := "plank_3" if in_lane else "plank_%d" % rng.randi_range(0, 3)
		TownKit.add_bit(
			lists[kind], rng, p, from, LETS_GO + rng.randf_range(0.5, 1.4), rng.randf_range(1.0, 1.9), 0.9
		)
	for id: String in lists:
		TownKit.scatter(part(MODEL, id), lists[id], _bits, _tumble)
	var at := _line.point(TRACK_S, 10.0)
	_heap = TownKit.place(
		self,
		mound(Vector3(10.0, 0.9, 7.5), 4, Color(0.8, 0.7, 0.6)),
		Transform3D(Basis(), at),
		MatLib.get_material(&"dirt")
	)


## Smooth hump over the fallen track, all the way across the road.
func _hump() -> ArrayMesh:
	var profile := [[-3.0, -0.06], [-1.9, 0.1], [-1.0, 0.24], [1.0, 0.24], [1.9, 0.1], [3.0, -0.06]]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lats := [-7.2, -6.4, -5.6, -2.8, 0.0, 2.8, 5.6]
	for lat: float in lats:
		for q: Array in profile:
			var p := _line.point(TRACK_S + q[0], lat)
			var crown := 0.07 * (1.0 - clampf(absf(lat) / 5.6, 0.0, 1.0))
			p.y = crown + q[1] * (1.0 if lat > -7.0 else 0.0)
			st.add_vertex(p)
	var w := profile.size()
	for r in lats.size() - 1:
		for c in w - 1:
			var a := r * w + c
			for i: int in [a, a + 1, a + w, a + 1, a + w + 1, a + w]:
				st.add_index(i)
	st.generate_normals()
	return st.commit()


func _build_bodies() -> void:
	_standing_body = TownKit.body(self, Car.LAYER_SCENERY)
	TownKit.add_shape(_standing_body, TownKit.box(Vector3(27, 5, 7)), Transform3D(Basis(), Vector3(33.5, 2.5, Z)))
	for x: Vector2 in [Vector2(-110, 20), Vector2(47, 116)]:
		var side := TownKit.body(self, Car.LAYER_SCENERY)
		TownKit.add_shape(
			side, TownKit.box(Vector3(x.y - x.x, 5, 7)), Transform3D(Basis(), Vector3((x.x + x.y) * 0.5, 2.5, Z))
		)
	_down_body = TownKit.body(self, Car.LAYER_SCENERY)
	TownKit.bank_wall(_line, PackedVector2Array(FUNNEL), _down_body)
	for i in SPILL.size():
		TownKit.add_shape(
			_down_body,
			TownKit.box(Vector3(2.2, 2.0, 2.2)),
			Transform3D(Basis(), (SPILL[i][0] as Vector3) + Vector3.UP * 0.6)
		)
	var deck := TownKit.body(_down_body, Car.LAYER_GROUND)
	deck.set_meta(&"surface", &"boards")
	TownKit.add_shape(deck, TownKit.trimesh(_hump()))


func _pose(t: float) -> void:
	_live = _live or (t > 0.0 and t < FALL)
	var lean: float = [0.0, 0.012, 0.035][2 if t > 0.0 else _stage]
	lean += 0.1 * smoothstep(0.0, LETS_GO + 0.3, t)
	var foot := Vector3(0, 0, Z + 2.5)
	for i in _rest.size():
		var home := _lean(_frame.homes[i], foot, lean)
		var k := clampf((t - _when[i].x) / _when[i].y, 0.0, 1.0)
		if k > 0.0:
			# It goes over as a wall at first, then each frame finds its own place.
			var fall := _lean(home, foot, 1.45 * k * k)
			var rest := _rest[i]
			var w := smoothstep(0.25, 1.0, k)
			var q := fall.basis.get_rotation_quaternion().slerp(rest.basis.get_rotation_quaternion(), w)
			home = Transform3D(Basis(q), fall.origin.lerp(rest.origin, w))
		_frame.place(i, home)
	var parted := t > 0.05
	_mid.visible = not parted
	_mid.transform = _lean(Transform3D(Basis(), Vector3(0, 0, Z)), foot, lean)
	_mid.set_instance_shader_parameter(&"alive", [1.0, 0.75, 0.4][_stage])
	for i in _lengths.size():
		_lengths[i].visible = parted
		var from := _lean(_length_home[i], foot, lean)
		_lengths[i].transform = _throw(from, _length_rest[i], LETS_GO + 0.1 + i * 0.12, 2.2 + i * 0.2, t, 4.0)
	for i in _train.size():
		var from := _lean(_train_home[i], foot, lean)
		if t <= 0.0:
			_train[i].transform = from
			continue
		var tip: Vector3 = SPILL[i][1]
		var rest := Transform3D(
			Basis(Vector3.UP, tip.y) * Basis(Vector3.RIGHT, tip.x) * Basis(Vector3.BACK, tip.z), SPILL[i][0]
		)
		_train[i].transform = _throw(from, rest, LETS_GO + 0.25 + i * 0.1, 2.1, t, 7.0)
	_heap.visible = t > LETS_GO + 2.0
	_heap.scale.y = clampf((t - LETS_GO - 2.0) / 0.3, 0.02, 1.0)
	_bits.visible = t > 0.0
	_tumble.set_shader_parameter(&"clock", t)
	_pose_knocked(t)


static func _lean(at: Transform3D, foot: Vector3, a: float) -> Transform3D:
	var turn := Basis(Vector3.RIGHT, a)
	return Transform3D(turn * at.basis, foot + turn * (at.origin - foot))


## From one pose to another through the air, with a knock and a half settle at the end.
static func _throw(
	from: Transform3D, to: Transform3D, start: float, seconds: float, t: float, gravity: float
) -> Transform3D:
	var k := clampf((t - start) / seconds, 0.0, 1.0)
	var q := from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), smoothstep(0.0, 1.0, k))
	return Transform3D(Basis(q), TownKit.arc(from.origin, to.origin, k, seconds, gravity))


func _show_cracks(stage: int) -> void:
	_stage = stage
	_pose(0.0)


func _hazards(t: float) -> Array[Hazard]:
	var out: Array[Hazard] = []
	if t < LETS_GO + 1.7 or t > LETS_GO + 2.9:
		return out
	var s := FROM_S + 4.0
	while s < TO_S - 2.0:
		var at := _line.point(s, 7.6) + Vector3.UP * 1.2
		out.append(Hazard.new(Transform3D(Basis.looking_at(_line.tangent(s)), at), Vector3(4.4, 1.8, 2.2)))
		s += 4.0
	var across := _line.point(TRACK_S, 0.0) + Vector3.UP * 0.8
	out.append(Hazard.new(Transform3D(Basis.looking_at(_line.tangent(TRACK_S)), across), Vector3(6.0, 1.2, 1.1)))
	return out


func impacts() -> Array:
	return [
		[LETS_GO + 1.5, _line.point(TRACK_S - 6.0, 12.0) + Vector3.UP, 0.6],
		[LETS_GO + 2.3, _line.point(TRACK_S, 2.0) + Vector3.UP * 0.5, 1.0],
		[LETS_GO + 3.0, _line.point(TRACK_S + 6.0, 9.0) + Vector3.UP * 0.5, 0.5],
	]


func _set_down(down: bool) -> void:
	_start_clock(down)
	TownKit.enable(_standing_body, not down)
	TownKit.enable(_down_body, down)


func _puff(at: Vector3, size: float, amount: int) -> void:
	Fx.dust(get_parent(), at, size, Color(0.52, 0.41, 0.32, 0.45), amount)


func _on_cracked(piece: int, stage: int) -> void:
	if piece == index:
		_puff(Vector3(30.0 + stage * 5.0, 2.0, Z + 3.5), 1.0 + 0.3 * stage, 14)


func _on_falling(piece: int) -> void:
	if piece == index:
		for x: float in [22.0, 33.0, 45.0]:
			_puff(Vector3(x, 1.0, Z + 3.5), 1.0, 9)


func _on_impact(piece: int, at: Vector3, strength: float) -> void:
	if piece != index:
		return
	for k: float in [-9.0, -3.0, 3.0, 9.0]:
		_puff(at + _line.tangent(TRACK_S) * k, 1.0 + strength, 11)
