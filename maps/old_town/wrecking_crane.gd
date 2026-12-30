class_name WreckingCrane
extends DemolitionPiece
## Piece B. A crane in the infield knocks down the corner house on the main straight.
## What is left is a bumpy lane of rubble between two stubs of wall: a shortcut from the
## main straight to the back straight.
##
## Angles of crane and ball are degrees round the crane, 0 at the house, growing northward.

const HOUSE_S := 98.0
const HOUSE_LAT := -19.7
const HALF_HOUSE := Vector2(6.25, 6.5)
const CRANE := Vector3(33.3, 0, -6.0)
const BOOM := 36.1
const BOOM_FOOT := Vector3(0.2, 1.9, -1.9)
const BOOM_TILT := 33.0
const CABLE := 16.3
const LANE: Array[Vector2] = [
	Vector2(-15, 37.6),
	Vector2(-8, 35.4),
	Vector2(-0.5, 30),
	Vector2(3.8, 22),
	Vector2(5, 12.5),
	Vector2(4, 1.5),
	Vector2(0.2, -10),
	Vector2(-5.6, -19.5),
	Vector2(-13, -26),
	Vector2(-22, -28.4)
]
const HALF_LANE := 3.0
## Where the rubble banks begin, and the wall inside them that keeps cars on the lane.
const BANK := 3.3
const WALL := 4.05
## Rubble spilt over the pavement east of the way in, as (distance, metres across). It
## keeps cars that stay on the main road from nosing into the ruins' far side.
const APRON: Array[Vector2] = [Vector2(98.0, -9.6), Vector2(102.5, -9.8), Vector2(107.0, -11.0), Vector2(112.0, -13.3)]
const HIT := 0.6
const HIT_AGAIN := 2.45
const COLLAPSE := 2.55
const FALL := 4.7
const SETTLE := 2.2
const IDLE := 30.0
const READY := 14.0
const REST := -14.5
## [seconds, degrees, degrees a second]
const SLEW := [
	[-3.0, 14.0, 0.0], [-1.4, 34.0, 0.0], [0.35, 3.0, 0.0], [1.35, 20.0, 0.0], [2.3, 0.0, 0.0], [4.3, 7.0, 0.0]
]
## Chunks already gone after one charge, and after two.
const GONE := [
	[],
	["wall_back_1_1", "wall_back_0_2", "wall_right_2_2"],
	["wall_back_1_1", "wall_back_0_2", "wall_right_2_2", "roof_2_0", "wall_left_2_2", "wall_back_1_2", "wall_right_1_2"]
]
## After two charges these hang: [name, shift, turn].
const SAGGING := [
	["wall_front_0_2", Vector3(-0.16, -0.1, 0.22), Vector3(0.075, 0.0, 0.04)],
	["wall_front_1_2", Vector3(0.0, -0.05, 0.14), Vector3(0.05, 0.0, 0.0)],
	["wall_back_0_1", Vector3(0.1, -0.12, -0.15), Vector3(-0.05, 0.03, 0.05)],
	["wall_left_1_2", Vector3(-0.12, -0.05, 0.0), Vector3(0.0, 0.0, 0.045)],
	["roof_1_0", Vector3(0.0, -0.55, 0.1), Vector3(-0.02, 0.0, -0.17)],
	["roof_0_1", Vector3(0.0, -0.3, 0.0), Vector3(0.06, 0.0, 0.07)],
	["upper_1_0", Vector3(0.0, -0.7, 0.2), Vector3(-0.17, 0.0, -0.1)],
	["escape_front_1_1", Vector3(0.1, -0.25, 0.2), Vector3(0.03, 0.05, 0.09)],
	["tank_roof_0_0", Vector3(0.1, -0.3, 0.0), Vector3(-0.05, 0.0, -0.13)]
]
## Pancaked: these end up under the lane.
const BURIED := ["floor", "roof_1", "upper_0", "shop_front_0"]

var ruins: RouteMap.Branch

var _main: TrackLine
var _lane: TrackLine
var _block := Transform3D.IDENTITY
var _stage := 0
var _live := false
var _clock := 0.0
## Lane distance where it enters and leaves the house.
var _in := 0.0
var _out := 0.0
var _house: Shards
var _rest: Array[Transform3D] = []
## Start and length of each chunk's fall; a start of INF means it stands for good.
var _when: Array[Vector2] = []
var _is_stub: Array[bool] = []
var _gates: Shards
var _gate_list: Array = []
var _gate_rest: Array[Transform3D] = []
var _rubble: MeshInstance3D
var _apron: MeshInstance3D
var _bits: Node3D
var _spill: Node3D
var _tumble: ShaderMaterial
var _cab: Node3D
var _ball: MeshInstance3D
var _rope: MeshInstance3D
## Way from the crane to the point it hits.
var _aim := Vector3.FORWARD
var _swing: Array = []
var _ball_rest := Vector3.ZERO
var _standing_body: StaticBody3D
var _down_body: StaticBody3D
var _gate_body: StaticBody3D
var _noise := FastNoiseLite.new()


func setup(map: GameMap) -> void:
	index = 1
	title = "Wrecking ball"
	fall_seconds = FALL
	_noise.seed = 21
	_noise.frequency = 0.3
	_main = map.routes.main
	var points := PackedVector3Array()
	for p in LANE:
		points.append(Vector3(p.x, 0, p.y))
	ruins = map.routes.add_branch(&"ruins", points, HALF_LANE, 2)
	ruins.speed = 17.0
	ruins.appeal = 0.8
	_lane = ruins.line
	var at := _main.point(HOUSE_S, HOUSE_LAT)
	at.y = 0.0
	_block = Transform3D(Basis.looking_at(-_main.right(HOUSE_S)), at)
	badge_standing = at + Vector3.UP * 14.0
	badge_down = at + Vector3.UP * 4.5
	for c: Vector2 in [Vector2(-7.8, 8.6), Vector2(7.8, 8.6), Vector2(8.6, -9.0), Vector2(-7.4, -9.0)]:
		var p := _block * Vector3(c.x, 0, c.y)
		landing_zone.append(Vector2(p.x, p.z))
	_find_house_on_lane()
	_build_house()
	_build_crane()
	_build_rubble()
	_build_bricks()
	_build_bodies()
	Bus.piece_impact.connect(_on_impact)
	Bus.piece_falling.connect(_on_falling)
	Bus.piece_cracked.connect(_on_cracked)


## Metres from the shortcut's middle, for whoever wants to put something in the infield.
func off_lane(p: Vector3) -> float:
	var on := _lane.project(p)
	return Vector2(p.x, p.z).distance_to(Vector2(_lane.point(on.x).x, _lane.point(on.x).z))


func footprint() -> Transform3D:
	return _block


func _find_house_on_lane() -> void:
	var inverse := _block.affine_inverse()
	_in = INF
	var u := 0.0
	while u < _lane.length:
		if absf((inverse * _lane.point(u)).z) < HALF_HOUSE.y:
			_in = minf(_in, u)
			_out = u
		u += 0.25


# The house


func _build_house() -> void:
	var parts := TownKit.parts("block_b")
	var chunks := []
	for id: String in parts:
		chunks.append([id, parts[id]["mesh"], Transform3D(Basis(), parts[id]["at"])])
	_house = Shards.new()
	add_child(_house)
	_house.transform = _block
	_house.build(chunks, AABB(Vector3(-12, -1, -12), Vector3(24, 18, 24)))
	_house.node.name = "house_block_b"
	_house.node.lod_bias = 0.5
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var inverse := _block.affine_inverse()
	var layers := {}
	for i in chunks.size():
		var id: String = chunks[i][0]
		var box: AABB = (chunks[i][1] as Mesh).get_aabb()
		var home: Vector3 = (chunks[i][2] as Transform3D).origin
		var stub := _stands(id, home, box)
		_is_stub.append(stub)
		if stub:
			var lean := Basis.from_euler(
				Vector3(rng.randf_range(-0.02, 0.02), 0.0, -signf(home.x) * rng.randf_range(0.0, 0.035))
			)
			_rest.append(Transform3D(lean, home + Vector3(signf(home.x) * 0.06, -0.05, 0.0)))
			_when.append(Vector2(COLLAPSE + 0.3, 0.5))
			continue
		var rest := inverse * _chunk_rest(id, _block * home, box, rng, layers)
		_rest.append(rest)
		var from_hit := Vector2(home.x - 3.0, home.z + 6.5).length() / 14.0
		var row := clampf(home.y / 11.0, 0.0, 1.0)
		var start := COLLAPSE + from_hit * 0.6 + row * 0.22 + rng.randf() * 0.1
		if id == "wall_back_1_0":  # the first blow
			start = HIT
		elif id == "wall_back_0_1":  # the second
			start = HIT_AGAIN
		var seconds := 0.45 + sqrt(2.0 * maxf(home.y - rest.origin.y, 0.2) / 12.0)
		_when.append(Vector2(start, minf(seconds, FALL - 0.15 - start)))


## Side walls clear of the lane stay up at street level; two far corners keep a storey more.
func _stands(id: String, home: Vector3, box: AABB) -> bool:
	if id in ["wall_right_0_1", "wall_left_0_1"]:
		return true
	if not (id.begins_with("wall") and id.ends_with("_0")):
		return false
	for x: float in [box.position.x, box.end.x]:
		for z: float in [box.position.z, box.end.z]:
			if off_lane(_block * (home + Vector3(x, 0, z))) < BANK + 0.35:
				return false
	return true


func _chunk_rest(id: String, home: Vector3, box: AABB, rng: RandomNumberGenerator, layers: Dictionary) -> Transform3D:
	var on := _lane.project(home)
	if BURIED.any(func(b: String) -> bool: return id.begins_with(b)):
		var flat := Basis(Vector3.UP, _block.basis.get_euler().y + rng.randf_range(-0.12, 0.12))
		var p := home
		p.y = 0.0
		if id.begins_with("shop"):
			flat *= Basis(Vector3.RIGHT, PI * 0.5)
			p += _block.basis.z * 0.4
			p.y = -0.25
		return Transform3D(
			flat * Basis.from_euler(Vector3(rng.randf_range(-0.03, 0.03), 0, rng.randf_range(-0.03, 0.03))), p
		)
	if id == "tank_roof_0_0":
		return _block * Transform3D(Basis.from_euler(Vector3(0.35, 0.6, -1.45)), Vector3(10.2, 1.35, 1.2))
	if id == "shop_front_1_0":
		return _block * Transform3D(Basis.from_euler(Vector3(1.32, -0.18, 0.05)), Vector3(4.7, 0.55, 8.0))
	if id.begins_with("escape"):
		return _block * Transform3D(Basis.from_euler(Vector3(0.9, 0.5, 1.2)), Vector3(6.4, 1.5, 7.0))
	var side := signf(on.y)
	var bin := "%d_%d" % [int(side), int(on.x / 4.0)]
	var layer: int = layers.get(bin, 0)
	layers[bin] = layer + 1
	var u := clampf(on.x + rng.randf_range(-1.0, 1.0), _in - 0.6, _out + 2.4)
	var slab := id.begins_with("roof") or id.begins_with("upper")
	var tilt := rng.randf_range(0.8, 1.0) if slab else rng.randf_range(0.25, 0.75)
	var reach := minf(box.size.y, 3.6) * 0.5 * cos(tilt)
	var v := side * (BANK + 0.3 + (1.9 if slab else reach + rng.randf_range(0.0, 0.7)))
	var to_lane := -_lane.right(u) * side
	var along := _lane.tangent(u).rotated(Vector3.UP, rng.randf_range(-0.35, 0.35))
	var up := (Vector3.UP * cos(tilt) + to_lane * sin(tilt)).normalized()
	along = (along - up * along.dot(up)).normalized()
	# Axes of the piece as it was built: its face, and its longer way.
	var face := Vector3.UP
	var long := Vector3.BACK
	if not slab:
		face = Vector3.BACK if box.size.z < box.size.x else Vector3.RIGHT
		long = Vector3.UP.cross(face)
		if layer % 2 == 1:
			face = -face
	var was := Basis(long, face, long.cross(face))
	var now := Basis(along, up, along.cross(up))
	var p := _lane.point(u, v)
	p.y = _bank(u, v) + 0.12 + layer * 0.2 + (0.9 if slab else sin(tilt) * 0.5)
	return Transform3D(now * was.inverse(), p)


# The lane and its banks


## 1 inside the house's outline, fading over a few metres beyond it.
func _mound(u: float) -> float:
	return smoothstep(_in - 5.0, _in + 0.5, u) * (1.0 - smoothstep(_out - 0.5, _out + 6.5, u))


## 1 along the infield, 0 where the lane runs over pavement and road.
func _guard(u: float) -> float:
	return smoothstep(11.6, 14.0, absf(_main.project(_lane.point(u)).y))


func _bank(u: float, v: float) -> float:
	var patchy := 0.55 + 0.6 * _noise.get_noise_2d(u * 0.9, signf(v) * 40.0)
	var high := lerpf(patchy * _guard(u), 1.25, _mound(u))
	var x := absf(v)
	return high * smoothstep(BANK - 0.1, BANK + 1.7, x) * (1.0 - smoothstep(BANK + 2.6, BANK + 5.2, x))


## Drivable surface: low waves, never steep.
func _bed(u: float, v: float) -> float:
	var bumps := sin(u * 1.15 + v * 0.5) * 0.035 + sin(u * 2.1 - v * 1.3) * 0.018
	return _mound(u) * (0.3 + bumps) - 0.07 * (1.0 - _mound(u))


func _lane_mesh(drawn: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := 9.0 if drawn else WALL + 0.4
	var rows := int(_lane.length / (0.45 if drawn else 0.6))
	var cols := 48 if drawn else 14
	for r in rows + 1:
		var u := _lane.length * r / rows
		var guard := _guard(u)
		for k in cols + 1:
			var v := lerpf(-half, half, k / float(cols))
			var p := _lane.point(u, v)
			var y := _bed(u, v)
			if drawn:
				var lumps := (
					_noise.get_noise_2d(p.x * 6.0, p.z * 6.0) * 0.42 + _noise.get_noise_2d(p.x * 17.0, p.z * 17.0) * 0.2
				)
				var bank := _bank(u, v)
				var solid := clampf(maxf(bank * 2.0, _mound(u) * 0.12), 0.0, 1.0)
				# Out in the open only patches of brick dust show through.
				y += bank * 1.05 + lumps * solid - 0.12 * smoothstep(BANK + 4.0, half, absf(v))
				y += _noise.get_noise_2d(p.x * 2.0 + 90.0, p.z * 2.0) * 0.12 * (1.0 - _mound(u)) * guard
				y -= 0.3 * (1.0 - maxf(guard, _mound(u)))
			st.set_uv(Vector2(v, u))
			st.add_vertex(Vector3(p.x, y, p.z))
	for r in rows:
		for k in cols:
			var a := r * (cols + 1) + k
			for i: int in [a, a + cols + 1, a + 1, a + 1, a + cols + 1, a + cols + 2]:
				st.add_index(i)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


func _build_rubble() -> void:
	var stuff := MatLib.get_material(&"rubble")
	_rubble = TownKit.place(self, _lane_mesh(true), Transform3D.IDENTITY, stuff)
	_apron = TownKit.place(self, TownKit.bank(_main, APRON, 1.7, 0.85), Transform3D.IDENTITY, stuff)


func _build_bricks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 63
	_tumble = TownKit.tumbling()
	_bits = Node3D.new()
	add_child(_bits)
	var lists := {"brick": [], "half": [], "lump_0": [], "lump_1": [], "lump_2": []}
	for i in 1900:
		var in_lane := i % 9 == 0
		var u := rng.randfn((_in + _out) * 0.5, 6.0)
		if i % 5 == 1:  # a thin trail along the whole way
			u = rng.randf_range(_in - 12.0, _out + 32.0)
		var v := (
			rng.randf_range(-BANK, BANK)
			if in_lane
			else (BANK + absf(rng.randfn(0.4, 2.2))) * (1.0 if rng.randf() < 0.5 else -1.0)
		)
		var p := _lane.point(u, v)
		var lat := absf(_main.project(p).y)
		if u < 1.0 or u > _lane.length - 1.0 or lat < 10.2:
			continue
		p.y = maxf(_bed(u, v) + _bank(u, v), -0.04) + (0.015 if in_lane else 0.07)
		var pick := rng.randi_range(0, 7 if in_lane else 10)
		var kind: String = [
			"brick", "half", "half", "brick", "half", "brick", "half", "brick", "lump_0", "lump_1", "lump_2"
		][pick]
		var from := (
			_block
			* Vector3(
				rng.randf_range(-HALF_HOUSE.x, HALF_HOUSE.x),
				rng.randf_range(1.0, 10.5),
				rng.randf_range(-HALF_HOUSE.y, HALF_HOUSE.y)
			)
		)
		from = from.lerp(Vector3(p.x, from.y, p.z), 0.45)
		var t0 := COLLAPSE + rng.randf_range(0.1, 1.2)
		TownKit.add_bit(
			lists[kind],
			rng,
			p,
			from,
			t0,
			minf(0.95 * sqrt(from.y / 8.0) + 0.15, FALL + 0.4 - t0),
			0.85 if in_lane else 1.1
		)
	# What each blow knocks out.
	for i in 260:
		var first := i % 2 == 0
		var from := _block * Vector3(2.0 + rng.randfn(0.0, 1.3), 5.3 + rng.randfn(0.0, 1.2), -6.4)
		var p := (
			_block
			* Vector3(2.0 + rng.randfn(0.0, 2.6), 0.02, -7.6 - absf(rng.randfn(0.0, 1.6)) * (1.0 if first else 1.4))
		)
		TownKit.add_bit(
			lists["half" if i % 3 else "brick"],
			rng,
			p,
			from,
			(HIT if first else HIT_AGAIN) + rng.randf() * 0.08,
			rng.randf_range(0.7, 1.1)
		)
	for id: String in lists:
		TownKit.scatter(TownKit.mesh("chimney_bits", id), lists[id], _bits, _tumble)
	# Heaps already lying at the foot of the damaged corners.
	_spill = Node3D.new()
	add_child(_spill)
	var still := TownKit.tumbling()
	still.set_shader_parameter(&"clock", 99.0)
	var heap := {"brick": [], "half": [], "lump_1": []}
	for i in 330:
		var corner := Vector3(4.6, 0, -8.2) if i % 3 else Vector3(-7.4, 0, 5.4)
		var r := absf(rng.randfn(0.0, 1.5))
		var a := rng.randf() * TAU
		var p := corner + Vector3(cos(a) * r * 1.3, maxf(0.62 - r * 0.35, 0.0) * rng.randf() + 0.02, sin(a) * r * 0.7)
		if absf(p.x) < HALF_HOUSE.x + 0.2 and absf(p.z) < HALF_HOUSE.y + 0.2:
			continue
		TownKit.add_bit(heap[["brick", "half", "lump_1"][i % 3]], rng, _block * p, Vector3.INF, -1.0, 0.1)
	for id: String in heap:
		TownKit.scatter(TownKit.mesh("chimney_bits", id), heap[id], _spill, still)


# The crane


func _build_crane() -> void:
	var root := Node3D.new()
	root.name = "crane"
	add_child(root)
	root.position = CRANE
	TownKit.place(root, TownKit.mesh("crane", "crawler"), Transform3D(Basis(Vector3.UP, 1.1), Vector3.ZERO))
	_cab = TownKit.place(root, TownKit.mesh("crane", "house"), Transform3D.IDENTITY)
	var tilt := deg_to_rad(BOOM_TILT)
	TownKit.place(_cab, TownKit.mesh("crane", "boom"), Transform3D(Basis(Vector3.RIGHT, tilt), BOOM_FOOT))
	var tip := _tip_local()
	var mast := Vector3(0.2, 5.3, 1.7)
	for x: float in [-0.3, 0.3]:
		TownKit.place(
			_cab,
			TownKit.mesh("crane", "cable"),
			TownKit.stretched(tip + Vector3(x * 0.6, 0.3, 0), mast + Vector3(x, 0, 0))
		)
	_ball = TownKit.place(self, TownKit.mesh("crane", "ball"), Transform3D.IDENTITY)
	_rope = TownKit.place(self, TownKit.mesh("crane", "cable"), Transform3D.IDENTITY)
	var hit := _block * Vector3(2.0, 0, -HALF_HOUSE.y)
	_aim = hit - CRANE
	_aim.y = 0.0
	_aim = _aim.normalized()
	# Angles at which the ball meets the back wall, then the floors behind it.
	var first := _angle_at_depth(-HALF_HOUSE.y - 0.95)
	var second := _angle_at_depth(-HALF_HOUSE.y + 1.3)
	_swing = [
		[[-3.0, READY, 0.0], [-0.95, 43.0, 0.0], [HIT, first, -34.0]],
		[[HIT, first, 6.0], [1.55, 29.0, 0.0], [HIT_AGAIN, second, -32.0]]
	]
	# Straight under the boom, on the heap against the far wall, so no cable crosses the lane.
	_ball_rest = _tip(REST)
	_ball_rest.y = 2.7


func _tip_local() -> Vector3:
	var tilt := deg_to_rad(BOOM_TILT)
	return BOOM_FOOT + Vector3(0, sin(tilt), -cos(tilt)) * BOOM + Vector3(0, 0, -0.35)


func _way(degrees: float) -> Vector3:
	return _aim.rotated(Vector3.UP, -deg_to_rad(degrees))


func _tip(degrees: float) -> Vector3:
	return CRANE + Transform3D(Basis.looking_at(_way(degrees)), Vector3.ZERO) * _tip_local()


func _angle_at_depth(z: float) -> float:
	var inverse := _block.affine_inverse()
	var a := 40.0
	while a > -20.0 and (inverse * _tip(a)).z < z:
		a -= 0.1
	return a


## Smooth curve through [time, value, slope] keys.
static func _track(keys: Array, t: float) -> float:
	if t <= keys[0][0]:
		return keys[0][1]
	for i in keys.size() - 1:
		var a: Array = keys[i]
		var b: Array = keys[i + 1]
		if t <= b[0]:
			var d: float = b[0] - a[0]
			var k := (t - float(a[0])) / d
			var k2 := k * k
			var k3 := k2 * k
			return (
				(2.0 * k3 - 3.0 * k2 + 1.0) * float(a[1])
				+ (k3 - 2.0 * k2 + k) * d * float(a[2])
				+ (3.0 * k2 - 2.0 * k3) * float(b[1])
				+ (k3 - k2) * d * float(b[2])
			)
	return keys[-1][1]


## The ball hangs on its cable, so the further it trails the boom the higher it rides.
func _hang(slew: float, swing: float) -> Vector3:
	var tip := _tip(slew)
	var p := _tip(swing)
	var off := Vector2(p.x - tip.x, p.z - tip.z).length()
	p.y = tip.y - sqrt(maxf(CABLE * CABLE - off * off, 9.0))
	return p


func _crane_at(t: float) -> Array[Vector3]:
	var slew := _track(SLEW, t)
	if t == 0.0:
		slew = READY if _stage > 0 else IDLE
		return [_tip(slew), _hang(slew, slew), _way(slew)]
	var ball: Vector3
	if t <= HIT:
		ball = _hang(slew, _track(_swing[0], t))
	elif t <= HIT_AGAIN:
		ball = _hang(slew, _track(_swing[1], t))
	else:
		# It goes down with the floors and rolls out of the way.
		var from := _hang(_track(SLEW, HIT_AGAIN), _track(_swing[1], HIT_AGAIN))
		var k := clampf((t - HIT_AGAIN) / 1.5, 0.0, 1.0)
		ball = from.lerp(_ball_rest, smoothstep(0.0, 1.0, k))
		ball.y = (
			lerpf(from.y, _ball_rest.y, k * k)
			+ maxf(0.0, sin((t - HIT_AGAIN - 1.5) * 7.0)) * 0.25 * float(t < HIT_AGAIN + 1.95 and k >= 1.0)
		)
	return [_tip(slew), ball, _way(slew)]


func _pose_crane(t: float) -> void:
	var now := _crane_at(t)
	_cab.transform = Transform3D(Basis.looking_at(now[2]), Vector3.ZERO)
	var up := (now[0] - now[1]).normalized()
	var side := up.cross(Vector3(0.31, 0.2, 0.93)).normalized()
	_ball.transform = Transform3D(Basis(side, up, side.cross(up)), now[1])
	_rope.transform = TownKit.stretched(now[1] + up * 1.6, now[0])


# Fences across the way in and out


## The dressing offers every hoarding along the inner verge; the ones across the shortcut
## belong to this piece. `mesh` is null where a house hides the panel.
func claim_gate(mesh: Mesh, at: Transform3D, size: Vector3) -> bool:
	var near := INF
	for k in 5:
		near = minf(near, off_lane(at * Vector3(size.x * (k / 4.0 - 0.5), 0, 0)))
	if near > WALL + 0.5:
		return false
	TownKit.add_shape(_gate_body, TownKit.box(size), at.translated_local(Vector3.UP * size.y * 0.5))
	# Ends of the panel outside the lane stay shut for good.
	for k in 8:
		var bit := at.translated_local(Vector3(size.x * ((k + 0.5) / 8.0 - 0.5), size.y * 0.5, 0))
		if off_lane(bit.origin) > WALL - 0.2:
			TownKit.add_shape(_down_body, TownKit.box(Vector3(size.x / 8.0, size.y, size.z)), bit)
	if mesh:
		_gate_list.append(["gate", mesh, at])
	return true


## Call once every panel has been offered.
func finish() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 19
	var bounds := AABB(_lane.point(0.0), Vector3.ZERO)
	for gate: Array in _gate_list:
		var at: Transform3D = gate[2]
		bounds = bounds.expand(at.origin)
		var on := _lane.project(at.origin)
		# Flat on its face the way the lane runs, pushed toward the nearer side.
		var fall := at.basis.z if at.basis.z.dot(_lane.tangent(on.x)) > 0.0 else -at.basis.z
		var lie := Basis(Vector3.UP.cross(fall).normalized(), PI * 0.5 - 0.02) * at.basis
		lie = Basis(Vector3.UP, rng.randf_range(-0.45, 0.45)) * lie
		var p := (
			at.origin + _lane.right(on.x) * signf(on.y) * rng.randf_range(0.6, 1.6) + fall * rng.randf_range(0.1, 0.9)
		)
		p.y = 0.03 + 0.05 * (_gate_rest.size() % 2)
		_gate_rest.append(Transform3D(lie, p))
	_gates = Shards.new()
	add_child(_gates)
	_gates.build(_gate_list, bounds.grow(6.0))
	reset_piece()


# Collision


func _build_bodies() -> void:
	_standing_body = TownKit.body(self, Car.LAYER_SCENERY)
	var size := Vector3(HALF_HOUSE.x * 2.0, 10.6, HALF_HOUSE.y * 2.0)
	TownKit.add_shape(_standing_body, TownKit.box(size), _block.translated_local(Vector3.UP * size.y * 0.5))
	_standing_body.set_meta(&"fade", _house.node)
	_gate_body = TownKit.body(self, Car.LAYER_SCENERY)
	_down_body = TownKit.body(self, Car.LAYER_SCENERY)
	_down_body.set_meta(&"fade", _house.node)
	var u := 0.0
	while u < _lane.length:
		if absf(_main.project(_lane.point(u)).y) > 11.8:
			for side: float in [-1.0, 1.0]:
				var p := _lane.point(u, (WALL + 0.35) * side)
				if absf(_main.project(p).y) < 11.8:
					continue
				p.y = 0.8
				TownKit.add_shape(
					_down_body, TownKit.box(Vector3(0.7, 1.6, 2.5)), Transform3D(Basis.looking_at(_lane.tangent(u)), p)
				)
		u += 2.0
	TownKit.bank_wall(_main, APRON, _down_body)
	for side: float in [-1.0, 1.0]:
		var stub := _block.translated_local(Vector3(side * (HALF_HOUSE.x - 0.16), 2.0, 0.0))
		TownKit.add_shape(_down_body, TownKit.box(Vector3(0.4, 4.0, HALF_HOUSE.y * 2.0)), stub)
	var bed := TownKit.body(_down_body, Car.LAYER_GROUND)
	bed.set_meta(&"rough", true)
	TownKit.add_shape(bed, TownKit.trimesh(_lane_mesh(false)))
	var crane := TownKit.body(self, Car.LAYER_SCENERY)
	TownKit.add_shape(crane, TownKit.box(Vector3(5.6, 5.0, 5.6)), Transform3D(Basis(), CRANE + Vector3.UP * 2.5))


# Motion


func _physics_process(dt: float) -> void:
	super(dt)
	if state == State.WARNING:
		_pose(minf(_t - WARNING_SECONDS, -0.001))


## Below zero is the warning: the boom swings out and the ball builds up speed.
func _pose(t: float) -> void:
	_live = _live or (t != 0.0 and t < FALL)
	_pose_crane(t)
	_pose_house(t)
	_tumble.set_shader_parameter(&"clock", t)
	_bits.visible = t > 0.0
	_spill.visible = _stage > 0 or t != 0.0
	var rise := smoothstep(COLLAPSE + 1.0, FALL - 0.4, t)
	_rubble.visible = rise > 0.0
	_rubble.transform = Transform3D(
		Basis.from_scale(Vector3(1, maxf(rise, 0.01), 1)), Vector3.DOWN * 0.3 * (1.0 - rise)
	)
	_apron.visible = _rubble.visible
	_apron.transform = _rubble.transform
	for i in _gate_rest.size():
		var home := _gates.homes[i]
		var k := clampf((t - 3.3 - 0.07 * i) / 0.6, 0.0, 1.0)
		k *= k
		if k <= 0.0:
			_gates.place(i, home)
			continue
		var lie := _gate_rest[i]
		var turn := home.basis.get_rotation_quaternion().slerp(lie.basis.get_rotation_quaternion(), k)
		_gates.place(i, Transform3D(Basis(turn), home.origin.lerp(lie.origin, k)))


func _pose_house(t: float) -> void:
	var damage := 2 if t != 0.0 else _stage
	var gone: Array = GONE[damage]
	for i in _rest.size():
		var id := _house.names[i]
		if gone.has(id) and t < COLLAPSE + 1.0:
			_house.hide_chunk(i)
			continue
		var home := _house.homes[i]
		if damage == 2:
			for sag: Array in SAGGING:
				if sag[0] == id:
					home = Transform3D(Basis.from_euler(sag[2]), home.origin + (sag[1] as Vector3))
		var when := _when[i]
		var k := clampf((t - when.x) / maxf(when.y, 0.05), 0.0, 1.0)
		if gone.has(id):
			k = 1.0
		if k <= 0.0:
			# Shaken by each blow.
			var jolt := maxf(
				exp(-absf(t - HIT) * 9.0) * float(t >= HIT), exp(-absf(t - HIT_AGAIN) * 7.0) * float(t >= HIT_AGAIN)
			)
			home.origin += Vector3(sin(i * 2.0), 0.0, cos(i * 3.0)) * 0.05 * jolt
			_house.place(i, home)
			continue
		var rest := _rest[i]
		var turn := home.basis.get_rotation_quaternion().slerp(
			rest.basis.get_rotation_quaternion(), smoothstep(0.05, 1.0, k)
		)
		var p := home.origin.lerp(rest.origin, k)
		p.y = lerpf(home.origin.y, rest.origin.y, k * k)
		_house.place(i, Transform3D(Basis(turn), p))


func _show_cracks(stage: int) -> void:
	_stage = stage
	_pose(0.0)


func _hazards(t: float) -> Array[Hazard]:
	var out: Array[Hazard] = []
	if t <= HIT_AGAIN + 1.4:
		out.append(Hazard.new(Transform3D(Basis(), _crane_at(t)[1]), Vector3.ONE * 1.0))
	if t >= COLLAPSE + 0.5 and t <= FALL - 0.3:
		var half := Vector3(HALF_HOUSE.x + 0.6, 3.0, HALF_HOUSE.y + 0.8)
		out.append(Hazard.new(_block.translated_local(Vector3.UP * 2.5), half))
	return out


func impacts() -> Array:
	var back := _block * Vector3(2.0, 5.0, -HALF_HOUSE.y)
	return [
		[HIT, back, 0.55],
		[HIT_AGAIN, back, 0.75],
		[COLLAPSE + 0.95, _block * Vector3(0, 1, 0), 1.0],
		[FALL - 0.6, _block * Vector3(0, 1, HALF_HOUSE.y), 0.6]
	]


func _set_down(down: bool) -> void:
	if down:
		_clock = FALL if _live else FALL + SETTLE + 9.0
		_tumble.set_shader_parameter(&"clock", _clock)
		set_process(_live)
	else:
		_stage = 0
		set_process(false)
	_live = false
	TownKit.enable(_standing_body, not down)
	TownKit.enable(_gate_body, not down)
	TownKit.enable(_down_body, down)


## The last bricks keep rolling for a moment.
func _process(dt: float) -> void:
	_clock += dt
	_tumble.set_shader_parameter(&"clock", _clock)
	if _clock > FALL + SETTLE:
		set_process(false)


func _puff(at: Vector3, size: float, amount: int) -> void:
	Fx.dust(get_parent(), at, size, Color(0.62, 0.55, 0.47, 0.5), amount)


func _on_cracked(piece: int, stage: int) -> void:
	if piece != index:
		return
	_puff(_block * Vector3(3.5, 7.0, -7.0), 1.2, 14)
	if stage == 2:
		_puff(_block * Vector3(-6.4, 9.0, 5.5), 1.0, 12)


func _on_falling(piece: int) -> void:
	if piece == index:
		_puff(_block * Vector3(-6.0, 9.5, 5.0), 0.8, 8)


func _on_impact(piece: int, at: Vector3, strength: float) -> void:
	if piece != index:
		return
	if strength < 0.9:
		_puff(at, 1.0 + strength, 14)
		return
	for c: Vector2 in [
		Vector2(-5, -5), Vector2(5, -5), Vector2(-5, 3.5), Vector2(5, 3.5), Vector2(0, 0), Vector2(0, -8)
	]:
		_puff(_block * Vector3(c.x, 1.0, c.y), 1.9, 12)
