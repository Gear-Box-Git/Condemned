class_name ControlTower
extends AirPiece
## Piece A. The control tower goes over like a tree across the runway. The shaft snaps
## where it crosses the apron's edge, so there is a gap at each end: past the cab on the
## runway, or through the break on the infield side.

const AT_S := 82.0
const BASE := -29.0
const FALL := 3.8
const HEIGHT := 30.0
## The two ways past, in metres across the road.
const OUTER := 3.0
const INNER := -8.65
const INNER_HALF := 2.3
const FROM_S := 72.0
const TO_S := 92.0
const HINGE := Vector3(0, 2.8, -2.3)
## As in the chimney: middle, when it breaks loose, when it stops, rest [sideways, slip
## outward, yaw, roll, height of its axis], how far it whips.
const SECTIONS := {
	"low": {"mid": 10.3, "breaks": 2.65, "lands": 3.66, "rest": [0.2, -0.25, 0.03, 0.2, 2.15], "whip": 0.0},
	"high": {"mid": 24.6, "breaks": 2.45, "lands": 3.74, "rest": [-0.3, 0.55, -0.07, 0.3, 3.7], "whip": 0.1},
	"cab": {"mid": 28.0, "breaks": 2.45, "lands": 3.74, "rest": [-0.3, 0.55, -0.07, 0.3, 3.95], "whip": 0.1}
}

## World frame of the fall: origin at the base, -Z toward the landing.
var frame := Transform3D.IDENTITY

var _parts := {}
var _panels: Array[Array] = []
var _concrete: ShaderMaterial
var _plug: MeshInstance3D
var _cage: MeshInstance3D
var _cab_down: MeshInstance3D
var _spill: MultiMeshInstance3D
var _angles := PackedFloat32Array()
var _standing_body: StaticBody3D
var _down_body: StaticBody3D


func setup(map: GameMap) -> void:
	_start(map, 0, "Control tower", FALL)
	var right := _line.right(AT_S)
	frame = Transform3D(Basis.looking_at(right), _at(AT_S, BASE))
	badge_standing = frame.origin + Vector3.UP * 15.0
	badge_down = _at(AT_S, -1.5, 8.5)
	for c: Vector2 in [
		Vector2(-3, -1),
		Vector2(3, -1),
		Vector2(3.4, -22),
		Vector2(6, -25),
		Vector2(6, -33),
		Vector2(-6, -33),
		Vector2(-6, -25),
		Vector2(-3.4, -22)
	]:
		var p := frame * Vector3(c.x, 0, c.y)
		landing_zone.append(Vector2(p.x, p.z))
	map.routes.add_stretch(FROM_S, TO_S, 1).lat_min = OUTER
	var path := PackedVector3Array()
	for p: Vector2 in [
		Vector2(54, -3.5),
		Vector2(61, -6.4),
		Vector2(68, -8.3),
		Vector2(75, INNER),
		Vector2(90, INNER),
		Vector2(97, -7.8),
		Vector2(104, -5.6),
		Vector2(111, -3.0)
	]:
		path.append(_at(p.x, p.y))
	var gap := map.routes.add_branch(&"tower_gap", path, INNER_HALF, 1)
	gap.appeal = 0.8
	gap.speed = 25.0
	_make_angles()
	_build_art()
	_build_bodies()


func _make_angles() -> void:
	var a := 0.03
	var v := 0.0
	var raw := PackedFloat32Array([0.0])
	while a < PI * 0.5:
		v += 1.5 * 9.8 / HEIGHT * sin(a) * 0.02
		a += v * 0.02
		raw.append(minf(a, PI * 0.5))
	for i in 241:
		var f := i / 240.0 * (raw.size() - 1)
		var k := mini(int(f), raw.size() - 2)
		_angles.append(lerpf(raw[k], raw[k + 1], f - k))


func angle_at(t: float) -> float:
	var f := clampf(t / FALL, 0.0, 1.0) * 240.0
	var k := mini(int(f), 239)
	return lerpf(_angles[k], _angles[k + 1], f - k)


func _build_art() -> void:
	_concrete = MatLib.get_material(&"concrete").duplicate()
	_concrete.set_shader_parameter(&"anchored", false)
	_concrete.set_shader_parameter(&"crack_tex", load("res://assets/textures/chimney_cracks.webp"))
	_concrete.set_shader_parameter(&"crack_span", Vector2(12.0, 26.0))
	_concrete.set_shader_parameter(&"blotch", 0.55)
	_concrete.set_shader_parameter(&"runs", 0.7)
	_put("stump")
	for id: String in SECTIONS:
		_parts[id] = _put(id)
	_plug = _put("plug")
	_cage = _put("cage")
	_cab_down = _put("cab_down")
	var rng := RandomNumberGenerator.new()
	rng.seed = 61
	# Rest of each slab, in fall metres: heaped against both broken ends, clear of the gap.
	var spots := [
		Vector3(2.6, 0.5, 16.2),
		Vector3(-2.7, 0.45, 16.6),
		Vector3(0.6, 1.0, 17.2),
		Vector3(3.6, 0.5, 23.6),
		Vector3(-3.4, 0.5, 24.0),
		Vector3(5.2, 0.35, 15.2),
		Vector3(-5.4, 0.35, 15.0),
		Vector3(6.4, 0.35, 23.4),
		Vector3(-6.2, 0.35, 23.0)
	]
	var names := TownKit.parts(MODELS % "tower")
	for id: String in names:
		if not id.begins_with("panel"):
			continue
		var at: Vector3 = spots[_panels.size() % spots.size()]
		var lean := Basis.from_euler(
			Vector3(rng.randf_range(-0.35, 0.35), rng.randf() * TAU, PI * 0.5 + rng.randf_range(-0.3, 0.3))
		)
		var rest := Transform3D(lean, Vector3(at.x, at.y, -at.z))
		_panels.append([_put(id), names[id]["at"], rest, 3.5 + rng.randf() * 0.25, rng.randf_range(2.2, 2.6)])
	_scatter(rng)


func _put(id: String) -> MeshInstance3D:
	var m := TownKit.place(self, part("tower", id), frame)
	if not id.begins_with("cab"):
		for i in m.mesh.get_surface_count():
			if m.mesh.surface_get_material(i) == MatLib.get_material(&"concrete"):
				m.set_surface_override_material(i, _concrete)
	return m


func _scatter(rng: RandomNumberGenerator) -> void:
	var stone := _scrap_material("concrete", Vector3(1.15, 1.08, 1.0))
	var glass := _scrap_material("glass_dark", Vector3(2.2, 2.3, 2.4))
	var lists := {"lump_0": [], "lump_1": [], "lump_2": []}
	for i in 620:
		var y := rng.randfn(20.0, 4.0) if i % 3 else rng.randf_range(24.0, 34.0)
		var side := rng.randfn(0.0, 3.6)
		var lane := (y > 18.0 and y < 23.0) or (y > 32.6)
		if y < 4.0 or y > 38.0 or (lane and i % 4 != 0):
			continue
		var p := frame * Vector3(side, 0.05, -y)
		var t0 := rng.randf_range(2.9, FALL)
		var from := frame * (_rigid(minf(y, 29.0), angle_at(t0)) + Vector3(rng.randf_range(-1.8, 1.8), 0, 0))
		var size := rng.randf_range(0.15, 0.3) if lane else rng.randf_range(0.3, 1.3) * rng.randf_range(0.5, 1.0)
		TownKit.add_bit(lists["lump_%d" % (i % 3)], rng, p, from, t0, rng.randf_range(0.35, 0.9), size)
	for id: String in lists:
		TownKit.scatter(part("tower", id), lists[id], _bits, stone)
	var shards := []
	for i in 260:
		var p := frame * Vector3(rng.randfn(0.0, 4.2), 0.02, -rng.randf_range(24.0, 36.5))
		TownKit.add_bit(
			shards,
			rng,
			p,
			p + Vector3(rng.randf_range(-2, 2), rng.randf_range(1.0, 5.0), rng.randf_range(-2, 2)),
			3.6,
			rng.randf_range(0.3, 0.9),
			0.35
		)
	TownKit.scatter(part("liner", "skin_3"), shards, _bits, glass)
	# What the second charge knocks out of the foot.
	var spill := []
	for i in 60:
		var a := rng.randfn(PI * 1.2, 0.6)
		TownKit.add_bit(
			spill,
			rng,
			frame * (Vector3(sin(a), 0, cos(a)) * rng.randf_range(2.9, 5.6) + Vector3.UP * 0.06),
			Vector3.INF,
			-1.0,
			0.1,
			rng.randf_range(0.3, 1.0)
		)
	var still := stone.duplicate() as ShaderMaterial
	still.set_shader_parameter(&"clock", 99.0)
	_spill = TownKit.scatter(part("tower", "lump_1"), spill, self, still)


func _build_bodies() -> void:
	_standing_body = TownKit.body(self, Car.LAYER_SCENERY)
	_standing_body.set_meta(&"fade", _parts["low"])
	TownKit.add_shape(_standing_body, TownKit.box(Vector3(5.4, 24, 5.4)), frame.translated(Vector3.UP * 12.0))
	var stump := TownKit.body(self, Car.LAYER_SCENERY)
	TownKit.add_shape(stump, TownKit.box(Vector3(6, 3, 6)), frame.translated(Vector3.UP * 1.5))
	_down_body = TownKit.body(self, Car.LAYER_SCENERY)
	_down_body.set_meta(&"fade", _cab_down)
	# [from, to, width, height] along the fall.
	for b: Array in [[2.5, 17.3, 4.9, 4.4], [23.2, 26.4, 5.4, 5.6], [26.4, 31.4, 10.4, 7.6]]:
		var mid := Vector3(-0.2, b[3] * 0.5, -(b[0] + b[1]) * 0.5)
		TownKit.add_shape(
			_down_body, TownKit.box(Vector3(b[2], b[3], b[1] - b[0])), frame * Transform3D(Basis(), mid)
		)


func _rigid(y: float, a: float) -> Vector3:
	return HINGE + Basis(Vector3.RIGHT, -a) * (Vector3(0, y, 0) - HINGE)


func _section_pose(id: String, t: float) -> Transform3D:
	var p: Dictionary = SECTIONS[id]
	var a := angle_at(t)
	var u := clampf((t - float(p.breaks)) / (float(p.lands) - float(p.breaks)), 0.0, 1.0)
	var w := u * u
	var y: float = p.mid
	var rest: Array = p.rest
	var at := _rigid(y, a).lerp(Vector3(rest[0], rest[4], -y - rest[1]), w)
	var tip := lerpf(a, PI * 0.5, w) - sin(PI * u) * float(p.whip)
	var turn := Basis(Vector3.UP, rest[2] * w) * Basis(Vector3.RIGHT, -tip) * Basis(Vector3.UP, rest[3] * w)
	# The road stops it, so it squashes a little; the light cab more than the shaft.
	var sag := Basis.from_scale(Vector3(1.0 + 0.04 * w, 1.0 - (0.06 if id == "low" else 0.22) * w, 1.0))
	return Transform3D(sag * turn, at - sag * turn * Vector3(0, y, 0))


func _pose(t: float) -> void:
	_pose_scraps(t)
	# The second charge leaves it standing out of true.
	var lean := (
		Basis(Vector3.RIGHT, -0.016) * Basis(Vector3.BACK, 0.007) if _stage >= 2 and t <= 0.0 else Basis.IDENTITY
	)
	for id: String in _parts:
		(_parts[id] as Node3D).transform = frame * (_about(lean, HINGE, HINGE) if t <= 0.0 else _section_pose(id, t))
	var landed := t >= float(SECTIONS.cab.lands)
	(_parts["cab"] as Node3D).visible = not landed
	_cab_down.visible = landed
	_cab_down.transform = (_parts["cab"] as Node3D).transform
	var a := angle_at(t)
	for p in _panels:
		var middle: Vector3 = p[1]
		var rest: Transform3D = p[2]
		var u := clampf((t - float(p[4])) / (float(p[3]) - float(p[4])), 0.0, 1.0)
		var w := u * u
		var from := Basis(Vector3.RIGHT, -a) if t > 0.0 else lean
		var q := from.get_rotation_quaternion().slerp(rest.basis.get_rotation_quaternion(), smoothstep(0.0, 1.0, u))
		var at := (HINGE + from * (middle - HINGE)).lerp(rest.origin, w)
		(p[0] as Node3D).transform = frame * Transform3D(Basis(q), at)
	_plug.visible = t <= 0.0 and _stage < 2
	_plug.transform = frame
	_cage.visible = t <= 0.0
	_spill.visible = not _plug.visible
	_concrete.set_shader_parameter(&"cracked", 2.0 if t > 0.0 else float(_stage))


func _hazards(t: float) -> Array[Hazard]:
	var a := angle_at(t)
	if a < 0.85 or t > float(SECTIONS.cab.lands) + 0.05:
		return []
	var turn := frame.basis * Basis(Vector3.RIGHT, -a)
	return [
		Hazard.new(Transform3D(turn, frame * _rigid(12.0, a)), Vector3(2.6, 12.0, 2.6)),
		Hazard.new(Transform3D(turn, frame * _rigid(28.4, a)), Vector3(5.2, 3.0, 5.2))
	]


func impacts() -> Array:
	return [[3.66, _at(AT_S, -18.0, 1.0), 0.8], [3.74, _at(AT_S, -1.0, 1.0), 1.0]]


func _set_down(down: bool) -> void:
	super(down)
	TownKit.enable(_standing_body, not down)
	TownKit.enable(_down_body, down)


func _on_cracked(piece: int, to: int) -> void:
	if piece == index:
		_puff(frame * Vector3(-1.5, 3.5, -2.0), 0.8 + 0.4 * to, 14)


func _on_falling(piece: int) -> void:
	if piece == index:
		_puff(frame * Vector3(0, 2.5, -2.5), 1.4, 16)


func _on_impact(piece: int, _where: Vector3, strength: float) -> void:
	if piece != index:
		return
	for y: float in [-6.0, -12.0, -18.0] if strength < 0.9 else [-22.0, -27.0, -32.0]:
		_puff(frame * Vector3(0, 0.4, y), 1.6, 12)
