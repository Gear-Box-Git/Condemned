class_name RedLine
extends Node3D
## The line that trails the pack. It never lets the last car fall more than `gap` behind
## the leader, creeps forward by itself, tightens a little all round long, and closes in
## fast once overtime starts.

const GAP_START := 40.0
const GAP_LATE := 20.0
const TIGHTEN_SECONDS := 40.0
const GAP_END := 7.0
const CLOSE_SECONDS := 11.0

var race_s := 0.0
var gap := GAP_START
var active := false

var _routes: RouteMap
var _pace := 17.0
var _start_s := 0.0
var _overtime := -1.0
var _age := 0.0
var _mesh: MeshInstance3D


func setup(routes: RouteMap, start_s: float, pace: float) -> void:
	_routes = routes
	_start_s = start_s
	_pace = pace
	_mesh = MeshInstance3D.new()
	_mesh.mesh = ImmediateMesh.new()
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://src/match/red_line.gdshader")
	_mesh.material_override = mat
	add_child(_mesh)


func start(behind: float) -> void:
	race_s = behind
	gap = GAP_START
	_overtime = -1.0
	_age = 0.0
	active = true


func begin_overtime() -> void:
	_overtime = 0.0


func advance(dt: float, lead_s: float) -> void:
	if not active:
		return
	_age += dt
	gap = lerpf(GAP_START, GAP_LATE, clampf(_age / TIGHTEN_SECONDS, 0.0, 1.0))
	var speed := _pace * 0.55
	if _overtime >= 0.0:
		_overtime += dt
		gap = lerpf(GAP_LATE, GAP_END, clampf(_overtime / CLOSE_SECONDS, 0.0, 1.0))
		speed = _pace + _overtime * 0.6
	race_s = maxf(race_s + speed * dt, lead_s - gap)


func _process(_dt: float) -> void:
	_mesh.visible = active
	if not active or _routes == null:
		return
	var im: ImmediateMesh = _mesh.mesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := _routes.half_width + 1.5
	var steps := 14
	for i in steps:
		var a := lerpf(-w, w, i / float(steps))
		var b := lerpf(-w, w, (i + 1.0) / steps)
		_quad(im, a, b, i / float(steps), (i + 1.0) / steps)
	im.surface_end()


func _quad(im: ImmediateMesh, a: float, b: float, ua: float, ub: float) -> void:
	# A strip on the road behind a low wall of light. UV.y: 0-1 strip, 1-2 wall.
	var line := _routes.main
	var up := Vector3.UP
	var s := _start_s + race_s
	var fa := line.point(s, a) + up * 0.09
	var fb := line.point(s, b) + up * 0.09
	var ba := line.point(s - 7.0, a) + up * 0.09
	var bb := line.point(s - 7.0, b) + up * 0.09
	var rows := [
		[ba, bb, fb, fa, 0.0, 1.0],
		[fa, fb, fb + up * 1.5, fa + up * 1.5, 1.0, 2.0]
	]
	for r: Array in rows:
		for v: Array in [
			[r[0], ua, r[4]], [r[1], ub, r[4]], [r[2], ub, r[5]],
			[r[0], ua, r[4]], [r[2], ub, r[5]], [r[3], ua, r[5]]
		]:
			im.surface_set_uv(Vector2(v[1], v[2]))
			im.surface_add_vertex(v[0])
