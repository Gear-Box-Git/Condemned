class_name TutorialRunner
extends FreeRunner
## About two minutes behind the wheel: drive, drift, shoot, the red line, getting out,
## planting a charge, and racing on what fell. Each step waits for the player to do it. A
## step that takes too long lets them through, so nobody is ever stuck here.

## Seconds of drifting, and share of the rival's bodywork, that count as learnt.
const DRIFT_SECONDS := 1.8
const DAMAGE_WANTED := 0.24
const DRIVE_METRES := 200.0
const LINE_SECONDS := 13.0
## Every step stays up long enough to be read, however quick the player is.
const READ_SECONDS := 6.0
## The line starts this far back and closes to the second number, near enough to be seen.
const LINE_GAP := Vector2(32.0, 9.0)
## It waits this long before it comes for a player who has been told to brake.
const LINE_WAITS := 3.0
const CHOICE_ALLOWED := 14.0

## id, title, patience in seconds. Words are in _words(), since they name the player's keys.
const STEPS := [
	[&"drive", "Drive", 40.0],
	[&"drift", "Drift", 35.0],
	[&"shoot", "Shoot", 35.0],
	[&"line", "Stay ahead of the red line", LINE_SECONDS],
	[&"out", "Now let it catch you", 14.0],
	[&"plant", "Plant a charge", 20.0],
	[&"fall", "Stand clear", 20.0],
	[&"wreckage", "Race on the wreckage", 35.0],
	[&"rules", "That is the game", 7.0]
]

var step := -1
var step_time := 0.0
## 0 to 1, for the bar under the words.
var done_share := 0.0

var _from_s := 0.0
var _drifted := 0.0
var _picked := 0
var _goal_s := 0.0


func setup(for_config: GameConfig) -> void:
	var c := Modes.solo(for_config, 3)
	c.map_id = Modes.TUTORIAL_MAP
	c.bot_skill = 0
	c.weapons_enabled = false
	c.start_mask = 0
	super(c)
	people = [cars[0]] as Array[Car]
	Bus.choice_made.connect(_on_choice_made)


func step_id() -> StringName:
	return STEPS[step][0] if step >= 0 and step < STEPS.size() else &""


func title() -> String:
	return STEPS[step][1] if step_id() != &"" else ""


func words() -> String:
	var text := ""
	match step_id():
		&"drive":
			text = "Hold %s to go, %s to brake. Steer with %s and %s." % [
				_key(&"accelerate"), _key(&"brake"), _key(&"left"), _key(&"right")
			]
		&"drift":
			text = "Turn into a bend, tap or hold %s, and keep your foot down." % _key(&"handbrake")
		&"shoot":
			text = "You hold a rivet gun. Line up behind the car ahead and hold %s." % _key(&"fire")
		&"line":
			text = "It trails the pack. If it catches you, you are out of the round."
		&"out":
			text = "Everyone gets knocked out. Hold %s and see what happens." % _key(&"brake")
		&"plant":
			text = "First out charges a big piece. Pick A, B or C with %s and %s, then press %s." % [
				_key(&"left"), _key(&"right"), _key(&"fire")
			]
		&"fall":
			text = "Two charges crack it, the third drops it. Red marks where it lands."
		&"wreckage":
			text = "Cars are mended every round. The map is not. Find the way through."
		&"rules":
			text = "Last car running scores 2, second scores 1. First to 8 wins the match."
	return text


func _key(action: StringName) -> String:
	return ModeHud.key_text(config.devices[0], action)


func _begin_round() -> void:
	super()
	for p in range(1, 4):
		_park(cars[p])
	# One more charge brings any of them down.
	for i in MatchRules.PIECES:
		rules.charges[i] = MatchRules.CHARGES_TO_FALL - 1
		map.pieces[i].set_charges(rules.charges[i], false)


func _go() -> void:
	_next()


func _next() -> void:
	step += 1
	step_time = 0.0
	done_share = 0.0
	if step >= STEPS.size():
		Saves.set_progress("tutorial_done", true)
		_finish()
		return
	if step > 0:
		Sfx.play(&"checkpoint")
	Sfx.play(&"tip")
	var me := cars[0]
	_from_s = me.race_s
	match step_id():
		&"shoot":
			bring_in(cars[1], me.race_s + 24.0)
		&"line":
			me.weapon = null
			for p in [1, 2]:
				bring_in(cars[p], me.race_s + 9.0 * p)
			line.start(me.race_s - LINE_GAP.x)
		&"plant":
			_open_plant()
		&"fall":
			_watch_the_fall()
		&"wreckage":
			_race_the_wreckage()


func _open_plant() -> void:
	line.active = false
	for p in range(1, 4):
		bring_in(cars[p], cars[0].race_s + 9.0 * p)
	# With nobody at the wheel the view follows the others.
	people = cars.duplicate()
	rules.pending[0] = MatchRules.Choice.BIG
	_open_choice(0)
	choices[0].left = CHOICE_ALLOWED


## The next race distance that is `metres` short of the piece they picked.
func _short_of_piece(metres: float) -> float:
	var main := map.routes.main
	var at := main.project(map.pieces[_picked].badge_down).x
	var from := cars[0].race_s
	return from + fposmod(at - metres - main.wrap_s(map.start_s + from), main.length)


## The others come up to the piece as it goes, so the player sees what they did.
func _watch_the_fall() -> void:
	var start := _short_of_piece(130.0)
	for p in range(1, 4):
		bring_in(cars[p], start + 9.0 * p)
	_frame()
	camera.snap()


func _race_the_wreckage() -> void:
	var me := cars[0]
	var start := _short_of_piece(110.0)
	_goal_s = start + 280.0
	_from_s = start
	bring_in(me, start)
	for p in range(1, 4):
		bring_in(cars[p], start - 6.0 + 9.0 * p)
	people = [me] as Array[Car]
	_frame()
	camera.snap()


func _tick_racing(dt: float) -> void:
	super(dt)
	_tick_choices(dt)
	step_time += dt
	var me := cars[0]
	match step_id():
		&"drive":
			done_share = (me.race_s - _from_s) / DRIVE_METRES
		&"drift":
			if me.drifting and me.drift_amount() > 0.15:
				_drifted += dt
			done_share = _drifted / DRIFT_SECONDS
		&"shoot":
			_tick_shoot(me)
		&"line", &"out":
			_tick_line(dt, me)
			return
		&"plant":
			# Moves on when the choice is made.
			done_share = 0.0
			return
		&"fall":
			done_share = 1.0 if map.is_settled() and step_time > 1.0 else 0.0
		&"wreckage":
			done_share = (me.race_s - _from_s) / (_goal_s - _from_s)
		_:
			done_share = step_time / float(STEPS[step][2])
	if done_share >= 1.0 and step_time >= READ_SECONDS or step_time > STEPS[step][2]:
		_next()


func _tick_shoot(me: Car) -> void:
	var rival := cars[1]
	if me.weapon == null and not me.out:
		me.weapon = Weapon.create(&"rivet_gun", me, world)
	if rival.last_attacker == 0:
		done_share = 1.0 if rival.out else rival.damage.total / DAMAGE_WANTED
	if not rival.out and not me.out and rival.race_s < me.race_s - 4.0:
		move_to(rival, me.race_s + 26.0)


func _tick_line(dt: float, me: Car) -> void:
	# Here it trails the player, not the pack, so a slow learner is not out in seconds.
	if step_id() == &"line":
		done_share = step_time / LINE_SECONDS
		line.gap = lerpf(LINE_GAP.x, LINE_GAP.y, done_share)
	elif step_time < LINE_WAITS:
		return
	else:
		# Faster than a car can reverse, whichever way it has ended up facing.
		line.race_s += 8.0 * dt
	line.advance(dt, me.race_s)
	if step_id() == &"line":
		if done_share >= 1.0:
			_next()
	elif step_time > STEPS[step][2]:
		# Someone who would rather keep racing gets caught all the same.
		line.race_s = minf(line.race_s + 25.0 * dt, me.race_s + 1.0)


## The bot being shot at dawdles, so it can be caught.
func _poll(dt: float) -> void:
	super(dt)
	if step_id() == &"shoot" and not cars[1].out and cars[1].forward_speed > 17.0:
		cars[1].input.throttle = 0.0


func _on_out(c: Car, cause: StringName) -> void:
	if c != cars[0]:
		if not line.active:
			super(c, cause)
		return
	if step_id() == &"line" or step_id() == &"out":
		step = STEPS.find_custom(func(row: Array) -> bool: return row[0] == &"out")
		_next()
	else:
		super(c, cause)


func _on_choice_made(player: int, _kind: int, option: int, _auto: bool) -> void:
	if player == 0 and step_id() == &"plant":
		_picked = option
		_next()


func result() -> Dictionary:
	var out := super()
	out.merge({"winner": 0, "lines": ["Tutorial finished"] as Array[String]}, true)
	return out
