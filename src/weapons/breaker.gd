extends Weapon
## A ram on the front bumper. One huge blow, but only a car's nose away. It hisses for a
## moment first. Counter: keep to its side.


func _use() -> bool:
	var strike := BreakerStrike.new()
	strike.car = car
	strike.rig = rig
	rig.linger = 1.2
	world.add_child(strike)
	Bus.weapon_moment.emit(id, &"charge", strike.nose(), 0.6)
	return true


func bot_wants_fire(rivals: Array[Car]) -> bool:
	for r in rivals:
		# Allow for the wind-up: where will it be by then?
		var soon := (r.linear_velocity - car.linear_velocity) * BreakerStrike.WIND_UP
		var local := car.global_transform.affine_inverse() * (r.global_position + soon)
		var ahead := -local.z - car.spec.half.z - r.spec.half.z
		if ahead > -0.8 and ahead < BreakerStrike.REACH - 0.5 and absf(local.x) < 1.3:
			return true
	return false
