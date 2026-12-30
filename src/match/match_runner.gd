class_name MatchRunner
extends Node3D
## Runs one match on one map: grid, countdown, red line, knockouts, demolition choices,
## scoring, next round. Rules live in MatchRules; this gives them a clock and a world.

enum Phase { IDLE, COUNTDOWN, RACING, ROUND_OVER, MATCH_OVER }

## Play is over. `result` has mode, map_id, winner (-1 for none) and points; solo jobs add
## medal (0 to 3), score and best.
signal finished(result: Dictionary)
## Cars went out in this tick: player -> race distance, and player -> cause.
signal knocked_out(gone: Dictionary, causes: Dictionary)

const ROUND_SECONDS := 40.0
const CHOICE_SECONDS := 5.0
const OVER_SECONDS := 3.6
const STUCK_SECONDS := 2.2
const WRONG_WAY_SECONDS := 1.8
## Moving but getting nowhere for this long also earns a reset.
const NO_PROGRESS_SECONDS := 4.0
## How fast the pack's tow builds and fades, per second.
const TOW_RISE := 0.15
const TOW_FADE := 0.035

var config: GameConfig
var rules: MatchRules
var map: GameMap
var cars: Array[Car] = []
var drivers: Array = []
var line: RedLine
var camera: ChaseCamera
## Rivets, dynamite, loose panels: cleared each round except the group "keep".
var world: Node3D
var phase := Phase.IDLE
var clock := 0.0
## player -> {kind, options, index, left, was}
var choices := {}
var rng := RandomNumberGenerator.new()
var pickups: Array[WeaponPickup] = []
## Hosting a networked match: what tells the others. Null otherwise.
var link: HostLink
var stats := {"resets": 0, "causes": {}, "round_times": []}

var _stuck := [0.0, 0.0, 0.0, 0.0]
var _wrong := [0.0, 0.0, 0.0, 0.0]
var _idle := [0.0, 0.0, 0.0, 0.0]
var _best_s := [0.0, 0.0, 0.0, 0.0]
var _last_count := 0
var _overtime := false


func setup(for_config: GameConfig) -> void:
	config = for_config
	if Net.hosting():
		link = HostLink.new()
		link.runner = self
	rng.seed = config.match_seed
	rules = _make_rules()
	map = GameMap.create(config.map_id)
	add_child(map)
	map.build()
	assert(map.pieces.size() == MatchRules.PIECES, "a map needs pieces A, B and C")
	world = Node3D.new()
	world.name = "World"
	add_child(world)
	line = RedLine.new()
	add_child(line)
	line.setup(map.routes, map.start_s, map.line_pace)
	for p in MatchRules.PLAYERS:
		var car := Car.create(config.cars[p], p, Palette.player(p))
		car.add_to_group(&"cars")
		add_child(car)
		Sfx.attach_car(car)
		cars.append(car)
		Looks.apply(car.visual, config.looks[p])
		drivers.append(null)
		set_driver(p, config.devices[p])
	camera = ChaseCamera.new()
	camera.map = map
	camera.cars = cars
	add_child(camera)
	camera.make_current()
	if config.weapons_enabled:
		for spot in map.pickups:
			var pick := WeaponPickup.new()
			add_child(pick)
			pick.global_position = map.road_transform(spot.x, spot.y, 0.0).origin
			pickups.append(pick)
	Bus.panel_lost.connect(_on_panel_lost)
	if link:
		add_child(link)


func _make_rules() -> MatchRules:
	return MatchRules.new(config.points_target, config.seats())


## False where points mean nothing, so the HUD can leave the scores out.
func shows_scores() -> bool:
	return true


func result() -> Dictionary:
	return {
		"mode": config.mode, "map_id": config.map_id, "winner": rules.match_winner,
		"points": rules.points.duplicate(), "seats": rules.seats.duplicate()
	}


func start_match() -> void:
	_begin_round()


## Put another device, or a bot, in charge of a car. Works in the middle of a round.
func set_driver(p: int, device: int) -> void:
	config.devices[p] = device
	if config.is_bot(p):
		drivers[p] = BotDriver.new(cars[p], map, config.bot_skill, config.match_seed * 31 + p)
	elif device == GameConfig.DEVICE_EMPTY:
		drivers[p] = null
	elif config.is_remote(p):
		drivers[p] = RemoteDriver.new(link)
	else:
		drivers[p] = HumanDriver.new(device)
	if choices.has(p):
		choices[p].was = true


func live() -> Array[Car]:
	return cars.filter(func(c: Car) -> bool: return not c.out)


func _begin_round() -> void:
	rules.start_round()
	for n in world.get_children():
		if not n.is_in_group(&"keep"):
			n.queue_free()
	map.on_round_start()
	choices.clear()
	_overtime = false
	# Whoever leads on points starts at the back.
	var order := rules.entrants.duplicate()
	order.sort_custom(
		func(a: int, b: int) -> bool:
			return a < b if rules.points[a] == rules.points[b] else rules.points[a] < rules.points[b]
	)
	for car in cars:
		if not order.has(car.player):
			_park(car)
	for slot in order.size():
		var car := cars[order[slot]]
		car.start_fresh(map.grid_transform(slot))
		car.spot = map.routes.locate(car.global_position, map.start_s, map.mask())
		car.race_s = map.routes.main.delta(map.start_s, car.spot.s)
		if car.has_meta(&"crushed"):
			car.remove_meta(&"crushed")
		_stuck[car.player] = 0.0
		_wrong[car.player] = 0.0
		_idle[car.player] = 0.0
		_best_s[car.player] = car.race_s
		if drivers[car.player] is BotDriver:
			drivers[car.player].on_round_start()
	line.active = false
	camera.snap()
	phase = Phase.COUNTDOWN
	clock = 3.0 if rules.round_number == 1 else 2.0
	_last_count = 0
	Bus.round_started.emit(rules.round_number, rules.is_decider)


## Takes a car out of play without a knockout.
func _park(car: Car) -> void:
	car.out = true
	car.freeze = true
	car.collision_layer = 0
	car.hide()
	car.global_position = Vector3(0, -500, 0)


func _physics_process(dt: float) -> void:
	match phase:
		Phase.COUNTDOWN:
			_poll(dt)
			clock -= dt
			var n := ceili(clock)
			if n != _last_count and n > 0:
				_last_count = n
				Bus.countdown.emit(n)
			if clock <= 0.0:
				phase = Phase.RACING
				clock = 0.0
				_go()
				for c in live():
					c.controls_locked = false
				Bus.racing_started.emit()
		Phase.RACING:
			clock += dt
			_poll(dt)
			_track_progress(dt)
			_help_out(dt)
			_tick_racing(dt)
		Phase.ROUND_OVER:
			clock += dt
			_poll(dt)
			_track_progress(dt)
			_tick_over(dt)


## The lights go out. Modes override these three to change what racing means.
func _go() -> void:
	line.start(-62.0)


func _tick_racing(dt: float) -> void:
	_advance_line(dt)
	_find_knockouts()
	_tick_choices(dt)
	_man_launcher()


func _tick_over(dt: float) -> void:
	_tick_choices(dt)
	if clock >= OVER_SECONDS and choices.is_empty() and map.is_settled():
		if rules.match_winner >= 0:
			phase = Phase.MATCH_OVER
			Bus.match_ended.emit(rules.match_winner, rules.points)
			finished.emit(result())
		else:
			_begin_round()


func _poll(dt: float) -> void:
	var pack := live()
	for car in cars:
		var d: Variant = drivers[car.player]
		if d == null:
			continue
		if d is BotDriver:
			if not car.out:
				d.poll(car.input, pack.filter(func(c: Car) -> bool: return c != car), dt)
		else:
			d.poll(car.input)


func _track_progress(dt: float) -> void:
	var mask := map.mask()
	var lead := -INF
	for c in live():
		var spot := map.routes.locate(c.global_position, c.spot.s, mask)
		c.race_s += map.routes.main.delta(c.spot.s, spot.s)
		c.spot = spot
		lead = maxf(lead, c.race_s)
	# Pack aid: the further back, the stronger the tow. It fades slowly, so a car that has
	# caught up still has the speed to get past. Same for humans and bots.
	for c in live():
		var tow := 1.0 + 0.18 * clampf((lead - c.race_s - 1.0) / 12.0, 0.0, 1.0)
		c.boost = move_toward(c.boost, tow, dt * (TOW_RISE if tow > c.boost else TOW_FADE))


func _advance_line(dt: float) -> void:
	if not _overtime and clock >= ROUND_SECONDS:
		_overtime = true
		line.begin_overtime()
		Bus.overtime_started.emit()
	var lead := -INF
	for c in live():
		lead = maxf(lead, c.race_s)
	line.advance(dt, lead)


func _help_out(dt: float) -> void:
	for c in live():
		var p := c.player
		var trying := c.input.throttle > 0.3 or c.input.brake > 0.3
		var stopped := c.linear_velocity.length() < 1.2
		_stuck[p] = _stuck[p] + dt if (trying and stopped) or c.upside_down() else 0.0
		var against := c.forward().dot(c.spot.tangent) < -0.35 and c.forward_speed > 3.0
		_wrong[p] = _wrong[p] + dt if against else 0.0
		if c.race_s > _best_s[p] + 4.0 or c.race_s < _best_s[p] - 60.0:
			_best_s[p] = c.race_s
			_idle[p] = 0.0
		elif trying:
			_idle[p] += dt
		if c.spot.off_road > map.lost_beyond:
			_stuck[p] += dt * 2.0
		if _stuck[p] > STUCK_SECONDS or _wrong[p] > WRONG_WAY_SECONDS or _idle[p] > NO_PROGRESS_SECONDS:
			reset_car(c)


func reset_car(c: Car) -> void:
	_stuck[c.player] = 0.0
	_wrong[c.player] = 0.0
	_idle[c.player] = 0.0
	stats.resets += 1
	var s := c.spot.s
	# Never set a car down inside wreckage, or too close to a jump to make it: step forward
	# to an open bit of road.
	for i in 20:
		if not map.routes.main_closed_at(s, map.mask()) and map.routes.speed_range(s, map.mask()).x < 20.0:
			break
		s += 3.0
	var lane := map.routes.lane(s, map.mask())
	var best := (lane.x + lane.y) * 0.5
	var room := -1.0
	for f: float in [0.5, 0.2, 0.8, 0.0, 1.0]:
		var at := lerpf(lane.x, lane.y, f)
		var p := map.routes.main.point(s, at)
		var gap := 99.0
		for o in live():
			if o != c:
				gap = minf(gap, o.global_position.distance_to(p))
		if gap > room + 1.0:
			room = gap
			best = at
	c.place(map.road_transform(s, best), 9.0)
	c.shield = 1.2
	if drivers[c.player] is BotDriver:
		drivers[c.player].on_reset()
	Bus.car_reset.emit(c.player)


## Why this car is out, or an empty name if it is still racing.
func _cause_of(c: Car) -> StringName:
	if c.has_meta(&"crushed"):
		return &"crushed"
	if c.damage.wrecked():
		return &"wrecked"
	if c.global_position.y < map.kill_y:
		return &"fell"
	if line.active and c.race_s < line.race_s:
		return &"line"
	return &""


func _find_knockouts() -> void:
	var gone := {}
	var causes := {}
	for c in live():
		var cause := _cause_of(c)
		if cause != &"":
			gone[c.player] = c.race_s
			causes[c.player] = cause
	if not gone.is_empty():
		knocked_out.emit(gone, causes)
		_apply_knockouts(gone, causes)


func _apply_knockouts(gone: Dictionary, causes: Dictionary) -> void:
	rules.knock_out(gone)
	for p: int in gone:
		if rules.alive.has(p):
			continue
		stats.causes[causes[p]] = stats.causes.get(causes[p], 0) + 1
		_take_out(cars[p], causes[p])
		if rules.pending.has(p):
			_open_choice(p)
	if rules.round_over:
		_end_round()


func _take_out(c: Car, cause: StringName) -> void:
	c.out = true
	c.input.clear()
	c.weapon = null
	Bus.car_out.emit(c.player, cause, c.global_position)
	if cause != &"fell":
		c.visual.set_wreck(true)
		if cause == &"wrecked":
			c.apply_central_impulse(Vector3.UP * c.mass * 6.0)
			c.apply_torque_impulse(c.global_basis.x * c.inertia.x * 1.4)
			Bus.emit_everywhere(Bus.explosion, [c.global_position, 0.7])
	# The shell slides to a stop, then clears so it never blocks the road.
	var t := create_tween()
	t.tween_interval(1.6)
	t.tween_callback(
		func() -> void:
			if c.out:
				c.freeze = true
				c.collision_layer = 0
				c.hide()
	)


func _end_round() -> void:
	phase = Phase.ROUND_OVER
	stats.round_times.append(clock)
	for g in get_tree().get_nodes_in_group(Gunner.GROUP):
		g.queue_free()
	clock = 0.0
	line.active = false
	Bus.round_ended.emit(rules.alive[0], rules.points)


# Demolition choices


func _open_choice(player: int) -> void:
	var kind: int = rules.pending[player]
	var options: Array = []
	if kind == MatchRules.Choice.BIG:
		for i in rules.standing_pieces():
			if not map.pieces[i].is_busy():
				options.append(i)
	else:
		options = _small_options()
	if options.is_empty():
		rules.pending.erase(player)
		return
	choices[player] = {
		"kind": kind, "options": options, "index": 0, "left": CHOICE_SECONDS, "was": true,
		"bot_wait": rng.randf_range(0.8, 2.2)
	}
	Bus.choice_opened.emit(player, kind, options, CHOICE_SECONDS)


## Whoever is out, and has made any choice they had, joins the launcher beside the camera.
func _man_launcher() -> void:
	if not config.weapons_enabled or phase != Phase.RACING:
		return
	var there := get_tree().get_nodes_in_group(Gunner.GROUP).map(func(g: Gunner) -> int: return g.player)
	for p: int in rules.out_order:
		if drivers[p] != null and not choices.has(p) and not there.has(p):
			Gunner.enter(self, p)


func _small_options() -> Array:
	var out: Array = []
	for i in map.small_drops.size():
		if not map.small_drops[i].used:
			out.append(i)
	return out.slice(0, 3)


func _tick_choices(dt: float) -> void:
	for player: int in choices.keys():
		var c: Dictionary = choices[player]
		c.left -= dt
		if config.is_bot(player):
			c.bot_wait -= dt
			if c.bot_wait <= 0.0:
				var pick: int = c.options[rng.randi() % c.options.size()]
				if c.kind == MatchRules.Choice.BIG:
					pick = drivers[player].pick_piece(c.options, rules.charges)
				_choose(player, pick, false)
				continue
		else:
			var i := cars[player].input
			var move := int(i.steer > 0.5) - int(i.steer < -0.5)
			if not c.was:
				if move != 0:
					c.index = posmod(c.index + move, c.options.size())
					Bus.choice_moved.emit(player, c.options[c.index])
				elif i.fire or i.throttle > 0.8:
					_choose(player, c.options[c.index], false)
					continue
			c.was = move != 0 or i.fire or i.throttle > 0.3
		if c.left <= 0.0:
			_choose(player, c.options[c.index], true)


func _choose(player: int, option: int, was_auto: bool) -> void:
	var kind: int = choices[player].kind
	choices.erase(player)
	if kind == MatchRules.Choice.BIG:
		var count := rules.plant_charge(player, option)
		if count > 0:
			map.pieces[option].set_charges(count, true)
	elif rules.use_small_choice(player):
		map.small_drops[option].drop()
	Bus.choice_made.emit(player, kind, option, was_auto)


func _on_panel_lost(car: Car, zone: int) -> void:
	var panel := car.visual.detach_panel(zone)
	if panel == null:
		return
	var body := LoosePanel.new()
	world.add_child(body)
	body.launch(car, panel, zone)
