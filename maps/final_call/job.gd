extends SoloJob
## Catch the last plane out: chase it round the airport and drive up its ramp.

## Seconds at which each piece is set off. The plane has just gone by, the player has not
## got there yet, and three seconds of warning come first.
const FALLS: Array = [[2, 15.6], [0, 21.0], [1, 32.4]]
const LEAVES := 77.0

var plane: CargoPlane
var _next := 0


func _init() -> void:
	title = "Final Boarding"
	goal = "Chase the plane and drive up its ramp before it takes off. The airport comes down as you go."
	targets = [70.0, 54.0, 40.0]
	time_limit = LEAVES
	softness = 0.4
	weapon_crates = false


func _begin() -> void:
	plane = CargoPlane.new()
	plane.add_to_group(&"keep")
	runner.world.add_child(plane)
	plane.setup(map, map.start_s, LEAVES)


func _tick(dt: float) -> void:
	plane.advance(dt)
	if _next < FALLS.size() and elapsed >= float(FALLS[_next][1]):
		var piece: int = FALLS[_next][0]
		_next += 1
		runner.rules.charges[piece] = MatchRules.CHARGES_TO_FALL
		map.pieces[piece].set_charges(MatchRules.CHARGES_TO_FALL, true)
	if car.out:
		return
	plane.shed(dt, plane.race_at(elapsed) - car.race_s)
	if plane.is_aboard(car):
		plane.take_aboard(car)
		Sfx.play(&"checkpoint")
		complete()


func marks() -> Array[Vector3]:
	return [plane.mouth()] if plane and state == State.RUNNING else [] as Array[Vector3]


## A wreck costs a few seconds and most of the ground made up, not the job.
func _on_player_out(_cause: StringName) -> bool:
	return true


func _on_time_up() -> void:
	plane.on_its_own = true
	fail("It left without you")
