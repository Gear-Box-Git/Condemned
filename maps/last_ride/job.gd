extends SoloJob
## The big wheel comes off its stand and follows the player round the lap, while the
## coaster and the carousel come down ahead.

## Metres of clear road at the start.
const HEAD_START := 26.0
## The wheel never rolls slower than this, so dawdling always ends badly.
const SLOWEST := 17.0
const FASTEST := 28.0
## It gathers speed when the player is further off than this, to stay in the race.
const CLOSE := 16.0
## Race distances at which the other two pieces are let go. Early enough that even a fast
## car finds them already on the ground.
const DROPS := [[-99.0, 2], [8.0, 1]]

var wheel: RollingWheel
var _dropped := 0


func _init() -> void:
	title = "Runaway Wheel"
	goal = "The big wheel is loose behind you. Stay ahead of it for one lap."
	targets = [26.5, 19.5, 17.7]
	time_limit = 0.0
	weapon_crates = false


func _begin() -> void:
	wheel = RollingWheel.new()
	wheel.add_to_group(&"keep")
	runner.world.add_child(wheel)
	wheel.setup(map as LastRide)
	var mirror := JobMirror.new()
	mirror.car = car
	mirror.line = map.routes.main
	wheel.add_child(mirror)
	start_chase(HEAD_START, SLOWEST)


func _tick(dt: float) -> void:
	chase_pace = clampf(SLOWEST + (chase_gap() - CLOSE) * 0.55, SLOWEST, FASTEST)
	wheel.roll(chase_s, dt)
	if _dropped < DROPS.size() and car.race_s >= DROPS[_dropped][0]:
		var piece: int = DROPS[_dropped][1]
		_dropped += 1
		runner.rules.charges[piece] = MatchRules.CHARGES_TO_FALL
		map.pieces[piece].set_charges(MatchRules.CHARGES_TO_FALL, true)
	if laps() >= 1:
		complete()


## The rim is on the roof: the car is flat, not merely caught.
func _on_caught() -> void:
	car.set_meta(&"crushed", true)


func complete() -> void:
	super()
	chase_s = -INF
	wheel.topple()


func fail(reason: String) -> void:
	super(reason)
	chase_s = -INF
	wheel.topple()
