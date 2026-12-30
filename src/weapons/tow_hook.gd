extends Weapon
## Fires a hook on a cable. Latched, the winch hauls its owner up the road and holds the
## other car back. Fire again to yank and let go. Counter: get a wall or another car into
## the line, or brake and make them hit you.

var line: TowLine


func _use() -> bool:
	line = TowLine.fire(world, car)
	active = true
	rig.parts[&"hook"].hide()
	Bus.weapon_fired.emit(car, id)
	return false


func _running(_dt: float, pressed: bool) -> void:
	if is_instance_valid(line) and not line.done:
		if pressed:
			line.yank()
		return
	active = false
	ammo = 0


func bot_wants_fire(rivals: Array[Car]) -> bool:
	if active:
		# Ride the winch, then throw them behind as it brings the cars together.
		return is_instance_valid(line) and line.target != null and line.length() < 6.5
	for r in rivals:
		if lined_up(r, 21.0, 1.1) and r.global_position.distance_to(car.global_position) > 7.5:
			return true
	return false
