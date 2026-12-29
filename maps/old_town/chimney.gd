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
const FALL := 3.4

var s := 0.0
## World frame of the fall: origin at the base, -Z toward the landing.
var frame := Transform3D.IDENTITY

var _shaft: Node3D
var _standing_body: StaticBody3D
var _down_body: StaticBody3D
var _angles := PackedFloat32Array()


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
	var brick := MatLib.get_material(&"brick_red")
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.bottom_radius = RADIUS_LOW
	c.top_radius = RADIUS_TOP
	c.height = HEIGHT
	m.mesh = c
	m.position.y = HEIGHT * 0.5
	m.material_override = brick
	_shaft.add_child(m)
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
	for part: Vector2 in [
		Vector2(STUMP, -BASE_OFFSET + RAMP_MIN), Vector2(-BASE_OFFSET + RAMP_MAX, HEIGHT)
	]:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(3.6, 3.6, part.y - part.x)
		shape.shape = box
		shape.transform = frame * Transform3D(Basis(), Vector3(0, 1.8, -(part.x + part.y) * 0.5))
		_down_body.add_child(shape)
	var ramp := ramp_mesh(map.routes.main)
	var ramp_node := RoadBuilder.add(_down_body, ramp, MatLib.get_material(&"rubble"))
	ramp_node.get_child(0).set_meta(&"rough", true)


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
	var cols := 14
	for r in rows + 1:
		var along := lerpf(-RAMP_BEFORE, RAMP_AFTER, r / float(rows))
		for k in cols + 1:
			var lat := lerpf(RAMP_MIN - 0.6, RAMP_MAX + 0.6, k / float(cols))
			var p := line.point(s + along, lat)
			p.y += ramp_height(along, lat)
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
	_down_body.visible = down
	_down_body.process_mode = Node.PROCESS_MODE_INHERIT if down else Node.PROCESS_MODE_DISABLED
	_standing_body.process_mode = Node.PROCESS_MODE_DISABLED if down else Node.PROCESS_MODE_INHERIT
