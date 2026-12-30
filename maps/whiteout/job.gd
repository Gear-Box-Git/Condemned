extends SoloJob
## Three runs from the top of the mountain to the pond, each with an avalanche behind that
## follows the road down. The climb back up is quiet.

const RUNS := 3
## Metres of clear road when each slide lets go.
const HEAD_START := 34.0
## Per run: slowest and fastest the snow comes, in metres a second.
const PACE: Array[Vector2] = [Vector2(16.0, 26.0), Vector2(17.0, 27.0), Vector2(18.0, 28.0)]
## It gathers speed when the player is further off than this, to stay in the race.
const CLOSE := 13.0
## A slide lets go this far along the lap, from the start.
const BRINK := 6.0

var wave: SnowWave
var _away := false
## Race distance from the start to the far shore of the pond, where the snow stops.
var _down := 0.0


func _init() -> void:
	title = "Beat the Avalanche"
	goal = "Three slides, each faster. Reach the far side of the pond before the snow does."
	targets = [90.0, 80.0, 75.5]
	steps_total = RUNS
	weapon_crates = false


func _begin() -> void:
	var here := map as Whiteout
	_down = map.routes.main.wrap_s(here.pond_s + IcePond.HALF + 2.0 - map.start_s)
	wave = SnowWave.new()
	wave.add_to_group(&"keep")
	runner.world.add_child(wave)
	wave.setup(here)
	var mirror := JobMirror.new()
	mirror.car = car
	mirror.line = map.routes.main
	wave.add_child(mirror)


func _tick(dt: float) -> void:
	var from := map.routes.main.length * steps_done
	# The first one goes with the lights, so waiting on the grid is no way out.
	if not _away and (steps_done == 0 or car.race_s > from + BRINK):
		_let_go()
	if not _away:
		wave.settle(dt)
		return
	var pace: Vector2 = PACE[steps_done]
	chase_pace = clampf(pace.x + (chase_gap() - CLOSE) * 0.55, pace.x, pace.y)
	wave.roll(chase_s, dt)
	if car.race_s > from + _down:
		_away = false
		chase_s = -INF
		step_done()


func _let_go() -> void:
	_away = true
	start_chase(HEAD_START, PACE[steps_done].x)
	wave.wake()
	var here := map as Whiteout
	# The mountain is less and less steady: logs, then the pond; at last the cable car.
	if steps_done == 1:
		_drop(here.pond)
		for d in map.small_drops:
			if d is SnowLog:
				d.drop()
	elif steps_done == 2:
		_drop(here.tower)


func _drop(piece: DemolitionPiece) -> void:
	runner.rules.charges[piece.index] = MatchRules.CHARGES_TO_FALL
	piece.set_charges(MatchRules.CHARGES_TO_FALL, true)


## Under the front: buried, not merely caught.
func _on_caught() -> void:
	car.set_meta(&"crushed", true)


func _on_player_out(cause: StringName) -> bool:
	fail({&"crushed": "Buried", &"wrecked": "Wrecked", &"fell": "Through the ice"}.get(cause, "Caught"))
	return false


func marks() -> Array[Vector3]:
	if not _away:
		return []
	return [map.routes.main.point(map.start_s + _down) + Vector3.UP * 1.5]


func complete() -> void:
	super()
	chase_s = -INF


func fail(reason: String) -> void:
	super(reason)
	chase_s = -INF
