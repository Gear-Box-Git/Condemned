extends Weapon
## Tips a load of building blocks on the road. They trip whoever drives through, kick about,
## and stay for the round. Counter: go round, climb them in a car made for rubble, or pick
## them up with a magnet.


func _init() -> void:
	ammo = 2
	cooldown = 0.9


func _use() -> bool:
	var heap := BlockHeap.new()
	heap.owner_car = car
	world.add_child(heap)
	heap.tip()
	rig.recoil = 1.0
	Bus.weapon_moment.emit(id, &"dump", heap.global_position, 0.9)
	return true


func bot_wants_fire(rivals: Array[Car]) -> bool:
	for r in rivals:
		var back := car.race_s - r.race_s
		if back > 9.0 and back < 26.0 and absf(r.spot.lateral - car.spot.lateral) < 2.4:
			return true
	return false
