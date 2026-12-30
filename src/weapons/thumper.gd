extends Weapon
## Slams a tamper plate into the road. The shock throws every car near by up and outward.
## Counter: keep a few lengths away, or be in the air when it lands.


func _init() -> void:
	ammo = 2
	cooldown = 1.0


func _use() -> bool:
	var slam := ThumperSlam.new()
	slam.car = car
	slam.rig = rig
	rig.linger = 1.0
	world.add_child(slam)
	Bus.weapon_moment.emit(id, &"charge", car.global_position, 0.6)
	return true


func bot_wants_fire(rivals: Array[Car]) -> bool:
	for r in rivals:
		if Blow.gap(r, car.global_position) < 4.6 and r.grounded > 0:
			return true
	return false
