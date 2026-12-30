extends Weapon
## Throws a spinning cutting disc down the road. It hugs the ground, comes back off walls and
## does not care whose car it meets, its owner's included. Counter: change lane, or let it
## bounce past.


func _init() -> void:
	ammo = 2
	cooldown = 0.7


func _use() -> bool:
	SawDisc.launch(world, car)
	rig.recoil = 1.0
	return true


func bot_wants_fire(rivals: Array[Car]) -> bool:
	for r in rivals:
		if lined_up(r, 30.0, 1.3):
			return true
	return false
