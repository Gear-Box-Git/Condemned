class_name CementPatch
extends GroundPatch
## Wet: drags at any car that crosses it, its owner's too. By the next round it has set into
## a small bump that stays until the match ends.

const MOST := 8
const DRAG := 0.62
const BUMP := 0.13
const WET_HEIGHT := 0.05
const GREY := preload("res://assets/textures/concrete_a.webp")
const GREY_N := preload("res://assets/textures/concrete_n.webp")
const DROP := Color(0.4, 0.4, 0.39)

var is_set := false
## A copy on a joining computer: it still drags, but the host makes the noise.
var replica := false

var _look: ShaderMaterial
var _heading := Vector3.FORWARD
var _inside := {}
var _spread := 0.0


static func pour(world: Node3D, at: Vector3, heading: Vector3) -> CementPatch:
	var hit := ground_hit(world.get_world_3d(), at)
	return null if hit.is_empty() else _spill(world, hit.position, heading)


static func _spill(world: Node3D, at: Vector3, heading: Vector3) -> CementPatch:
	var p := CementPatch.new()
	world.add_child(p)
	p.global_position = at
	p._heading = heading
	p.radius = 2.1
	p.stretch = 1.3
	p._look = ShaderMaterial.new()
	p._look.shader = preload("res://src/weapons/ground_patch.gdshader")
	p._look.set_shader_parameter(&"albedo_tex", GREY)
	p._look.set_shader_parameter(&"normal_tex", GREY_N)
	p._look.set_shader_parameter(&"grime_tex", GRIME)
	p._look.set_shader_parameter(&"plain", 0.8)
	p._look.set_shader_parameter(&"wet", 1.0)
	p._lay(heading, p._look)
	p.add_to_group(&"cement")
	p.add_to_group(NetProps.GROUP)
	p.add_to_group(&"bot_avoid")
	p.set_meta(&"avoid_radius", 2.6)
	keep_newest(world.get_tree(), &"cement", MOST)
	Bus.round_started.connect(p._harden.unbind(2))
	return p


func _height(f: float, a: float) -> float:
	if is_set:
		return BUMP * (1.0 - smoothstep(0.0, 1.0, f)) + 0.012 * sin(a * 2.0 + _phase) * f * (1.0 - f)
	# Soft lumps with a fat rounded rim, as poured.
	var lumps := sin(f * 11.0 + a * 2.0 + _phase) * sin(a * 5.0 - f * 4.0) * smoothstep(0.0, 0.4, f)
	return 0.02 + WET_HEIGHT * (1.0 - f ** 6) * (0.65 + 0.35 * lumps)


func _colour(f: float, a: float) -> Color:
	var k := 0.95 + 0.08 * sin(a * 4.0 + f * 7.0 + _phase)
	return Color(k, k, k * 0.98)


func _physics_process(dt: float) -> void:
	if is_set:
		return
	if _spread < 1.0:
		_spread = minf(_spread + dt * 4.0, 1.0)
		_mesh.scale = Vector3(_spread, 1.0, _spread)
	for car: Car in get_tree().get_nodes_in_group(&"cars"):
		var under := car.global_position
		var on := not car.out and car.grounded > 0 and covers(under)
		if on:
			car.drag_factor = maxf(car.drag_factor, DRAG)
			if not _inside.has(car) and not replica:
				Fx.splash(get_parent(), under, DROP, 16)
				Bus.weapon_moment.emit(&"wet_cement", &"splash", under, clampf(car.forward_speed / 25.0, 0.2, 1.0))
			_inside[car] = true
		else:
			_inside.erase(car)


func _harden() -> void:
	if is_set:
		return
	is_set = true
	remove_from_group(&"bot_avoid")
	_mesh.scale = Vector3.ONE
	_look.set_shader_parameter(&"wet", 0.0)
	_lay(_heading, _look)
	_make_solid()
	if not replica:
		Bus.weapon_moment.emit(&"wet_cement", &"set", global_position, 0.4)


func net_kind() -> StringName:
	return &"cement"


func net_args() -> Array:
	return [global_position, _heading]


static func net_make(runner: MatchRunner, args: Array) -> Node3D:
	var p := _spill(runner.world, args[0], args[1])
	p.replica = true
	return p
