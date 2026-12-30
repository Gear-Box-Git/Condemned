class_name CarModel
extends CarVisual
## The real cars: a glb per car, one set of materials per car, dents and wear in the shaders.
## Built by tools/blender/build_cars.py; material names in the glb pick a row of LOOKS.

const PANELS: Array[StringName] = [&"bonnet", &"boot", &"side_l", &"side_r"]
const WHEELS: Array[StringName] = [&"wheel_fl", &"wheel_fr", &"wheel_rl", &"wheel_rr"]
const MAX_DENTS := 12
## Wheels rise no further than this into the arches, or they would come through the wings.
const MAX_BUMP := 0.09
const PAINT := preload("res://src/car/car_paint.gdshader")
const PARTS := preload("res://src/car/car_parts.gdshader")
const GLASS := preload("res://src/car/car_glass.gdshader")
const PUFF := preload("res://src/car/car_puff.gdshader")
const GRUNGE := preload("res://assets/cars/grunge.webp")
const SHEET := preload("res://assets/cars/sheet_normal.webp")
const TIMBER := preload("res://assets/cars/timber.webp")

## tint, colour where rubbed, then roughness, metallic, rust, dirt, rub, bump
const LOOKS := {
	"rubber": ["191817", "2e2c2a", 0.88, 0.0, 0.0, 0.38, 0.25, 0.25],
	"black": ["0f0f10", "3a3835", 0.7, 0.0, 0.0, 0.5, 0.3, 0.2],
	"steel_dark": ["2b2a29", "6e6b66", 0.52, 0.65, 0.32, 0.5, 0.6, 0.3],
	"steel_raw": ["6d6a66", "aba69e", 0.5, 0.75, 0.6, 0.5, 0.7, 0.45],
	"chrome": ["b9b7b2", "dddad4", 0.2, 0.92, 0.22, 0.45, 0.3, 0.12],
	"rim": ["8d8c8a", "c4c1bb", 0.38, 0.8, 0.14, 0.45, 0.5, 0.1],
	"engine_metal": ["76746f", "b0aca4", 0.45, 0.8, 0.15, 0.5, 0.5, 0.25],
	"exhaust": ["4d443d", "9a8f84", 0.5, 0.8, 0.5, 0.4, 0.4, 0.2],
	"cover": ["1d1d1e", "a09c95", 0.42, 0.3, 0.12, 0.4, 0.8, 0.3],
	"filter": ["9c5b22", "9c5b22", 0.9, 0.0, 0.0, 0.5, 0.0, 0.2],
	"olive": ["4c5330", "8b8a78", 0.66, 0.1, 0.22, 0.5, 0.65, 0.3],
	"red": ["a51d12", "b8afa6", 0.5, 0.1, 0.25, 0.5, 0.6, 0.25],
	"white": ["e4dfd2", "7a766e", 0.45, 0.0, 0.12, 0.45, 0.35, 0.1],
	"cloth": ["2c2f33", "4a4c4e", 0.95, 0.0, 0.0, 0.5, 0.3, 0.35],
	"wood": ["ffffff", "b69a78", 0.86, 0.0, 0.0, 0.5, 0.25, 0.4],
	"lamp_red": ["8c0a06", "8c0a06", 0.18, 0.0, 0.0, 0.25, 0.0, 0.05],
	"lamp_white": ["cfcdc4", "cfcdc4", 0.12, 0.2, 0.0, 0.25, 0.0, 0.05],
}
## Where smoke and fire come out, and where a held weapon sits.
const ENGINE_AT := {
	&"muscle": Vector3(0, 0.86, -1.4), &"pickup": Vector3(0, 1.02, -1.55), &"buggy": Vector3(0, 1.0, 1.2),
	&"hatch": Vector3(0, 0.88, -1.25), &"van": Vector3(0, 1.06, -1.6), &"rod": Vector3(0, 1.15, -1.0)
}
const MOUNT_AT := {
	&"muscle": Vector3(0, 1.44, 0.22), &"pickup": Vector3(0, 1.72, -0.2), &"buggy": Vector3(0, 1.8, -0.3),
	&"hatch": Vector3(0, 1.6, 0.18), &"van": Vector3(0, 2.05, -0.2), &"rod": Vector3(0, 1.52, 0.35)
}

static var _smoke_pale: QuadMesh
static var _smoke_dark: QuadMesh
static var _flame: QuadMesh

var chassis: Node3D
var parts := {}
var materials := {}

var _rest := {}
var _off := [false, false, false, false]
var _loose := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _dents: Array[Vector4] = []
var _pushes: Array[Vector4] = []
var _arms := []
var _smoke: GPUParticles3D
var _fire: GPUParticles3D
var _light: OmniLight3D
var _fire_level := 0.0
var _rattle := 0.0
var _last_spin := 0.0
var _braking := false
var _wrecked := false


func _build() -> void:
	var scene: Node3D = (load("res://assets/cars/%s.glb" % spec.id) as PackedScene).instantiate()
	chassis = Node3D.new()
	chassis.name = "chassis"
	add_child(chassis)
	for node: Node in scene.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		var id := StringName(part.name)
		var on_wheel := WHEELS.has(id)
		part.owner = null
		part.get_parent().remove_child(part)
		(self as Node3D if on_wheel else chassis).add_child(part)
		parts[id] = part
		_rest[id] = part.transform
		part.lod_bias = 2.0 # keeps the spoiler and lamp rack, which tell the cars apart, at a distance
		var moving := on_wheel or part.name.begins_with("arm_") or part.name.begins_with("shock_")
		_dress(part, 0.0 if moving else 1.0)
	scene.free()
	for id in WHEELS:
		wheels.append(parts[id])
	for i in 4:
		var tail := String(WHEELS[i]).trim_prefix("wheel_")
		if parts.has(StringName("arm_" + tail)):
			_arms.append([i, parts[StringName("arm_" + tail)], parts.get(StringName("shock_" + tail))])
	_make_smoke()
	repair()


## Give every surface this car's own material of that name.
func _dress(part: MeshInstance3D, dents: float) -> void:
	for i in part.mesh.get_surface_count():
		var id := part.mesh.surface_get_material(i).resource_name
		part.set_surface_override_material(i, _material(id))
	var at := part.position
	part.set_instance_shader_parameter(&"part_at", Vector4(at.x, at.y, at.z, dents))


func _material(id: String) -> ShaderMaterial:
	if materials.has(id):
		return materials[id]
	var m := ShaderMaterial.new()
	m.set_shader_parameter(&"grunge", GRUNGE)
	m.set_shader_parameter(&"half_size", Vector2(spec.half.x, spec.half.z))
	if id == "paint":
		m.shader = PAINT
		m.set_shader_parameter(&"paint", colour)
		m.set_shader_parameter(&"sheet_normal", SHEET)
	elif id == "glass":
		m.shader = GLASS
	else:
		m.shader = PARTS
		var look: Array = LOOKS.get(id, LOOKS["steel_dark"])
		m.set_shader_parameter(&"tint", Color(look[0]))
		m.set_shader_parameter(&"worn_tint", Color(look[1]))
		for k in 6:
			m.set_shader_parameter([&"roughness", &"metallic", &"rust", &"dirt", &"rub", &"bump"][k], look[2 + k])
		m.set_shader_parameter(&"sheet_normal", SHEET)
		if id == "wood":
			m.set_shader_parameter(&"timber", 1.0)
			m.set_shader_parameter(&"timber_map", TIMBER)
		elif id == "lamp_red":
			m.set_shader_parameter(&"glow", Color(1.0, 0.03, 0.01))
			m.set_shader_parameter(&"ribs", 1.0)
		elif id == "lamp_white":
			m.set_shader_parameter(&"glow", Color(1.0, 0.93, 0.78))
			m.set_shader_parameter(&"ribs", 1.0)
	materials[id] = m
	return m


func _set_all(key: StringName, value: Variant) -> void:
	for m: ShaderMaterial in materials.values():
		m.set_shader_parameter(key, value)


func pose(steer_angle: float, spin: float, hub_y: PackedFloat32Array, lean: Vector2) -> void:
	for i in 4:
		var rest: Vector3 = _rest[WHEELS[i]].origin
		var up := minf(hub_y[i], MAX_BUMP)
		wheels[i].position = rest + Vector3(0, up, 0)
		wheels[i].rotation = Vector3(-spin, steer_angle if i < 2 else 0.0, 0)
	for a: Array in _arms:
		_pose_arm(a[1], a[2], wheels[a[0]].position, _rest[WHEELS[a[0]]].origin)
	# Lean about a line low in the car, so it rolls over its wheels and not round its middle.
	var tilt := Basis.from_euler(Vector3(lean.x, 0, lean.y))
	var pivot := Vector3(0, spec.wheel_radius, 0)
	chassis.transform = Transform3D(tilt, pivot - tilt * pivot)
	var pace := clampf(absf(angle_difference(_last_spin, spin)) * 2.5, 0.0, 1.0)
	_last_spin = spin
	_shake_panels(pace)
	if _fire_level > 0.0:
		_light.light_energy = _fire_level * (1.7 + 0.7 * sin(_rattle * 0.61) * sin(_rattle * 0.37))


func _pose_arm(arm: Node3D, shock: Node3D, hub: Vector3, hub_rest: Vector3) -> void:
	var from := arm.position
	var was := Vector2(hub_rest.x - from.x, hub_rest.y - from.y)
	var now := Vector2(hub.x - from.x, hub.y - from.y)
	arm.rotation.z = was.angle_to(now)
	if shock == null:
		return
	# The lower eye sits 70% of the way out along the arm; the shock leans and shortens to meet it.
	var top := shock.position
	var eye := from + Vector3(was.x * 0.7, was.y * 0.7, 0)
	var moved := from + Vector3(now.x * 0.7, now.y * 0.7, 0)
	var a := Vector2(eye.x - top.x, eye.y - top.y)
	var b := Vector2(moved.x - top.x, moved.y - top.y)
	shock.rotation.z = a.angle_to(b)
	shock.scale.y = b.length() / a.length()


## Hurt panels work loose before they go: they lift at the free edge and chatter with speed.
func _shake_panels(pace: float) -> void:
	_rattle += 1.0
	for zone in 4:
		var loose := _loose[zone]
		if loose <= 0.0 or _off[zone] or not parts.has(PANELS[zone]):
			continue
		var part: MeshInstance3D = parts[PANELS[zone]]
		var box := part.mesh.get_aabb()
		var rest: Transform3D = _rest[PANELS[zone]]
		var flap := (0.55 + 0.45 * sin(_rattle * 0.9 + zone) * sin(_rattle * 0.53)) * (0.25 + 0.75 * pace)
		var hinge := Vector3(0, box.position.y, box.end.z)
		var turn := Vector3(loose * (0.10 + 0.34 * flap), 0, sin(_rattle * 1.7) * 0.02 * loose * pace)
		if zone == CarDamage.Zone.REAR:
			hinge = Vector3(0, box.position.y, box.position.z)
			turn.x = -loose * (0.04 + 0.12 * flap)
		elif zone != CarDamage.Zone.FRONT:
			var side := -1.0 if zone == CarDamage.Zone.LEFT else 1.0
			hinge = Vector3(0, box.end.y, 0)
			turn = Vector3(0.05 * loose, 0, side * loose * (0.05 + 0.10 * flap))
		var tilt := Basis.from_euler(turn)
		part.transform = rest * Transform3D(tilt, hinge - tilt * hinge)


func dent(at: Vector3, dir: Vector3, strength: float) -> void:
	if dir.length_squared() < 0.0001:
		return
	var push := dir.normalized()
	# The physics hull stands a little proud of the bodywork.
	var spot := at + push * 0.08
	var radius := lerpf(0.26, 0.62, strength)
	var depth := lerpf(0.035, 0.17, strength)
	var pick := -1
	var gap := 0.22
	for i in _dents.size():
		var d := Vector3(_dents[i].x, _dents[i].y, _dents[i].z).distance_to(spot)
		if d < gap:
			gap = d
			pick = i
	if pick >= 0:
		# Same place again: the dent gets wider and deeper.
		var old := _dents[pick]
		var old_push := _pushes[pick]
		depth = minf(old_push.w + depth * 0.6, 0.22)
		radius = minf(maxf(old.w, radius) + 0.03, 0.7)
		var blend := (Vector3(old_push.x, old_push.y, old_push.z) + push).normalized()
		push = blend if blend != Vector3.ZERO else push
		spot = Vector3(old.x, old.y, old.z).lerp(spot, 0.4)
	elif _dents.size() < MAX_DENTS:
		pick = _dents.size()
		_dents.append(Vector4.ZERO)
		_pushes.append(Vector4.ZERO)
	else:
		# Full: the shallowest one makes room, if this is worse.
		pick = 0
		for i in _pushes.size():
			if _pushes[i].w < _pushes[pick].w:
				pick = i
		if _pushes[pick].w >= depth:
			return
	_dents[pick] = Vector4(spot.x, spot.y, spot.z, radius)
	_pushes[pick] = Vector4(push.x, push.y, push.z, depth)
	_send_dents()


func _send_dents() -> void:
	var at := _dents.duplicate()
	var push := _pushes.duplicate()
	at.resize(MAX_DENTS)
	push.resize(MAX_DENTS)
	_set_all(&"dent_at", at)
	_set_all(&"dent_push", push)
	_set_all(&"dent_count", _dents.size())


func set_damage(zones: PackedFloat32Array, total: float) -> void:
	_set_all(&"zones", Vector4(zones[0], zones[1], zones[2], zones[3]))
	_set_all(&"total_wear", total)
	for i in 4:
		_loose[i] = smoothstep(0.12, CarDamage.PANEL_OFF, zones[i])
		if _loose[i] <= 0.0 and parts.has(PANELS[i]):
			parts[PANELS[i]].transform = _rest[PANELS[i]]
	_show_engine()
	_show_smoke(total)


func _show_engine() -> void:
	if parts.has(&"engine"):
		parts[&"engine"].visible = spec.bare_engine or _off[0] or _loose[0] > 0.1


func _show_smoke(total: float) -> void:
	var smoking := total >= CarDamage.SMOKE or _wrecked
	_fire_level = 1.0 if _wrecked else smoothstep(CarDamage.FIRE - 0.05, 0.95, total)
	var burning := total >= CarDamage.FIRE or _wrecked
	if not burning:
		_fire_level = 0.0
	_smoke.emitting = smoking
	_smoke.visible = smoking
	_smoke.draw_pass_1 = _smoke_dark if total >= 0.6 or _wrecked else _smoke_pale
	_smoke.amount_ratio = clampf(0.45 + (total - CarDamage.SMOKE) * 1.3, 0.45, 1.0)
	_fire.emitting = burning
	_fire.visible = burning
	_fire.amount_ratio = lerpf(0.5, 1.0, _fire_level)
	_light.visible = burning
	_light.light_energy = _fire_level * 2.0


func detach_panel(zone: int) -> Node3D:
	if _off[zone] or not parts.has(PANELS[zone]):
		return null
	var part: MeshInstance3D = parts[PANELS[zone]]
	_off[zone] = true
	part.visible = false
	_show_engine()
	var loose := MeshInstance3D.new()
	loose.name = part.name
	loose.mesh = part.mesh
	loose.transform = chassis.transform * part.transform
	loose.set_instance_shader_parameter(&"part_at", part.get_instance_shader_parameter(&"part_at"))
	# Its own materials, so it keeps its dents when the car is repaired or hit again.
	var own: Array[Material] = []
	for i in part.mesh.get_surface_count():
		own.append(part.get_surface_override_material(i).duplicate())
		loose.set_surface_override_material(i, own[i])
	# The meta outlives the mesh when the panel is freed; without it the renderer complains.
	loose.set_meta(&"materials", own)
	return loose


func set_brake_lights(on: bool) -> void:
	if on == _braking:
		return
	_braking = on
	_light_lamps()


func _light_lamps() -> void:
	if materials.has("lamp_red"):
		materials["lamp_red"].set_shader_parameter(&"glow_energy", 5.0 if _braking else 0.55)
	if materials.has("lamp_white"):
		materials["lamp_white"].set_shader_parameter(&"glow_energy", 0.35)


func set_wreck(on: bool) -> void:
	_wrecked = on
	_set_all(&"burnt", 0.88 if on else 0.0)
	_show_smoke(1.0 if on else 0.0)


func repair() -> void:
	_dents.clear()
	_pushes.clear()
	_send_dents()
	_off.fill(false)
	for id: StringName in parts:
		parts[id].transform = _rest[id]
		parts[id].visible = true
		if is_inside_tree():
			parts[id].reset_physics_interpolation()
	set_wreck(false)
	set_damage(PackedFloat32Array([0.0, 0.0, 0.0, 0.0]), 0.0)
	_braking = false
	_light_lamps()


func weapon_mount() -> Vector3:
	return MOUNT_AT[spec.id]


# --- smoke and fire ----------------------------------------------------------------------------


func _make_smoke() -> void:
	if _flame == null:
		_smoke_pale = _puff(Vector2(1.1, 1.1), Color(0.72, 0.70, 0.67), 0.24, false)
		_smoke_dark = _puff(Vector2(1.1, 1.1), Color(0.07, 0.065, 0.06), 0.34, false)
		_flame = _puff(Vector2(0.75, 1.25), Color.WHITE, 1.0, true)
	var at: Vector3 = ENGINE_AT[spec.id]
	# Climbs fast and stays narrow: seen from the chase camera it goes up the screen, not over the road.
	var rise := ParticleProcessMaterial.new()
	rise.direction = Vector3.UP
	rise.spread = 7.0
	rise.initial_velocity_min = 3.4
	rise.initial_velocity_max = 4.6
	rise.inherit_velocity_ratio = 0.72
	rise.damping_min = 1.0
	rise.damping_max = 2.0
	rise.gravity = Vector3(0, 1.2, 0)
	rise.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	rise.emission_sphere_radius = 0.16
	rise.angular_velocity_min = -40.0
	rise.angular_velocity_max = 40.0
	rise.scale_min = 0.8
	rise.scale_max = 1.2
	rise.scale_curve = _curve(0.35, 1.7)
	rise.color_ramp = _ramp([0.0, 0.12, 1.0], [0.0, 1.0, 0.0])
	_smoke = _emitter(rise, 30, 1.3, at + Vector3(0, 0.15, 0))
	var lick := ParticleProcessMaterial.new()
	lick.direction = Vector3.UP
	lick.spread = 9.0
	lick.initial_velocity_min = 1.3
	lick.initial_velocity_max = 2.6
	lick.inherit_velocity_ratio = 0.9
	lick.gravity = Vector3(0, 1.5, 0)
	lick.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	lick.emission_box_extents = Vector3(0.34, 0.04, 0.34)
	lick.scale_min = 0.65
	lick.scale_max = 1.15
	lick.scale_curve = _curve(1.0, 0.45)
	lick.color_ramp = _ramp([0.0, 0.1, 0.7, 1.0], [0.0, 1.0, 1.0, 0.0])
	_fire = _emitter(lick, 18, 0.5, at + Vector3(0, 0.2, 0))
	_fire.draw_pass_1 = _flame
	_fire.sorting_offset = 0.5
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.5, 0.18)
	_light.omni_range = 5.0
	_light.position = at + Vector3(0, 0.6, 0)
	chassis.add_child(_light)


func _emitter(mat: ParticleProcessMaterial, amount: int, life: float, at: Vector3) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.process_material = mat
	p.amount = amount
	p.lifetime = life
	p.emitting = false
	p.position = at
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 9, 8))
	chassis.add_child(p)
	return p


static func _puff(size: Vector2, tint: Color, opacity: float, flame: bool) -> QuadMesh:
	var m := ShaderMaterial.new()
	m.shader = PUFF
	m.set_shader_parameter(&"grunge", GRUNGE)
	m.set_shader_parameter(&"tint", tint)
	m.set_shader_parameter(&"opacity", opacity)
	m.set_shader_parameter(&"flame", flame)
	var q := QuadMesh.new()
	q.size = size
	q.material = m
	return q


static func _curve(from: float, to: float) -> CurveTexture:
	var c := Curve.new()
	c.max_value = 2.0
	c.add_point(Vector2(0, from))
	c.add_point(Vector2(1, to))
	var t := CurveTexture.new()
	t.curve = c
	return t


static func _ramp(at: Array, alpha: Array) -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(at)
	var cs := PackedColorArray()
	for a: float in alpha:
		cs.append(Color(1, 1, 1, a))
	g.colors = cs
	var t := GradientTexture1D.new()
	t.gradient = g
	return t
