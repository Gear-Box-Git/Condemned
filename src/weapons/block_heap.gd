class_name BlockHeap
extends Node3D
## One load from the tipper. The blocks are loose litter; this watches for cars that drive
## into them.

const COUNT := 7
const DAMAGE := 0.035
const SLOW := 1.5
## Slower than this a car nudges them aside.
const TRIP := 6.0
## Share of the trouble for a car that climbs rubble.
const CLIMBER := 0.4

var owner_car: Car

var _blocks: Array[RigidBody3D] = []
var _cool := {}


func tip() -> void:
	var tail := car_tail(owner_car)
	global_position = tail
	add_to_group(&"bot_avoid")
	set_meta(&"avoid_radius", 1.9)
	_cool[owner_car] = 1.0
	for i in COUNT:
		var b := Litter.create(&"block", 45.0, 0.08)
		get_parent().add_child(b)
		var row := i / 3
		var place := Vector3((i % 3 - 1) * 0.85 + (row % 2) * 0.3, 0.1 + row * 0.28, 0.4 + row * 0.75)
		b.global_transform = Transform3D(
			owner_car.global_basis * Basis.from_euler(Vector3(i * 0.7, i * 1.9, i * 1.1)),
			tail + owner_car.global_basis * place
		)
		b.linear_velocity = owner_car.linear_velocity * (0.3 + 0.03 * i) + owner_car.global_basis.x * (i % 3 - 1) * 0.9
		b.add_collision_exception_with(owner_car)
		b.reset_physics_interpolation()
		_blocks.append(b)


static func car_tail(car: Car) -> Vector3:
	return car.global_transform * Vector3(0, 0.6, car.spec.half.z + 0.9)


func _physics_process(dt: float) -> void:
	for key: Variant in _cool.keys():
		_cool[key] -= dt
		if _cool[key] <= 0.0:
			_cool.erase(key)
	# What a magnet takes is no longer part of the heap.
	_blocks = _blocks.filter(func(b: Variant) -> bool: return is_instance_valid(b) and not b.has_meta(&"taken"))
	if _blocks.is_empty():
		queue_free()
		return
	var mid := Vector3.ZERO
	for b in _blocks:
		mid += b.global_position / _blocks.size()
	global_position = mid
	for car: Car in get_tree().get_nodes_in_group(&"cars"):
		if not car.out and not _cool.has(car) and car.global_position.distance_to(mid) < 9.0:
			_trip(car, dt)


func _trip(car: Car, dt: float) -> void:
	for b in _blocks:
		var rel := car.linear_velocity - b.linear_velocity
		if rel.length() < TRIP or Blow.gap(car, b.global_position - rel * dt) > 0.4:
			continue
		var way := Vector3(rel.x, 0, rel.z).normalized()
		var share := CLIMBER if car.spec.rough_grip > 0.9 else 1.0
		var side := (b.global_position - car.global_position).dot(car.global_basis.x)
		_cool[car] = 0.09
		Blow.strike(
			car, Blow.nearest(car, b.global_position), -way, DAMAGE * share, (-way * SLOW + Vector3.UP * 0.5) * share,
			-signf(side) * 0.22 * share, owner_car.player if is_instance_valid(owner_car) else -1
		)
		var kick := way * rel.length() * 0.5 + Vector3.UP * 3.0 + car.global_basis.x * signf(side) * 3.0
		b.apply_central_impulse(kick * b.mass)
		Bus.weapon_moment.emit(&"tipper", &"knock", b.global_position, clampf(rel.length() / 28.0, 0.2, 1.0))
		Fx.crumbs(get_parent(), b.global_position, Vector3.UP, 5, 0.07)
		return
