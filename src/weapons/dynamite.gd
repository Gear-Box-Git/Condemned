extends Weapon
## Dropped behind, two second fuse, leaves a dent in the road. Counter: see it and steer
## round it, shove its owner back over it, or pick it up with a magnet.


func _init() -> void:
	ammo = 2
	cooldown = 0.5


func _use() -> bool:
	var stick := DynamiteStick.new()
	stick.owner_player = car.player
	world.add_child(stick)
	stick.global_position = car.global_position - car.forward() * 3.2 + Vector3.UP * 0.4
	stick.linear_velocity = car.linear_velocity * 0.25
	stick.reset_physics_interpolation()
	Bus.weapon_moment.emit(id, &"land", stick.global_position, 0.5)
	return true


func bot_wants_fire(rivals: Array[Car]) -> bool:
	for r in rivals:
		var back := car.race_s - r.race_s
		# It goes off in 2 s; aim for someone about to arrive then.
		var arrive := maxf(r.forward_speed, 5.0) * 1.8
		if back > arrive * 0.55 and back < arrive * 1.25 and absf(r.spot.lateral - car.spot.lateral) < 3.5:
			return true
	return false
