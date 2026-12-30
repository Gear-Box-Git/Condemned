extends SoloJob
## Pick the ship clean before the tide comes in, with two of the yard's drivers after you.
## Her side is already cut open, so there are two ways out of the hull, and both hold loot:
## it takes two laps, and the second one is wet.

## What, where in world x and z. The hull floods first.
const LOADS: Array = [
	["coil", Vector2(-46, -10.8)],
	["bell", Vector2(-4, -23.8)],
	["ports", Vector2(36, -24.4)],
	["screw", Vector2(58, -13.6)],
	["coil", Vector2(113, 0)],
	["ports", Vector2(30, 7.6)],
	["bell", Vector2(78, 5.4)],
	["screw", Vector2(16, 51.6)],
	["ports", Vector2(-40, 32.6)],
	["coil", Vector2(-105, 14)]
]

var loot: Array[BeachLoot] = []
var tide: BeachTide


func _init() -> void:
	title = "Before the Tide"
	goal = "Steal all ten loads of brass and copper before the sea takes the ship."
	targets = [100.0, 75.0, 58.0]
	time_limit = 125.0
	rivals = 2
	softness = 0.6
	steps_total = LOADS.size()


func _begin() -> void:
	runner.set_mask(2)
	tide = BeachTide.new()
	tide.add_to_group(&"keep")
	runner.world.add_child(tide)
	tide.setup(map)
	for i in LOADS.size():
		var load := BeachLoot.new()
		load.add_to_group(&"keep")
		runner.world.add_child(load)
		var at: Vector2 = LOADS[i][1]
		load.setup(LOADS[i][0], Vector3(at.x, 0.0, at.y), i * 1.9)
		load.taken.connect(step_done)
		loot.append(load)


func rival_driver(rival: Car) -> BotDriver:
	var d := HunterDriver.new(rival, map, rival_skill, runner.config.match_seed * 31 + rival.player)
	d.prey = car
	return d


func _tick(dt: float) -> void:
	tide.flow(elapsed / time_limit)
	for c in runner.live():
		tide.wade(c, dt)
	for l in loot:
		l.watch(car, dt)


## The next three round the lap, so the screen stays readable.
func marks() -> Array[Vector3]:
	var line := map.routes.main
	var left := loot.filter(func(l: BeachLoot) -> bool: return not l.is_taken)
	var ahead := func(l: BeachLoot) -> float:
		return fposmod(line.project(l.global_position).x - car.spot.s + 6.0, line.length)
	left.sort_custom(func(a: BeachLoot, b: BeachLoot) -> bool: return ahead.call(a) < ahead.call(b))
	var out: Array[Vector3] = []
	for l: BeachLoot in left.slice(0, 3):
		out.append(l.mark())
	return out


## A wreck costs a few seconds, not the job.
func _on_player_out(_cause: StringName) -> bool:
	return true


func _on_time_up() -> void:
	fail("The tide came in")
