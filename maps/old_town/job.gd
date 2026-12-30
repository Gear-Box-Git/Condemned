extends SoloJob
## Flatten five marked houses while two rivals try to stop you.

## Distance along the road, side (1 outside the loop, -1 inside).
const HOUSES: Array[Vector2] = [
	Vector2(30.0, -1.0), Vector2(81.0, 1.0), Vector2(222.0, 1.0), Vector2(271.0, -1.0), Vector2(308.0, 1.0)
]

var houses: Array[CondemnedHouse] = []


func _init() -> void:
	title = "Five to Flatten"
	goal = "Ram the five marked houses until they fall. Each one down mends your car."
	targets = [95.0, 65.0, 45.0]
	time_limit = 120.0
	rivals = 2
	softness = 0.5
	steps_total = HOUSES.size()


func _begin() -> void:
	for i in HOUSES.size():
		_clear_plot(HOUSES[i])
		var house := CondemnedHouse.new()
		house.add_to_group(&"keep")
		runner.world.add_child(house)
		house.setup(map, HOUSES[i].x, HOUSES[i].y, i)
		house.flattened.connect(_on_flattened)
		houses.append(house)
	Bus.car_hit.connect(_on_car_hit)
	Bus.explosion.connect(_on_explosion)


func rival_driver(rival: Car) -> BotDriver:
	var d := HunterDriver.new(rival, map, rival_skill, runner.config.match_seed * 31 + rival.player)
	d.prey = car
	return d


## The ordinary house on this plot makes way for one that can break.
func _clear_plot(plot: Vector2) -> void:
	var at := map.routes.main.point(plot.x, (CondemnedHouse.FRONT + CondemnedHouse.HALF.y) * plot.y)
	for body: StaticBody3D in map.find_children("*", "StaticBody3D", true, false):
		if not body.has_meta(&"fade") or Vector2(body.position.x - at.x, body.position.z - at.z).length() > 4.0:
			continue
		var model: Node = body.get_meta(&"fade")
		if String(model.name).begins_with("house_"):
			model.queue_free()
			body.queue_free()


## A wreck costs a few seconds, not the job.
func _on_player_out(_cause: StringName) -> bool:
	return true


func marks() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for h in houses:
		if not h.is_down:
			out.append(h.mark())
	return out


func _on_car_hit(who: Car, at: Vector3, strength: float) -> void:
	if who != car or state != State.RUNNING:
		return
	for h in houses:
		if h.is_front(at):
			h.ram(at, strength * Car.SCRAPE_SPEED)


func _on_explosion(at: Vector3, strength: float) -> void:
	if state == State.RUNNING:
		for h in houses:
			h.blast(at, strength)


func _on_flattened() -> void:
	car.mend()
	step_done()
