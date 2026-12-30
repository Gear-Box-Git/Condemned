class_name DamSurge
extends Node3D
## The water of the solo job: a wave that runs down the road from the dam, through the
## valley and up the far side, where it loses its force. Only drawn; the job says where it is.

## Distances along the lap: just past the bay that bursts, to a little beyond the top.
const FROM := 64.0
const TO := 416.0
const HALF := 8.2

## Seconds it takes to drain away.
const DRAIN := 2.6

var front := FROM
var running := false

var _line: TrackLine
var _water: ShaderMaterial
var _sheet: MeshInstance3D
var _depth := 0.0
var _pace := 0.0
var _spray: GPUParticles3D


func setup(line: TrackLine) -> void:
	_line = line
	_water = ShaderMaterial.new()
	_water.shader = load("res://maps/spillway/surge.gdshader")
	var across := PackedVector2Array()
	for i in 37:
		var lat := lerpf(-HALF, HALF, i / 36.0)
		# It spills over the verge and thins out there.
		across.append(Vector2(lat, -0.9 * smoothstep(6.6, HALF, absf(lat))))
	_sheet = MeshInstance3D.new()
	_sheet.mesh = RoadBuilder.sweep(line, across, FROM, TO, 0.8, FROM)
	_sheet.material_override = _water
	_sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sheet.extra_cull_margin = 4.0
	add_child(_sheet)
	_build_spray()
	_show()


## Broken water thrown up along the crest. It hides the edge of the sheet.
func _build_spray() -> void:
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(6.4, 0.9, 1.3)
	m.direction = Vector3(0, 0.75, -1.0)
	m.spread = 28.0
	m.initial_velocity_min = 2.5
	m.initial_velocity_max = 6.5
	m.gravity = Vector3(0, -11.0, 0)
	m.angle_max = 360.0
	m.scale_min = 0.5
	m.scale_max = 1.5
	m.color_ramp = Fx._fade(Color(1, 1, 1, 1), Color(1, 1, 1, 0))
	_spray = GPUParticles3D.new()
	_spray.amount = 240
	_spray.lifetime = 0.75
	# Thrown from the wave, so it travels with it.
	_spray.local_coords = true
	_spray.process_material = m
	_spray.draw_pass_1 = Fx.puff_mesh(2.0, Color(0.9, 0.89, 0.84, 0.6))
	_spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_spray.visibility_aabb = AABB(Vector3(-12, -4, -14), Vector3(24, 14, 28))
	_spray.emitting = false
	add_child(_spray)


func begin(at: float) -> void:
	front = at
	running = true
	_spray.emitting = true
	_depth = 1.0


## The wave has lost: it slows, sinks and runs off.
func drain() -> void:
	running = false
	_spray.emitting = false


func move(at: float, dt: float) -> void:
	_pace = maxf(at - front, 0.0) / maxf(dt, 0.001)
	front = at
	var s := clampf(front + 1.0, FROM, TO)
	_spray.transform = Transform3D(Basis.looking_at(_line.tangent(s)), _line.point(s) + Vector3.UP * 1.3)


func _process(dt: float) -> void:
	if not running and _depth > 0.0:
		_depth = maxf(_depth - dt / DRAIN, 0.0)
		_pace *= exp(-dt * 1.5)
		front += _pace * dt
	_show()
	if _sheet.visible:
		global_position = Vector3.ZERO
		Sfx.loop_on(_ear(), &"water", _depth, 0.85)


func _show() -> void:
	_sheet.visible = _depth > 0.0
	_water.set_shader_parameter(&"front", front)
	_water.set_shader_parameter(&"depth", smoothstep(0.0, 1.0, _depth))


## Where the roar comes from.
func _ear() -> Node3D:
	var ear := get_node_or_null(^"Ear") as Node3D
	if ear == null:
		ear = Node3D.new()
		ear.name = "Ear"
		add_child(ear)
	ear.position = _line.point(clampf(front, FROM, TO))
	return ear
