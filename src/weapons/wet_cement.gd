extends Weapon
## Tips a sticky patch off the tail. It slows whoever crosses it, then sets into a bump for
## the next round. Counter: go round. It helps nobody next round, its owner included.


func _init() -> void:
	ammo = 2
	cooldown = 0.8


func _use() -> bool:
	var back := car.spec.half.z + 3.2
	var patch := CementPatch.pour(world, car.global_position - car.forward() * back, car.forward())
	if patch == null:
		return false
	Fx.splash(world, patch.global_position, CementPatch.DROP, 20)
	Bus.weapon_moment.emit(id, &"pour", patch.global_position, 0.8)
	return true


func bot_wants_fire(rivals: Array[Car]) -> bool:
	for r in rivals:
		var back := car.race_s - r.race_s
		if back > 8.0 and back < 24.0 and absf(r.spot.lateral - car.spot.lateral) < 2.2:
			return true
	return false
