class_name TowLine
extends Node3D
## One shot of the tow hook: the hook's flight, the haul, the cable.

const PACE := 40.0
const FLIGHT := 0.55
const HAUL := 2.4
## m/s2 for a car of usual weight
const PULL := 15.0
const HOLD := 8.0
const BREAKS_AT := 30.0
const CLOSE := 3.6

var car: Car
var target: Car
var done := false
## A copy on a joining computer: the host moves the hook, this draws the cable.
var replica := false

var _velocity := Vector3.ZERO
var _age := 0.0
var _blocked := 0.0
## Where it sits on the target, in the target's space.
var _barb := Vector3.ZERO
var _hook: MeshInstance3D
var _cable: MeshInstance3D

static var _cable_mesh: Mesh


static func fire(world: Node3D, from: Car) -> TowLine:
	var t := TowLine.new()
	t.car = from
	world.add_child(t)
	t.global_position = t.gun()
	t._velocity = from.linear_velocity + from.forward() * PACE
	t.global_basis = from.global_basis
	t.reset_physics_interpolation()
	Bus.weapon_moment.emit(&"tow_hook", &"fire", t.global_position, 0.9)
	return t


func _ready() -> void:
	add_to_group(NetProps.GROUP)
	_hook = WeaponArt.part(&"hook")
	add_child(_hook)
	_cable = MeshInstance3D.new()
	_cable.mesh = _cable_shape()
	_cable.top_level = true
	_cable.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_cable)


static func _cable_shape() -> Mesh:
	if _cable_mesh == null:
		var c := CylinderMesh.new()
		c.top_radius = 0.035
		c.bottom_radius = 0.035
		c.height = 1.0
		c.radial_segments = 6
		c.rings = 1
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.13, 0.13, 0.14)
		m.metallic = 0.6
		m.roughness = 0.5
		c.material = m
		_cable_mesh = c
	return _cable_mesh


func gun() -> Vector3:
	return car.global_transform * (car.visual.weapon_mount() + Vector3(0, 0.36, -0.65))


func length() -> float:
	return gun().distance_to(global_position)


func _physics_process(dt: float) -> void:
	if replica:
		return
	if not is_instance_valid(car) or car.out:
		_end(&"")
	if done:
		queue_free()
		return
	_age += dt
	if target == null:
		_fly(dt)
	else:
		_haul(dt)


func _fly(dt: float) -> void:
	var step := _velocity * dt
	# Comes down from the roof to bumper height, and stays there over rises.
	var ground := GroundPatch.ground_at(get_world_3d(), global_position)
	step.y = clampf(ground.y + 0.95 - global_position.y, -4.5 * dt, 9.0 * dt)
	for r in Blow.rivals(get_tree(), car):
		if Blow.gap(r, global_position + step - r.linear_velocity * dt) < 0.55:
			_latch(r)
			return
	var q := PhysicsRayQueryParameters3D.create(global_position, global_position + step, Car.LAYER_SCENERY)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and hit.normal.y < 0.6:
		Chips.spawn(get_parent(), hit.position, hit.normal, 0.3)
		_end(&"snap")
		return
	global_position += step
	if _age > FLIGHT:
		_end(&"snap")


func _latch(r: Car) -> void:
	var at := Blow.nearest(r, global_position)
	if r.shield > 0.0 or (r.weapon and r.weapon.absorb(0.06)):
		_end(&"snap")
		return
	target = r
	_age = 0.0
	_barb = r.global_transform.affine_inverse() * at
	global_position = at
	Blow.strike(r, at, car.forward(), 0.05, Vector3.ZERO, 0.0, car.player)
	Fx.sparks(get_parent(), at, 10)
	Bus.weapon_moment.emit(&"tow_hook", &"latch", at, 1.0)


func _haul(dt: float) -> void:
	if not is_instance_valid(target) or target.out or target.shield > 0.0:
		_end(&"snap")
		return
	global_position = target.global_transform * _barb + target.linear_velocity * dt
	var from := gun()
	var way := global_position - from
	var gap := way.length()
	way = Vector3(way.x, 0, way.z).normalized()
	global_basis = Basis.looking_at(way)
	var q := PhysicsRayQueryParameters3D.create(
		from, global_position, Car.LAYER_SCENERY | Car.LAYER_CAR, [car.get_rid(), target.get_rid()]
	)
	var crossed := not get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	_blocked = _blocked + dt if crossed else 0.0
	if _blocked > 0.06 or gap > BREAKS_AT or _age > HAUL:
		_end(&"snap")
		return
	if gap < CLOSE:
		_end(&"")
		return
	car.apply_central_force(way * PULL * Blow.USUAL_MASS)
	target.apply_central_force(-way * HOLD * Blow.USUAL_MASS)


## Let go with a jerk that throws the other car back and round.
func yank() -> void:
	if target == null or _age < 0.25:
		return
	var way := (gun() - global_position).normalized()
	var arm := global_position - target.global_position
	var turn := clampf(arm.cross(way).y * 1.4, -1.6, 1.6)
	if absf(turn) < 0.5:
		turn = 0.9 if target.spot.lateral > car.spot.lateral else -0.9
	Blow.strike(target, global_position, way, 0.08, way * 6.0 + Vector3.UP * 0.8, turn, car.player)
	Bus.weapon_moment.emit(&"tow_hook", &"yank", global_position, 1.0)
	_end(&"")


func _end(what: StringName) -> void:
	if done:
		return
	done = true
	hide()
	_cable.hide()
	if what != &"":
		Bus.weapon_moment.emit(&"tow_hook", what, global_position, 0.6)


func _process(_dt: float) -> void:
	if done or not is_instance_valid(car):
		return
	var a := car.get_global_transform_interpolated() * (car.visual.weapon_mount() + Vector3(0, 0.36, -0.65))
	var b := get_global_transform_interpolated().origin
	var way := b - a
	if way.length() < 0.05:
		return
	var side := way.cross(Vector3.UP).normalized() if absf(way.normalized().y) < 0.98 else Vector3.RIGHT
	_cable.global_transform = Transform3D(Basis(side, way, side.cross(way.normalized())), (a + b) * 0.5)


func net_kind() -> StringName:
	return &"tow"


func net_args() -> Array:
	return [car.player]


func net_anchor() -> int:
	return car.player


static func net_make(runner: MatchRunner, args: Array) -> Node3D:
	var t := TowLine.new()
	t.replica = true
	t.car = runner.cars[int(args[0])]
	runner.world.add_child(t)
	return t
