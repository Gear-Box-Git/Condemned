class_name FreeRunner
extends MatchRunner
## Racing without rounds: no points, no red line unless a mode starts one, and cars that go
## out come back. Practice, solo jobs and the tutorial build on this.

const RESPAWN_SECONDS := 2.4
## The view makes room for a bot this close to a person, and lets go of it a little later.
const NEAR := 20.0
const NEAR_ENOUGH := 30.0

## A car further than this from the people is brought back to them. 0 turns it off.
var leash := 75.0
## Whether cars behind get the tow they would get in a match.
var pack_aid := true
var hud: ModeHud
## Whose race this is: the camera and the leash follow these cars.
var people: Array[Car] = []

## player -> seconds until the car returns
var _returning := {}


func setup(for_config: GameConfig) -> void:
	super(for_config)
	# One screen, and it belongs to the people.
	for p in config.humans():
		people.append(cars[p])
	if people.is_empty():
		people = cars.duplicate()
	camera.cars = people.duplicate()
	if config.start_mask != 0:
		set_mask(config.start_mask)
	hud = ModeHud.new()
	hud.runner = self
	add_child(hud)


func _make_rules() -> MatchRules:
	return MatchRules.new(config.points_target)


func shows_scores() -> bool:
	return false


func set_mask(value: int) -> void:
	for i in MatchRules.PIECES:
		rules.charges[i] = MatchRules.CHARGES_TO_FALL if value & (1 << i) else 0
	map.set_mask(value)


func _begin_round() -> void:
	for n in world.get_children():
		if not n.is_in_group(&"keep"):
			n.queue_free()
	map.on_round_start()
	choices.clear()
	_returning.clear()
	line.active = false
	var slot := 0
	for car in cars:
		if config.devices[car.player] == GameConfig.DEVICE_EMPTY:
			_park(car)
			continue
		car.start_fresh(map.grid_transform(slot))
		car.spot = map.routes.locate(car.global_position, map.start_s, map.mask())
		car.race_s = map.routes.main.delta(map.start_s, car.spot.s)
		_clean(car)
		slot += 1
	camera.snap()
	phase = Phase.COUNTDOWN
	clock = 3.0
	_last_count = 0
	Bus.round_started.emit(1, false)


func _go() -> void:
	pass


func _tick_racing(dt: float) -> void:
	for c in live():
		var cause := _cause_of(c)
		if cause != &"":
			_take_out(c, cause)
			_on_out(c, cause)
	_bring_back(dt)
	if leash > 0.0:
		_hold_together()
	_frame()


## Override to end play instead. By default every car comes back.
func _on_out(c: Car, _cause: StringName) -> void:
	_returning[c.player] = RESPAWN_SECONDS


func _track_progress(dt: float) -> void:
	super(dt)
	if not pack_aid:
		for c in live():
			c.boost = 1.0


func _bring_back(dt: float) -> void:
	for p: int in _returning.keys():
		_returning[p] -= dt
		if _returning[p] <= 0.0:
			_returning.erase(p)
			bring_in(cars[p], cars[p].race_s)


## Puts a car on the road, repaired and rolling, at a race distance.
func bring_in(c: Car, race_s: float) -> void:
	_returning.erase(c.player)
	c.start_fresh(c.global_transform)
	_clean(c)
	move_to(c, race_s)
	c.controls_locked = phase == Phase.COUNTDOWN
	if drivers[c.player] is BotDriver:
		drivers[c.player].on_round_start()


## Moves a car to a race distance without repairing it.
func move_to(c: Car, race_s: float) -> void:
	var s := map.routes.main.wrap_s(map.start_s + race_s)
	c.spot.s = s
	reset_car(c)
	c.spot = map.routes.locate(c.global_position, s, map.mask())
	c.race_s = race_s + map.routes.main.delta(s, c.spot.s)
	_best_s[c.player] = c.race_s


func _clean(c: Car) -> void:
	if c.has_meta(&"crushed"):
		c.remove_meta(&"crushed")
	_stuck[c.player] = 0.0
	_wrong[c.player] = 0.0
	_idle[c.player] = 0.0
	_best_s[c.player] = c.race_s


func _frame() -> void:
	var shown: Array[Car] = people.duplicate()
	for c in live():
		if people.has(c):
			continue
		var reach := NEAR_ENOUGH if camera.cars.has(c) else NEAR
		if people.any(func(p: Car) -> bool: return not p.out and absf(p.race_s - c.race_s) < reach):
			shown.append(c)
	camera.cars = shown


## People stay on one screen; bots that drift out of it rejoin just behind them.
func _hold_together() -> void:
	var lead := -INF
	for c in people:
		if not c.out:
			lead = maxf(lead, c.race_s)
	if lead == -INF:
		return
	for c in live():
		var is_person := people.has(c)
		if c.race_s < lead - leash:
			_moved(c)
			move_to(c, lead - (14.0 if is_person else 40.0))
		elif not is_person and c.race_s > lead + leash:
			move_to(c, lead - 40.0)


## Override to hear about a person being brought forward.
func _moved(_c: Car) -> void:
	pass


## Ends play. The last picture stays up for a moment before the result.
func _finish() -> void:
	if phase == Phase.RACING:
		phase = Phase.ROUND_OVER
		clock = 0.0
		line.active = false


func _tick_over(_dt: float) -> void:
	if clock >= 1.6:
		phase = Phase.MATCH_OVER
		finished.emit(result())
