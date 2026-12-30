class_name AirPiece
extends DemolitionPiece
## What the airport's three falls share: extra landing markers, things thrown through the
## air, a carpet of scraps, and a clock that lets the scraps roll on once the piece is down.

const MODELS := "res://maps/final_call/models/%s.glb"

## Outlines marked besides the main landing zone.
var more_zones: Array[PackedVector2Array] = []

var _line: TrackLine
var _stage := 0
var _live := false
var _clock := 0.0
var _settle := 2.4
var _scraps: Array[ShaderMaterial] = []
var _bits: Node3D
var _more_markers: Array[LandingMarker] = []


static func part(file: String, name: String) -> Mesh:
	return TownKit.mesh(MODELS % file, name)


func _start(map: GameMap, which: int, label: String, seconds: float) -> void:
	index = which
	title = label
	fall_seconds = seconds
	_line = map.routes.main
	_bits = Node3D.new()
	add_child(_bits)
	Bus.piece_impact.connect(_on_impact)
	Bus.piece_falling.connect(_on_falling)
	Bus.piece_cracked.connect(_on_cracked)


## World place at `s` along the lap and `lat` across it.
func _at(s: float, lat: float, y := 0.0) -> Vector3:
	return _line.point(s, lat) + Vector3.UP * y


func _outline(spots: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Vector2 in spots:
		var at := _at(p.x, p.y)
		out.append(Vector2(at.x, at.z))
	return out


## Frame on the road: -Z along travel.
func _road_frame(s: float, lat: float) -> Transform3D:
	return Transform3D(Basis.looking_at(_line.tangent(s)), _at(s, lat))


## Pose of something turning about `pivot` (in its own frame) that sits at `at`.
static func _about(basis: Basis, at: Vector3, pivot: Vector3) -> Transform3D:
	return Transform3D(basis, at - basis * pivot)


## From one pose to another through the air, with `spin` whole turns about `axis` on top.
static func _throw(
	from: Transform3D, to: Transform3D, k: float, seconds: float, gravity: float, axis := Vector3.UP, spin := 0.0
) -> Transform3D:
	var q := from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), smoothstep(0.0, 1.0, k))
	var turn := Basis(axis, TAU * spin * (1.0 - k)) if spin != 0.0 else Basis.IDENTITY
	return Transform3D(turn * Basis(q), TownKit.arc(from.origin, to.origin, k, seconds, gravity))


func _scrap_material(surface: String, tone: Vector3) -> ShaderMaterial:
	var m := TownKit.tumbling(surface, tone)
	_scraps.append(m)
	return m


func _show_cracks(stage: int) -> void:
	_stage = stage
	_pose(0.0)


func _pose_scraps(t: float) -> void:
	_live = _live or (t > 0.0 and t < fall_seconds)
	_bits.visible = t > 0.0
	for m in _scraps:
		m.set_shader_parameter(&"clock", t)


func _set_down(down: bool) -> void:
	if down:
		_clock = fall_seconds if _live else fall_seconds + _settle + 9.0
		for m in _scraps:
			m.set_shader_parameter(&"clock", _clock)
		set_process(_live)
	else:
		_stage = 0
		set_process(false)
	_live = false


func _process(dt: float) -> void:
	_clock += dt
	for m in _scraps:
		m.set_shader_parameter(&"clock", _clock)
	if _clock > fall_seconds + _settle:
		set_process(false)


func _begin_warning() -> void:
	super()
	for zone in more_zones:
		var m := LandingMarker.new()
		m.outline = zone
		get_parent().add_child(m)
		_more_markers.append(m)


func _clear_marker() -> void:
	super()
	for m in _more_markers:
		m.queue_free()
	_more_markers.clear()


func _puff(at: Vector3, size: float, amount: int, tone := Color(0.56, 0.47, 0.38, 0.5)) -> void:
	Fx.dust(get_parent(), at, size, tone, amount)


func _on_cracked(_piece: int, _to: int) -> void:
	pass


func _on_falling(_piece: int) -> void:
	pass


func _on_impact(_piece: int, _where: Vector3, _strength: float) -> void:
	pass
