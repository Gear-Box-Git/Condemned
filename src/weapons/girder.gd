extends Weapon
## Slides a steel beam out through both doors. Steer it into whoever is alongside. An arm
## snaps after three hits, or at once on a wall or a post. Counter: get ahead or drop behind,
## or squeeze them against the scenery.

const SECONDS := 7.0
const REACH := 1.9
const HITS := 3

var left := 0.0
var out := 0.0

## Left arm, right arm.
var _hits := [0, 0]
var _cool := {}


func _use() -> bool:
	left = SECONDS
	active = true
	Bus.weapon_fired.emit(car, id)
	Bus.weapon_moment.emit(id, &"extend", car.global_position, 0.9)
	return false


func has_arm(i: int) -> bool:
	return _hits[i] < HITS


func _running(dt: float, _pressed: bool) -> void:
	left -= dt
	for key: Variant in _cool.keys():
		_cool[key] -= dt
		if _cool[key] <= 0.0:
			_cool.erase(key)
	out = move_toward(out, 1.0 if left > 0.2 else 0.0, dt * 7.0)
	for i in 2:
		if has_arm(i):
			_sweep(i)
	rig.slide_girder(out, has_arm(0), has_arm(1))
	if left <= 0.0 or not (has_arm(0) or has_arm(1)):
		active = false
		ammo = 0


func _sweep(i: int) -> void:
	var side := car.global_basis.x * (-1.0 if i == 0 else 1.0)
	var root := car.global_transform * Vector3(0, car.spec.box_height, 0) + side * car.spec.half.x
	var tip := root + side * REACH * out
	var q := PhysicsRayQueryParameters3D.create(root, tip, Car.LAYER_SCENERY)
	var wall := car.get_world_3d().direct_space_state.intersect_ray(q)
	if not wall.is_empty() and wall.normal.y < 0.6:
		if car.linear_velocity.length() > 5.0:
			_snap(i, wall.position, wall.normal, side)
		return
	for r in Blow.rivals(car.get_tree(), car):
		if _cool.has(r) or r.global_position.distance_to(car.global_position) > 9.0:
			continue
		for f: float in [0.25, 0.6, 1.0]:
			var p := root.lerp(tip, f)
			if Blow.gap(r, p) < 0.18:
				_hit(i, r, p, side)
				break


func _hit(i: int, r: Car, at: Vector3, side: Vector3) -> void:
	var arm := at - car.global_position
	var rel := car.linear_velocity + car.angular_velocity.cross(arm) - r.linear_velocity
	var force := clampf(rel.length() / 12.0, 0.0, 1.0)
	_cool[r] = 0.55
	_hits[i] += 1
	var along := rel - side * rel.dot(side)
	var turn := clampf((at - r.global_position).cross(side).y * 0.6, -1.0, 1.0)
	Blow.strike(
		r, Blow.nearest(r, at), side, 0.06 + 0.12 * force, side * (3.6 + 2.5 * force) + along * 0.25, turn, car.player
	)
	car.apply_central_impulse(-side * 1.2 * Blow.USUAL_MASS)
	Fx.sparks(world, at, 16)
	Bus.weapon_moment.emit(id, &"hit", at, 0.5 + 0.5 * force)
	if not has_arm(i):
		_drop(i, side)


func _snap(i: int, at: Vector3, normal: Vector3, side: Vector3) -> void:
	_hits[i] = HITS
	Chips.spawn(world, at, normal, 0.7)
	# It catches: the car swings toward the arm.
	car.apply_torque_impulse(Vector3.UP * car.inertia.y * (0.8 if i == 0 else -0.8))
	Bus.weapon_moment.emit(id, &"snap", at, 1.0)
	_drop(i, side)


## The broken arm is litter now, and a magnet can have it.
func _drop(i: int, side: Vector3) -> void:
	var l := Litter.create(&"girder", 70.0, 0.12)
	world.add_child(l)
	l.global_transform = Transform3D(
		car.global_basis * Basis(Vector3.UP, PI if i == 0 else 0.0),
		car.global_transform * Vector3(0, car.spec.box_height + 0.2, 0.3) + side * (car.spec.half.x + 0.3)
	)
	l.linear_velocity = car.linear_velocity * 0.7 + side * 3.0 + Vector3.UP * 3.0
	l.angular_velocity = Vector3(0.0, 4.0, 2.0)
	l.add_collision_exception_with(car)
	l.reset_physics_interpolation()


func bot_wants_fire(rivals: Array[Car]) -> bool:
	if active:
		return false
	for r in rivals:
		if absf(r.race_s - car.race_s) < 4.5 and absf(r.spot.lateral - car.spot.lateral) < 4.6:
			return true
	return false


func net_state() -> Array:
	return [out, _hits[0], _hits[1]]


func apply_net_state(state: Array) -> void:
	out = float(state[0])
	_hits = [int(state[1]), int(state[2])]
	rig.slide_girder(out, has_arm(0), has_arm(1))
