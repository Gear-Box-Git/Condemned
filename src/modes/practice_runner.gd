class_name PracticeRunner
extends FreeRunner
## Any map with any pieces down. Pieces can be dropped or put back while driving. It ends
## when the player leaves, so it never emits a result.

## Keys and buttons that drop or raise A, B and C, then bring the car back to the road.
## One that a player has bound to driving is ignored.
const KEYS: Array[int] = [KEY_1, KEY_2, KEY_3, KEY_R]
const BUTTONS: Array[int] = [
	JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN
]

## player -> seconds on the current lap, or -1 before the first line or after being moved
var lap_time := [-1.0, -1.0, -1.0, -1.0]
var last_lap := [-1.0, -1.0, -1.0, -1.0]
## mask -> best lap by anyone, since each combination is its own track
var best := {}

var _lap := [-1, -1, -1, -1]
var _lap_mask := [0, 0, 0, 0]


## Drops a standing piece with its usual warning, or puts a fallen one back at once.
func toggle_piece(i: int) -> void:
	var piece := map.pieces[i]
	if piece.is_busy():
		return
	if piece.state == DemolitionPiece.State.DOWN:
		rules.charges[i] = 0
		piece.reset_piece()
		for c in live():
			_clear_of_walls(c)
	else:
		rules.charges[i] = MatchRules.CHARGES_TO_FALL
		piece.set_charges(MatchRules.CHARGES_TO_FALL, true)


## A piece that stands up again may do so around a car; that car goes back to the road.
func _clear_of_walls(c: Car) -> void:
	if c.spot.off_road > 0.0 or c.spot.branch >= 0:
		reset_car(c)


func reset_people() -> void:
	for c in people:
		if not c.out:
			_moved(c)
			reset_car(c)


func _tick_racing(dt: float) -> void:
	super(dt)
	for c in people:
		_time_lap(c, dt)


func _time_lap(c: Car, dt: float) -> void:
	var p := c.player
	if lap_time[p] >= 0.0:
		lap_time[p] += dt
	if map.mask() != _lap_mask[p]:
		_lap_mask[p] = map.mask()
		lap_time[p] = -1.0
	var lap := floori(c.race_s / map.routes.main.length)
	if lap <= _lap[p]:
		return
	_lap[p] = lap
	if lap_time[p] > 0.0:
		last_lap[p] = lap_time[p]
		if lap_time[p] < best.get(map.mask(), INF):
			best[map.mask()] = lap_time[p]
	lap_time[p] = 0.0


func _moved(c: Car) -> void:
	lap_time[c.player] = -1.0


func _on_out(c: Car, cause: StringName) -> void:
	super(c, cause)
	_moved(c)


func _unhandled_input(event: InputEvent) -> void:
	if phase != Phase.RACING or not event.is_pressed() or event.is_echo():
		return
	var i := -1
	if event is InputEventKey and not _is_bound(event.physical_keycode, true):
		i = KEYS.find(event.physical_keycode)
	elif event is InputEventJoypadButton and not _is_bound(event.button_index, false):
		i = BUTTONS.find(event.button_index)
	if i == 3:
		reset_people()
	elif i >= 0:
		toggle_piece(i)


func _is_bound(code: int, is_key: bool) -> bool:
	for d: Variant in drivers:
		if d is HumanDriver and (d.device < 0) == is_key and d.bindings.values().has(code):
			return true
	return false
