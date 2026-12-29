class_name LaneWarning
extends Node3D
## Tells bots what a driver sees in the mirror: there is a gun or a ram right behind you in
## this lane. Sits on the road ahead of the nearest car in the armed one's line, where that
## car's bot is looking, and only while the threat is real. Only that
## car's bot heeds it.

const RADIUS := 1.7
## Metres to either side that still count as being in line.
const IN_LINE := 2.4

var car: Car
var reach := 20.0


static func attach(to: Node3D, armed: Car, metres: float) -> void:
	var w := LaneWarning.new()
	w.car = armed
	w.reach = metres
	w.top_level = true
	w.set_meta(&"avoid_radius", RADIUS)
	to.add_child(w)


## The car to warn, or null.
func threatened() -> Car:
	var best: Car = null
	var near := reach
	if car.out:
		return null
	for r in Blow.rivals(get_tree(), car):
		var gap := r.race_s - car.race_s
		if gap > 0.0 and gap < near and absf(r.spot.lateral - car.spot.lateral) < IN_LINE:
			near = gap
			best = r
	return best


func _physics_process(_dt: float) -> void:
	var target := threatened()
	var map := _map()
	if target == null or map == null:
		remove_from_group(&"bot_avoid")
		return
	# One of the two places ahead where a bot weighs up its lanes.
	var look := 8.0 + maxf(target.forward_speed, 0.0) * 0.75
	global_position = map.routes.main.point(target.spot.s + look * 0.6, car.spot.lateral)
	set_meta(&"avoid_only", target.player)
	add_to_group(&"bot_avoid")


func _map() -> GameMap:
	var runner := car.get_parent()
	return runner.get(&"map") as GameMap if runner else null
