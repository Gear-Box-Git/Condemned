extends Weapon
## Fire swings a cage up round the car. Until it is used up or drops off, it takes what other
## weapons do. Counter: wear it down with cheap shots, wait it out, or ram the car, which it
## does not stop.

const SECONDS := 8.0
const STRENGTH := 0.5
## The least one blow takes out of it, so rivets do wear it down.
const WEAR := 0.045

var left := 0.0
var strength := STRENGTH


func _use() -> bool:
	left = SECONDS
	active = true
	rig.raise_cage(1.0)
	Bus.weapon_fired.emit(car, id)
	Bus.weapon_moment.emit(id, &"deploy", car.global_position, 0.8)
	return false


func _running(dt: float, _pressed: bool) -> void:
	left -= dt
	if left <= 0.0 or strength <= 0.0:
		Bus.weapon_moment.emit(id, &"drop", car.global_position, 0.7)
		active = false
		ammo = 0


func absorb(damage: float) -> bool:
	if not active or strength <= 0.0:
		return false
	strength -= maxf(damage, WEAR)
	rig.raise_cage(strength / STRENGTH)
	Fx.sparks(world, car.global_position + Vector3.UP * 1.4, 8)
	Bus.weapon_moment.emit(id, &"block", car.global_position, clampf(damage * 4.0, 0.3, 1.0))
	return true


func bot_wants_fire(rivals: Array[Car]) -> bool:
	if active:
		return false
	for n: Node3D in car.get_tree().get_nodes_in_group(&"bot_avoid"):
		var near := n.global_position.distance_to(car.global_position)
		if (n is DynamiteStick and near < 9.0) or (n is SawDisc and near < 14.0):
			return true
	for r in rivals:
		var back := car.race_s - r.race_s
		if r.weapon and back > 0.0 and back < 15.0 and absf(r.spot.lateral - car.spot.lateral) < 2.5:
			if r.weapon.id in [&"rivet_gun", &"breaker", &"road_saw", &"tow_hook", &"magnet"]:
				return true
	return false


func net_state() -> Array:
	return [strength]


func apply_net_state(state: Array) -> void:
	strength = float(state[0])
	if active:
		rig.raise_cage(strength / STRENGTH)
