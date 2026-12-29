extends Weapon
## Quick weak shots straight ahead. Counter: swerve, or put another car in between.

const RANGE := 45.0
const DAMAGE := 0.05


func _init() -> void:
	ammo = 14
	cooldown = 0.11


func _automatic() -> bool:
	return true


func _use() -> bool:
	var from := car.global_transform * (car.visual.weapon_mount() + Vector3(0, 0, -1.2))
	from.y = car.global_position.y + 0.85
	var dir := car.forward()
	var q := PhysicsRayQueryParameters3D.create(
		from, from + dir * RANGE,
		Car.LAYER_CAR | Car.LAYER_SCENERY | Car.LAYER_GROUND, [car.get_rid()]
	)
	var hit := car.get_world_3d().direct_space_state.intersect_ray(q)
	var end := from + dir * RANGE
	if not hit.is_empty():
		end = hit.position
		var target := hit.collider as Car
		if target:
			target.take_hit(hit.position, dir, DAMAGE, car.player)
			target.apply_impulse(-target.forward() * target.mass * 0.45, hit.position - target.global_position)
	Tracer.spawn(world, from, end, not hit.is_empty())
	return true


func bot_wants_fire(rivals: Array[Car]) -> bool:
	for r in rivals:
		var to := r.global_position - car.global_position
		var d := to.length()
		if d < 28.0 and to.normalized().dot(car.forward()) > cos(atan2(1.1, d)):
			return true
	return false
