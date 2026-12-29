class_name SoloJob
extends RefCounted
## One map's solo job. Each map that has one keeps it in maps/ID/job.gd, which extends this.
##
## Fill in the facts in _init(), so menus can read them without loading the map. Override
## the hooks. Call step_done() for each part done, then complete() or fail(why).

enum State { RUNNING, DONE, FAILED }

const MEDALS: Array[String] = ["No medal", "Bronze", "Silver", "Gold"]

# Facts for the menus
var title := ""
## One sentence that says what to do.
var goal := ""
## Scores for bronze, silver and gold.
var targets: Array[float] = [0.0, 0.0, 0.0]
var lower_is_better := true
## seconds, metres or anything countable, such as "cars"
var unit := "seconds"

# Set-up
var rivals := 0
var rival_skill := 1
var weapon_crates := true
## A weapon the player always holds, or empty.
var always_armed := &""
## Share of every blow the player's car feels.
var softness := 1.0
## Seconds allowed, or 0 for no limit.
var time_limit := 0.0
## Whether rivals who drop out of the picture rejoin behind the player.
var rivals_rejoin := true

# While running
var state := State.RUNNING
var why := ""
var steps_done := 0
## 0 for jobs with nothing to count.
var steps_total := 0
var elapsed := 0.0
var runner: JobRunner
var map: GameMap
var car: Car
## Something chasing the player along the track, as a race distance. Off until started.
var chase_s := -INF
var chase_pace := 0.0


## Override: build markers and moving parts. Add nodes under runner.world, in group "keep".
func _begin() -> void:
	pass


## Override to give rivals their own way of driving. Null means an ordinary bot.
func rival_driver(_rival: Car) -> BotDriver:
	return null


## Override: called every physics tick while the job runs.
func _tick(_dt: float) -> void:
	pass


## Override: the score if the job ended now. Time by default.
func score() -> float:
	return elapsed if unit == "seconds" else float(steps_done)


## Override: world points the HUD should mark, nearest first or in any order.
func marks() -> Array[Vector3]:
	return []


## Override: the player's car was knocked about; strength is 0 to 1.
func _on_hit(_strength: float) -> void:
	pass


## Override to let the player carry on. Return true if the car should come back.
func _on_player_out(cause: StringName) -> bool:
	fail({
		&"crushed": "Flattened", &"wrecked": "Wrecked", &"fell": "Off the edge"
	}.get(cause, "Caught"))
	return false


## Override: the clock ran out. Counting jobs keep what was done; the rest fail.
func _on_time_up() -> void:
	if unit != "seconds" and steps_done > 0:
		complete()
	else:
		fail("Out of time")


## Override: what is chasing the player got there.
func _on_caught() -> void:
	fail("Caught")


func begin(on: JobRunner) -> void:
	runner = on
	map = on.map
	car = on.cars[0]
	_begin()


func tick(dt: float) -> void:
	if state != State.RUNNING:
		return
	elapsed += dt
	if chase_s > -INF:
		chase_s += chase_pace * dt
	_tick(dt)
	if state == State.RUNNING and chase_s > car.race_s:
		_on_caught()
	if state == State.RUNNING and time_limit > 0.0 and elapsed >= time_limit:
		_on_time_up()


## Starts a chaser `behind` metres back, moving along the track at `pace` m/s.
func start_chase(behind: float, pace: float) -> void:
	chase_s = car.race_s - behind
	chase_pace = pace


func chase_gap() -> float:
	return car.race_s - chase_s


func laps() -> int:
	return maxi(floori(car.race_s / map.routes.main.length), 0)


func step_done() -> void:
	steps_done += 1
	Sfx.play(&"checkpoint")
	if steps_total > 0 and steps_done >= steps_total and state == State.RUNNING:
		complete()


func complete() -> void:
	if state == State.RUNNING:
		state = State.DONE


func fail(reason: String) -> void:
	if state == State.RUNNING:
		state = State.FAILED
		why = reason


## 0 for none, up to 3 for gold.
func medal_for(value: float) -> int:
	var medal := 0
	for i in 3:
		if value <= targets[i] if lower_is_better else value >= targets[i]:
			medal = i + 1
	return medal


func score_text(value: float) -> String:
	return "%.1f s" % value if unit == "seconds" else "%d %s" % [roundi(value), unit]


## Facts that would make the job unfair or unreadable. Tests want this empty.
func problems() -> PackedStringArray:
	var out := PackedStringArray()
	if title == "" or goal == "":
		out.append("needs a title and a goal")
	for i in 2:
		if targets[i] <= targets[i + 1] if lower_is_better else targets[i] >= targets[i + 1]:
			out.append("each medal must be harder than the one before")
	if rivals < 0 or rivals > 3:
		out.append("0 to 3 rivals")
	if unit == "seconds" and time_limit > 0.0 and time_limit < targets[0]:
		out.append("the limit ends before bronze")
	return out
