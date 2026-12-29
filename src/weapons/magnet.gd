extends Weapon
## Pulls in loose panels, rubble and lit dynamite, then throws the lot forward. Fire again
## to throw early. Counter: leave no litter near it, and get out of its line.

var field: MagnetField


func _use() -> bool:
	field = MagnetField.new()
	field.car = car
	world.add_child(field)
	field.begin()
	active = true
	Bus.weapon_fired.emit(car, id)
	Bus.weapon_moment.emit(id, &"hum", car.global_position, 1.0)
	return false


func _running(_dt: float, pressed: bool) -> void:
	if is_instance_valid(field) and field.pulling:
		if pressed and field.age > 0.3:
			field.throw()
		return
	active = false
	ammo = 0


func bot_wants_fire(rivals: Array[Car]) -> bool:
	for r in rivals:
		var to := r.global_position - car.global_position
		var d := to.length()
		var line := to.normalized().dot(car.forward())
		if not active and d > 6.0 and d < 34.0 and line > 0.93:
			return true
		if active and is_instance_valid(field) and field.age > 0.8 and d < 26.0 and line > cos(atan2(1.3, d)):
			return true
	return false
