class_name Chimney
extends DemolitionPiece
## Piece A. Topples across the end of the main straight, breaks its back on the road and
## leaves a rubble ramp over the crushed middle.

const HEIGHT := 34.0
const STUMP := 3.5
const BASE_OFFSET := -21.0
const RADIUS_LOW := 2.3
const RADIUS_TOP := 1.65
## The ramp, in track terms: metres before and after the chimney, lane it fills.
const RAMP_BEFORE := 13.0
const RAMP_AFTER := 9.0
const RAMP_MIN := -4.6
const RAMP_MAX := 2.6
const RAMP_HEIGHT := 1.9
## Banks of spilt brick that steer a stray car back onto the ramp instead of into the
## pocket beside it: metres past the chimney, metres across.
const FUNNEL := [
	[Vector2(-19.0, -13.4), Vector2(-10.5, -7.6), Vector2(-4.0, -5.5), Vector2(-1.6, -5.1)],
	[Vector2(-19.0, 14.6), Vector2(-10.5, 5.9), Vector2(-4.0, 3.5), Vector2(-1.6, 3.1)]
]
const FALL := 3.4
const MODEL := "res://maps/old_town/models/chimney.glb"
const BITS := "res://maps/old_town/models/chimney_bits.glb"
## Shaft sections, in shaft metres. Rest is [sideways, slip outward, yaw, roll]; `lands` is
## when it stops. All meet the ground inside the collision boxes below.
const SECTIONS := {
	"low": {"mid": 6.6, "breaks": 2.35, "lands": 3.30, "rest": [0.18, 0.02, 0.035, 0.16], "whip": 0.0},
	"mid": {"mid": 13.2, "breaks": 2.35, "lands": 3.33, "rest": [-0.22, 0.42, -0.05, -0.12], "whip": 0.05},
	"high": {"mid": 26.3, "breaks": 2.15, "lands": 3.38, "rest": [0.12, 0.05, 0.045, 0.3], "whip": 0.14},
	"crown": {"mid": 31.6, "breaks": 2.15, "lands": 3.40, "rest": [-0.3, 0.85, -0.10, -0.5], "whip": 0.24}
}
## Where the shaft hinges: the front edge of the stump.
const HINGE := Vector3(0, 3.4, -2.2)
## Seconds of rolling bricks after the shaft is at rest. For looks only.
const SETTLE := 2.4

var s := 0.0
## World frame of the fall: origin at the base, -Z toward the landing.
var frame := Transform3D.IDENTITY

var _shaft: Node3D
var _standing_body: StaticBody3D
var _down_body: StaticBody3D
var _angles := PackedFloat32Array()
var _parts := {}
var _panels: Array[Array] = []
## The panels at rest, drawn as one.
var _lying: MeshInstance3D
var _plug: MeshInstance3D
var _pile: MeshInstance3D
var _banks: Array[MeshInstance3D] = []
var _spill: Node3D
var _bits: Node3D
var _brick: ShaderMaterial
var _tumble: ShaderMaterial
var _stage := 0
## True between the first moving pose and the reset, so a jump to DOWN shows no motion.
var _live := false
var _grain := FastNoiseLite.new()
var _clock := 0.0


func setup(map: GameMap, at_s: float) -> void:
	s = at_s
	index = 0
	title = "Chimney"
	fall_seconds = FALL
	var line := map.routes.main
	var base := line.point(s, BASE_OFFSET)
	base.y = 0.0
	var right := line.right(s)
	right.y = 0.0
	frame = Transform3D(Basis.looking_at(right.normalized()), base)
	badge_standing = base + Vector3.UP * 13.0
	badge_down = line.point(s, -10.0) + Vector3.UP * 4.0
	for c: Vector2 in [Vector2(-3.4, 1), Vector2(3.4, 1), Vector2(4.6, -HEIGHT - 3), Vector2(-4.6, -HEIGHT - 3)]:
		var p := frame * Vector3(c.x, 0, c.y)
		landing_zone.append(Vector2(p.x, p.z))
	var stretch := map.routes.add_stretch(s - RAMP_BEFORE - 2.0, s + RAMP_AFTER, 1)
	stretch.lat_min = RAMP_MIN
	stretch.lat_max = RAMP_MAX
	stretch.speed_min = 15.0
	_make_angles()
	_build(map)
	reset_piece()


## A toppling column, integrated once with fixed steps so every fall is the same.
func _make_angles() -> void:
	var steps := 240
	var a := 0.03
	var v := 0.0
	var raw := PackedFloat32Array([0.0])
	var dt := 0.02
	while a < PI * 0.5:
		v += 1.5 * 9.8 / HEIGHT * sin(a) * dt
		a += v * dt
		raw.append(minf(a, PI * 0.5))
	for i in steps + 1:
		var f := float(i) / steps * (raw.size() - 1)
		var k := mini(int(f), raw.size() - 2)
		_angles.append(lerpf(raw[k], raw[k + 1], f - k))


func _build(map: GameMap) -> void:
	_shaft = Node3D.new()
	add_child(_shaft)
	_build_art(map.routes.main)
	_standing_body = _solid(self)
	var post := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = RADIUS_LOW + 0.3
	cyl.height = 8.0
	post.shape = cyl
	post.position = frame.origin + Vector3.UP * 4.0
	_standing_body.add_child(post)

	_down_body = _solid(self)
	# Shaft either side of the crushed middle, as (from, to) along the fall.
	for part: Vector2 in [Vector2(STUMP, -BASE_OFFSET + RAMP_MIN), Vector2(-BASE_OFFSET + RAMP_MAX, HEIGHT)]:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(3.6, 3.6, part.y - part.x)
		shape.shape = box
		shape.transform = frame * Transform3D(Basis(), Vector3(0, 1.8, -(part.x + part.y) * 0.5))
		_down_body.add_child(shape)
	var ramp := ramp_mesh(map.routes.main)
	var ramp_node := RoadBuilder.add(_down_body, ramp, MatLib.get_material(&"rubble"))
	ramp_node.get_child(0).set_meta(&"rough", true)
	for side: Array in FUNNEL:
		TownKit.bank_wall(map.routes.main, _funnel(side), _down_body)
	# The pile drawn over it has the same top and proper sloping sides.
	ramp_node.mesh = null
	Bus.piece_impact.connect(_on_impact)
	Bus.piece_falling.connect(_on_falling)
	Bus.piece_cracked.connect(_on_cracked)


static func _solid(parent: Node) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = Car.LAYER_SCENERY
	parent.add_child(b)
	return b


## Height of the rubble at `along` metres past the chimney and `lat` metres across.
static func ramp_height(along: float, lat: float) -> float:
	var up := smoothstep(-RAMP_BEFORE, -1.5, along)
	var fall := 1.0 - smoothstep(1.2, RAMP_AFTER, along)
	var h := RAMP_HEIGHT * minf(up, fall)
	h += (sin(along * 1.9 + lat * 0.7) + sin(lat * 2.3 - along)) * 0.035 * h
	return h - 0.03


func ramp_mesh(line: TrackLine) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 34
	var cols := 16
	for r in rows + 1:
		var along := lerpf(-RAMP_BEFORE, RAMP_AFTER, r / float(rows))
		for k in cols + 1:
			# The outermost columns are the pile's sloping sides: nobody gets in under it,
			# and a car that missed the ramp can still climb on.
			var lat := lerpf(RAMP_MIN - 0.6, RAMP_MAX + 0.6, clampf((k - 1) / float(cols - 2), 0.0, 1.0))
			var top := ramp_height(along, lat)
			if k == 0 or k == cols:
				lat += 2.6 * (-1.0 if k == 0 else 1.0)
				top = -0.12
			var p := line.point(s + along, lat)
			p.y += top
			st.set_uv(Vector2(lat, along))
			st.add_vertex(p)
	for r in rows:
		for k in cols:
			var a := r * (cols + 1) + k
			for i: int in [a, a + cols + 1, a + 1, a + 1, a + cols + 1, a + cols + 2]:
				st.add_index(i)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


func angle_at(t: float) -> float:
	var f := clampf(t / FALL, 0.0, 1.0) * (_angles.size() - 1)
	var k := mini(int(f), _angles.size() - 2)
	return lerpf(_angles[k], _angles[k + 1], f - k)


func _pose(t: float) -> void:
	var a := angle_at(t)
	# Hinge on the edge it falls over.
	var hinge := Vector3(0, 0, -RADIUS_LOW * 0.8)
	var turn := Basis(Vector3.RIGHT, -a)
	_shaft.transform = frame * Transform3D(turn, hinge - turn * hinge)
	_live = _live or (t > 0.0 and t < FALL)
	_pose_art(t)


func _hazards(t: float) -> Array[Hazard]:
	var a := angle_at(t)
	if a < 0.9:
		return []
	var mid := _shaft.transform * Vector3(0, HEIGHT * 0.5, 0)
	return [Hazard.new(Transform3D(_shaft.transform.basis, mid), Vector3(2.0, HEIGHT * 0.5, 2.2))]


func impacts() -> Array:
	var y := Vector3.UP
	return [
		[FALL * 0.985, frame * Vector3(0, 0, -20) + y, 1.0],
		[FALL * 0.995, frame * Vector3(0, 0, -HEIGHT) + y, 0.8],
	]


func _set_down(down: bool) -> void:
	if down:
		_clock = FALL if _live else FALL + SETTLE + 9.0
		_tumble.set_shader_parameter(&"clock", _clock)
		set_process(_live)
	else:
		set_process(false)
	_live = false
	_down_body.visible = down
	_down_body.process_mode = Node.PROCESS_MODE_INHERIT if down else Node.PROCESS_MODE_DISABLED
	_standing_body.process_mode = Node.PROCESS_MODE_DISABLED if down else Node.PROCESS_MODE_INHERIT


# Looks. Nothing below touches collision, hazards or timing.


func _build_art(line: TrackLine) -> void:
	_grain.seed = 5
	_grain.frequency = 0.45
	_brick = MatLib.get_material(&"chimney_brick").duplicate()
	_tumble = MatLib.get_material(&"tumble").duplicate()
	var rng := RandomNumberGenerator.new()
	rng.seed = 90
	var root := (load(MODEL) as PackedScene).instantiate()
	for src: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var m := MeshInstance3D.new()
		m.name = src.name
		m.mesh = src.mesh
		for i in m.mesh.get_surface_count():
			var id := StringName(m.mesh.surface_get_material(i).resource_name)
			m.set_surface_override_material(i, _brick if id == &"chimney_brick" else MatLib.get_material(id))
		add_child(m)
		if SECTIONS.has(String(src.name)):
			_parts[String(src.name)] = m
		elif src.name == &"plug":
			_plug = m
			m.transform = frame
		elif src.name.begins_with("panel"):
			_panels.append(
				[
					m,
					src.position,
					_panel_rest(_panels.size(), rng),
					3.26 + rng.randf() * 0.14,
					rng.randf_range(1.9, 2.5)
				]
			)
		else:
			m.transform = frame
	root.free()
	_pile = MeshInstance3D.new()
	_pile.mesh = _pile_mesh(line)
	_pile.material_override = MatLib.get_material(&"rubble")
	add_child(_pile)
	for side: Array in FUNNEL:
		var bank := TownKit.bank(line, _funnel(side), 1.5, 0.8)
		_banks.append(TownKit.place(self, bank, Transform3D.IDENTITY, MatLib.get_material(&"rubble")))
	var lying := []
	for p in _panels:
		lying.append([(p[0] as MeshInstance3D).mesh, frame * (p[2] as Transform3D)])
	_lying = TownKit.place(self, TownKit.merge(lying), Transform3D.IDENTITY)
	for i in _lying.mesh.get_surface_count():
		var id := StringName(_lying.mesh.surface_get_material(i).resource_name)
		_lying.set_surface_override_material(i, _brick if id == &"chimney_brick" else MatLib.get_material(id))
	_bits = Node3D.new()
	add_child(_bits)
	_spill = Node3D.new()
	add_child(_spill)
	_scatter_bits(line, rng)


func _funnel(side: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Vector2 in side:
		out.append(Vector2(s + p.x, p.y))
	return out


## Curved slabs end up against the broken ends, clear of the lane over the top.
func _panel_rest(k: int, rng: RandomNumberGenerator) -> Transform3D:
	var spots := [
		Vector3(1.2, 1.1, 16.2),
		Vector3(-2.0, 0.7, 15.4),
		Vector3(2.9, 0.45, 15.1),
		Vector3(0.4, 1.2, 24.0),
		Vector3(3.0, 0.5, 24.9),
		Vector3(-2.9, 0.5, 24.6),
		Vector3(5.4, 0.3, 14.7),
		Vector3(-5.2, 0.25, 15.0),
		Vector3(5.6, 0.3, 25.3),
		Vector3(-1.6, 1.0, 16.6),
		Vector3(-5.8, 0.2, 25.6),
		Vector3(3.8, 0.3, 26.6)
	]
	var at: Vector3 = spots[k % spots.size()]
	var lean := Basis.from_euler(
		Vector3(
			rng.randf_range(-0.5, 0.5),
			rng.randf() * TAU,
			(PI * 0.5 if k % 2 == 0 else -PI * 0.5) + rng.randf_range(-0.35, 0.35)
		)
	)
	return Transform3D(lean, Vector3(at.x, at.y, -at.z))


## Where the shaft's axis point at height `y` is, and how far that part has tipped.
func _rigid(y: float, a: float) -> Vector3:
	return HINGE + Basis(Vector3.RIGHT, -a) * (Vector3(0, y, 0) - HINGE)


func _section_pose(id: String, t: float) -> Transform3D:
	var part: Dictionary = SECTIONS[id]
	var a := angle_at(t)
	var breaks: float = part.breaks
	var u := clampf((t - breaks) / (float(part.lands) - breaks), 0.0, 1.0)
	var w := u * u
	var y: float = part.mid
	var rest: Array = part.rest
	var r := lerpf(RADIUS_LOW, RADIUS_TOP, y / HEIGHT)
	var down := Vector3(rest[0], r * 0.93, -y - rest[1])
	var tip := lerpf(a, PI * 0.5, w) - sin(PI * u) * float(part.whip)
	var at := _rigid(y, a).lerp(down, w)
	# The second charge leaves the upper shaft standing a little out of true.
	if y > 9.9 and u < 1.0 and (t > 0.0 or _stage >= 2):
		at += Vector3(0.07, 0.0, -0.05) * (1.0 - w)
	var turn := Basis(Vector3.UP, rest[2] * w) * Basis(Vector3.RIGHT, -tip) * Basis(Vector3.UP, rest[3] * w)
	# Broken rings sag into an oval under their own weight.
	var sag := Basis.from_scale(Vector3(1.0 + 0.05 * w, 1.0 - 0.09 * w, 1.0))
	return Transform3D(sag * turn, at - sag * turn * Vector3(0, y, 0))


func _pose_art(t: float) -> void:
	for id: String in _parts:
		(_parts[id] as Node3D).transform = frame * _section_pose(id, t)
	var a := angle_at(t)
	_lying.visible = t >= FALL
	for p in _panels:
		(p[0] as Node3D).visible = t < FALL
		var middle: Vector3 = p[1]
		var rest: Transform3D = p[2]
		var u := clampf((t - p[4]) / (p[3] - p[4]), 0.0, 1.0)
		var w := u * u
		var from := Basis(Vector3.RIGHT, -a)
		var at := (HINGE + from * (middle - HINGE)).lerp(rest.origin, w)
		var q := from.get_rotation_quaternion().slerp(rest.basis.get_rotation_quaternion(), smoothstep(0.0, 1.0, u))
		(p[0] as Node3D).transform = frame * Transform3D(Basis(q), at)
	_plug.visible = t <= 0.0 and _stage < 2
	_spill.visible = not _plug.visible
	_brick.set_shader_parameter(&"cracked", 2.0 if t > 0.0 else float(_stage))
	var rise := smoothstep(FALL - 0.16, FALL, t)
	_pile.visible = rise > 0.0
	_pile.scale.y = maxf(rise, 0.01)
	for bank in _banks:
		bank.visible = _pile.visible
		bank.scale.y = _pile.scale.y
	_bits.visible = t > 0.0
	_tumble.set_shader_parameter(&"clock", t)


func _show_cracks(stage: int) -> void:
	_stage = stage
	_pose_art(0.0)


## Bricks keep rolling for a moment after the shaft has stopped.
func _process(dt: float) -> void:
	_clock += dt
	_tumble.set_shader_parameter(&"clock", _clock)
	if _clock > FALL + SETTLE:
		set_process(false)


func _pile_height(along: float, lat: float) -> float:
	var inside := ramp_height(along, clampf(lat, RAMP_MIN - 0.6, RAMP_MAX + 0.6))
	var over := maxf(maxf(RAMP_MIN - 0.4 - lat, lat - RAMP_MAX - 0.4), 0.0)
	var lumps := (
		(sin(along * 2.7 + lat * 1.9) * sin(lat * 3.1 - along * 1.3) + sin(along * 5.3 - lat * 4.1) * 0.5) * 0.09
	)
	var rough := clampf(over * 1.5 + 0.12, 0.0, 1.0) * clampf(inside * 2.0, 0.0, 1.0)
	# Thin parts dip under the road here and there, so the edge is ragged, not a line.
	var fringe := (1.0 - smoothstep(0.05, 0.5, inside)) * 0.16
	var broken := fringe * clampf(0.5 + _grain.get_noise_2d(lat, along) * 1.8, 0.0, 1.2)
	return inside * (1.0 - smoothstep(0.0, 2.7, over)) + lumps * rough - broken - (0.22 if over > 2.5 else 0.0)


func _pile_mesh(line: TrackLine) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 88
	var cols := 48
	for r in rows + 1:
		var along := lerpf(-RAMP_BEFORE - 1.0, RAMP_AFTER + 1.0, r / float(rows))
		for k in cols + 1:
			var lat := lerpf(RAMP_MIN - 3.3, RAMP_MAX + 3.3, k / float(cols))
			var p := line.point(s + along, lat)
			p.y += _pile_height(along, lat)
			st.set_uv(Vector2(lat, along))
			st.add_vertex(p)
	for r in rows:
		for k in cols:
			var a := r * (cols + 1) + k
			for i: int in [a, a + cols + 1, a + 1, a + 1, a + cols + 1, a + cols + 2]:
				st.add_index(i)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


func _scatter_bits(line: TrackLine, rng: RandomNumberGenerator) -> void:
	var lists := {"brick": [], "half": [], "lump_0": [], "lump_1": [], "lump_2": []}
	var spill := []
	# The crushed middle bursts outward over the ramp.
	for i in 1700:
		var along := rng.randfn(-2.6, 6.4)
		var lat := rng.randf_range(RAMP_MIN - 3.2, RAMP_MAX + 3.0)
		if along < -17.5 or along > 12.5:
			continue
		var in_lane := lat > RAMP_MIN + 0.3 and lat < RAMP_MAX - 0.3
		var kind: String = ["brick", "half", "brick", "brick", "lump_0", "lump_1", "lump_2"][rng.randi_range(
			0, 3 if in_lane else 6
		)]
		var p := line.point(s + along, lat)
		p.y += maxf(_pile_height(along, lat), 0.0 if absf(lat) < 5.6 else 0.12) + (0.02 if in_lane else 0.06)
		var t0 := FALL - rng.randf_range(0.0, 0.14)
		var from := (
			frame * Vector3(rng.randf_range(-1.6, 1.6), rng.randf_range(0.6, 3.0), BASE_OFFSET - clampf(lat, -4.6, 2.6))
		)
		var flight := 0.22 + from.distance_to(p) * 0.06 + rng.randf() * 0.35
		if i % 2 == 0:  # half of it is already raining down as the back breaks
			t0 = rng.randf_range(2.6, 3.2)
			from = (
				frame
				* (
					_rigid(rng.randf_range(17.0, 23.5), angle_at(t0))
					+ Vector3(rng.randf_range(-1.9, 1.9), rng.randf_range(-1.5, 1.0), 0)
				)
			)
			flight = minf(_drop_time(from.y - p.y), FALL - t0 + rng.randf() * 0.3)
		TownKit.add_bit(lists[kind], rng, p, from, t0, flight)
	# Broken lumps trodden into the lane: real shapes, but too low to feel.
	for i in 130:
		var along := rng.randf_range(-RAMP_BEFORE + 1.0, RAMP_AFTER - 0.8)
		var lat := rng.randf_range(RAMP_MIN, RAMP_MAX)
		var p := line.point(s + along, lat)
		p.y += ramp_height(along, lat) + 0.01
		var from := p + Vector3.UP * rng.randf_range(1.2, 2.6)
		var kind: String = ["lump_0", "lump_1", "lump_2"][i % 3]
		TownKit.add_bit(lists[kind], rng, p, from, FALL - rng.randf_range(0.0, 0.1), rng.randf_range(0.2, 0.5), 0.95)
		var low: Transform3D = lists[kind][-1][0]
		lists[kind][-1][0] = Transform3D(low.basis.scaled(Vector3(1.0, 0.4, 1.0)), low.origin)
	# Bricks shaken out of the joints while it is still in the air.
	for i in 420:
		var y: float = [9.9, 16.5, 23.5, 29.2][rng.randi_range(0, 3)] + rng.randfn(0.0, 0.6)
		var t0 := rng.randf_range(1.7, 3.0)
		var from := (
			frame * (_rigid(y, angle_at(t0)) + Vector3(rng.randf_range(-1.7, 1.7), rng.randf_range(-1.0, 1.0), 0))
		)
		var out := Vector3(rng.randfn(0.0, 3.6), 0.05, -y - rng.randfn(0.0, 1.6))
		TownKit.add_bit(
			lists["brick" if i % 3 else "half"],
			rng,
			_rest_on_ground(line, frame * out),
			from,
			t0,
			minf(_drop_time(from.y), FALL - t0 + rng.randf() * 0.5)
		)
	# Crumbs from the hinge, and what the second charge knocks out of the wall.
	for i in 170:
		var r := rng.randf_range(2.9, 5.4)
		var a := rng.randfn(0.0, 0.8)
		var p := frame * Vector3(cos(a) * r, 0.05, sin(a) * r)
		if i < 60:
			TownKit.add_bit(spill, rng, p, Vector3.INF, -1.0, 0.1)
		else:
			var t0 := rng.randf_range(0.3, 1.9)
			TownKit.add_bit(
				lists["half" if i % 2 else "brick"],
				rng,
				p,
				frame * Vector3(cos(a) * 2.3, rng.randf_range(3.0, 6.0), 0),
				t0,
				0.8
			)
	var root := (load(BITS) as PackedScene).instantiate()
	for id: String in lists:
		TownKit.scatter(root.find_child(id).mesh, lists[id], _bits, _tumble)
	var still := _tumble.duplicate() as ShaderMaterial
	still.set_shader_parameter(&"clock", 99.0)
	TownKit.scatter(root.find_child("brick").mesh, spill, _spill, still)
	root.free()


## Seconds to fall `height`, a little quick because the shaft was already moving down.
## Callers also cap it: past sixty degrees the shaft itself outruns a free fall.
func _drop_time(height: float) -> float:
	return 0.9 * sqrt(2.0 * maxf(height, 0.3) / 16.0)


func _rest_on_ground(line: TrackLine, p: Vector3) -> Vector3:
	var on := line.project(p, s)
	var along := line.delta(s, on.x)
	p.y = 0.05 if absf(on.y) < 5.6 else (0.17 if absf(on.y) < 9.6 else 0.02)
	if absf(along) < 13.0 and on.y > RAMP_MIN - 3.0 and on.y < RAMP_MAX + 3.0:
		p.y = maxf(p.y, _pile_height(along, on.y) + 0.03)
	return p


func _puff(at: Vector3, size: float, amount: int) -> void:
	Fx.dust(get_parent(), at, size, Color(0.62, 0.52, 0.44, 0.5), amount)


func _on_cracked(piece: int, stage: int) -> void:
	if piece == index:
		_puff(frame * Vector3(2.4, 6.0, 0.0), 0.7 + stage * 0.3, 12)


func _on_falling(piece: int) -> void:
	if piece == index:
		_puff(frame * Vector3(0.0, 3.4, 1.5), 1.1, 14)


func _on_impact(piece: int, at: Vector3, strength: float) -> void:
	if piece != index:
		return
	var near := at.distance_to(frame * Vector3(0, 0, -20)) < 4.0
	for z: float in [-6.0, -12.0, -17.0, -22.0] if near else [-26.0, -31.0, -34.0]:
		_puff(frame * Vector3(0.0, 0.4, z), 1.5 * strength + 0.3, 12)
