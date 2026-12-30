extends SoloJob
## Three waves come off the dam behind the player, each quicker than the one before. The top
## of the climb is safe. A big piece comes down ahead between one wave and the next.

const WAVES := 3
## Metres of dry road at the start of each wave.
const HEAD_START := 28.0
## Distance along the lap where the climb ends and the water gives up.
const TOP := 398.0
## The slowest and fastest each wave runs, in m/s. It gathers speed when the player is
## further off than CLOSE, so it stays in the race.
const SLOWEST: Array[float] = [13.0, 14.5, 16.0]
const FASTEST: Array[float] = [26.0, 28.0, 30.0]
const CLOSE := 8.0
## [race distance in laps and metres, piece]. Each is let go long enough ahead that even a
## fast car sees it lying there in time to choose a side, and the gate only once the player is off the low road.
const DROPS := [[0, 10.0, 1], [0, 210.0, 2], [1, 140.0, 0]]

var surge: DamSurge
var _started := 0
var _dropped := 0


func _init() -> void:
	title = "High Water"
	goal = "The dam is going. Beat three waves to the top of the climb."
	targets = [75.0, 58.0, 52.0]
	steps_total = WAVES
	weapon_crates = false


func _begin() -> void:
	surge = DamSurge.new()
	surge.add_to_group(&"keep")
	runner.world.add_child(surge)
	surge.setup(map.routes.main)
	var mirror := JobMirror.new()
	mirror.car = car
	mirror.line = map.routes.main
	surge.add_child(mirror)
	_start_wave()


func _tick(dt: float) -> void:
	var lap := map.routes.main.length
	if chase_s > -INF:
		var wave := _started - 1
		chase_pace = clampf(SLOWEST[wave] + (chase_gap() - CLOSE) * 0.8, SLOWEST[wave], FASTEST[wave])
		surge.move(chase_s - wave * lap + map.start_s, dt)
		if car.race_s >= wave * lap + TOP - map.start_s:
			_stop()
			step_done()
	elif _started < WAVES and car.race_s >= _started * lap:
		_start_wave()
	if _dropped < DROPS.size():
		var d: Array = DROPS[_dropped]
		if car.race_s >= d[0] * lap + d[1]:
			_dropped += 1
			runner.rules.charges[d[2]] = MatchRules.CHARGES_TO_FALL
			map.pieces[d[2]].set_charges(MatchRules.CHARGES_TO_FALL, true)


func _start_wave() -> void:
	start_chase(HEAD_START, SLOWEST[_started])
	surge.begin(chase_s - _started * map.routes.main.length + map.start_s)
	_started += 1


func _stop() -> void:
	chase_s = -INF
	surge.drain()


## A wreck costs time, and the water does not wait.
func _on_player_out(_cause: StringName) -> bool:
	return true


## The safe end of the climb.
func marks() -> Array[Vector3]:
	return [] if chase_s == -INF else [map.routes.main.point(TOP) + Vector3.UP * 1.5]


func _on_caught() -> void:
	var at := car.global_position
	Fx.splash(runner.world, at, Color(0.62, 0.55, 0.42), 60)
	Sfx.play(&"cement_splash", at, 1.0)
	fail("Swept away")
