extends TestSuite
## Party options, Cup, practice, solo jobs, looks and the tutorial.

const SAVE := "user://test_modes_save.json"


## A job made for the tests: reach a distance, or count, with every hook exercised.
class DashJob:
	extends SoloJob
	var metres := 60.0

	func _init() -> void:
		title = "Dash"
		goal = "Drive sixty metres."
		targets = [40.0, 30.0, 20.0]

	func _tick(_dt: float) -> void:
		if car.race_s > metres:
			complete()


class CountJob:
	extends SoloJob
	var caught := false

	func _init() -> void:
		title = "Count"
		goal = "Pass three marks."
		unit = "marks"
		lower_is_better = false
		targets = [1.0, 2.0, 3.0]
		steps_total = 3
		time_limit = 60.0

	func _tick(_dt: float) -> void:
		if car.race_s > 20.0 * (steps_done + 1):
			step_done()


## Drives like a bot but does what the tutorial asks.
class Pupil:
	extends BotDriver
	var lesson: TutorialRunner

	func poll(into: CarInput, rivals: Array[Car], dt: float) -> void:
		super(into, rivals, dt)
		match lesson.step_id():
			&"drift":
				into.handbrake = absf(into.steer) > 0.25
				into.throttle = 1.0
			&"out":
				into.throttle = 0.0
				into.brake = 1.0


var _real_path := ""


func _use_test_save() -> void:
	_real_path = Saves.path
	for ext: String in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(SAVE + ext)
	Saves.path = SAVE
	Saves.load_file()


func _restore_save() -> void:
	Saves.path = _real_path
	Saves.load_file()


func _config(mode: StringName, seat_one := GameConfig.DEVICE_BOT) -> GameConfig:
	var c := GameConfig.new()
	c.mode = mode
	c.devices = [seat_one, GameConfig.DEVICE_EMPTY, GameConfig.DEVICE_EMPTY, GameConfig.DEVICE_EMPTY]
	return c


func _open(r: MatchRunner, c: GameConfig) -> void:
	add_child(r)
	r.setup(c)
	await get_tree().physics_frame
	await get_tree().physics_frame


## Runs until `until` is true; returns the seconds it took, or -1.
func _run(seconds: float, until: Callable) -> float:
	for i in int(seconds * 60.0):
		if until.call():
			return i / 60.0
		await get_tree().physics_frame
	return -1.0


# Party


func test_empty_seats_score_and_choose() -> void:
	var r := MatchRules.new(8, [0, 2])
	r.start_round()
	equal(r.alive, [0, 2] as Array[int], "only taken seats race")
	r.knock_out({0: 5.0})
	check(r.round_over, "one car left ends it")
	equal(r.points, PackedInt32Array([1, 0, 2, 0]), "2 and 1")
	equal(r.pending, {0: MatchRules.Choice.BIG}, "two cars still change the map")
	var three := MatchRules.new(8, [0, 1, 3])
	three.start_round()
	three.knock_out({0: 1.0})
	three.knock_out({1: 1.0})
	equal(three.pending, {0: MatchRules.Choice.BIG, 1: MatchRules.Choice.SMALL}, "three cars: both choices")
	var last := MatchRules.new(2, [0, 1])
	last.start_round()
	last.knock_out({0: 1.0})
	equal(last.match_winner, 1, "target reached")
	check(last.pending.is_empty(), "no charge after the match is won")


func test_fill_with_bots() -> void:
	var c := GameConfig.new()
	c.devices = [-1, 0, GameConfig.DEVICE_EMPTY, GameConfig.DEVICE_EMPTY]
	c.fill_with_bots(1)
	equal(c.devices, [-1, 0, GameConfig.DEVICE_BOT, GameConfig.DEVICE_EMPTY] as Array[int], "one bot")
	equal(c.seats(), [0, 1, 2] as Array[int], "three seats")
	equal(c.humans(), [0, 1] as Array[int], "two people")


func test_two_car_match_plays_through() -> void:
	var c := GameConfig.new()
	c.devices = [-99, -98, -99, -98]
	c.points_target = 4
	var r := Modes.create_runner(c)
	await _open(r, c)
	var got := []
	r.finished.connect(func(x: Dictionary) -> void: got.append(x))
	r.start_match()
	var t := await _run(420.0, func() -> bool: return not got.is_empty())
	check(t > 0.0, "the match ends")
	if t > 0.0:
		check(got[0].winner in [0, 2], "a seated player wins")
		equal(got[0].points[1] + got[0].points[3], 0, "empty seats score nothing")
		check(r.rules.charges[0] + r.rules.charges[1] + r.rules.charges[2] > 0, "charges were planted")
	await drop_match(r)


# Cup


func test_cup_table() -> void:
	var c := GameConfig.new()
	c.match_seed = 5
	var cup := Cup.new([&"old_town", &"spillway", &"old_town", &"spillway"], c)
	equal(cup.next_config().map_id, &"old_town", "first map")
	cup.record({"winner": 2, "points": PackedInt32Array([4, 6, 9, 4])})
	equal(cup.table, PackedInt32Array([2, 3, 5, 2]), "level players share the better place")
	equal(cup.next_config().map_id, &"spillway", "second map")
	check(cup.next_config().match_seed != 5, "each match has its own seed")
	cup.record({"winner": 1, "points": PackedInt32Array([1, 8, 7, 2])})
	cup.record({"winner": 0, "points": PackedInt32Array([8, 2, 1, 7])})
	check(not cup.is_over(), "three played")
	cup.record({"winner": 3, "points": PackedInt32Array([1, 7, 2, 8])})
	check(cup.is_over(), "four played")
	equal(cup.table, PackedInt32Array([7, 13, 10, 12]), "final table")
	equal(cup.standings(), [1, 3, 2, 0] as Array[int], "order")
	equal(cup.champions(), [1] as Array[int], "one champion")


func test_cup_ties() -> void:
	var cup := Cup.new([&"a", &"b", &"c", &"d"], GameConfig.new())
	for w: int in [0, 1, 0, 1]:
		var points := PackedInt32Array([6, 6, 0, 0])
		points[w] = 8
		cup.record({"winner": w, "points": points})
	equal(cup.champions(), [0, 1] as Array[int], "level on everything is a shared cup")
	equal(Cup.draw_maps(3).size(), 4, "a cup can be drawn from any number of maps")


# Practice


func test_practice() -> void:
	var c := _config(&"practice")
	c.start_mask = 1
	var r: PracticeRunner = Modes.create_runner(c)
	await _open(r, c)
	r.start_match()
	equal(r.map.mask(), 1, "starts with A down")
	check(not r.shows_scores() and not r.line.active, "no scores and no red line")
	var t := await _run(75.0, func() -> bool: return r.best.has(1))
	check(t > 0.0, "a lap is timed")
	r.toggle_piece(0)
	equal(r.map.mask(), 0, "A stands again")
	r.toggle_piece(1)
	t = await _run(12.0, func() -> bool: return r.map.mask() == 2)
	check(t > 3.0, "B falls after its warning")
	r.cars[0].set_meta(&"crushed", true)
	await _run(1.0, func() -> bool: return r.cars[0].out)
	check(r.cars[0].out, "a crushed car is out")
	t = await _run(5.0, func() -> bool: return not r.cars[0].out)
	check(t > 0.0 and r.cars[0].visible and not r.cars[0].freeze, "and comes back")
	await drop_match(r)


# Solo jobs


func _play_job(job: SoloJob, seconds: float) -> Array:
	var r := JobRunner.new()
	r.job = job
	var c := _config(&"job")
	await _open(r, c)
	var got := []
	r.finished.connect(func(x: Dictionary) -> void: got.append(x))
	r.start_match()
	await _run(seconds, func() -> bool: return not got.is_empty())
	for i in 30:
		await get_tree().physics_frame
	await drop_match(r)
	return got


func test_job_medal_is_saved() -> void:
	_use_test_save()
	var got := await _play_job(DashJob.new(), 60.0)
	equal(got.size(), 1, "finished once")
	if got.size() == 1:
		equal(got[0].medal, 3, "gold for a quick dash")
		equal(Saves.medal(&"old_town"), 3, "medal saved")
		check(got[0].improved and got[0].unlocked.has(&"primer"), "says what it unlocked")
		check(absf(got[0].best - got[0].score) < 0.01, "best is this run")
	_restore_save()


func test_job_counts_and_failure() -> void:
	_use_test_save()
	var got := await _play_job(CountJob.new(), 60.0)
	equal(got[0].score, 3.0, "all three counted")
	equal(got[0].medal, 3, "gold")
	var slow := CountJob.new()
	slow.time_limit = 3.0
	slow.steps_total = 9
	got = await _play_job(slow, 30.0)
	check(got[0].done and got[0].medal < 3, "time up keeps what was done")
	var chased := DashJob.new()
	chased.metres = 9999.0
	chased.chase_s = -10.0
	chased.chase_pace = 60.0
	got = await _play_job(chased, 30.0)
	equal([got[0].done, got[0].medal, got[0].lines[0]], [false, 0, "Caught"], "caught from behind")
	equal(Saves.medal(&"old_town"), 3, "a failure takes nothing away")
	_restore_save()


func test_job_facts() -> void:
	var j := CountJob.new()
	equal([j.medal_for(0), j.medal_for(1), j.medal_for(3)], [0, 1, 3], "more is better")
	var d := DashJob.new()
	equal([d.medal_for(41), d.medal_for(30), d.medal_for(1)], [0, 2, 3], "less is better")
	check(d.problems().is_empty() and j.problems().is_empty(), "sound facts")
	d.targets = [10.0, 20.0, 30.0]
	check(not d.problems().is_empty(), "medals in the wrong order are caught")
	for id in Jobs.all():
		equal(Jobs.for_map(id).problems(), PackedStringArray(), "%s job" % id)


# Looks


func test_looks_unlock_with_medals() -> void:
	check(Looks.is_paint_unlocked(&"plain", 0) and Looks.is_armour_unlocked(&"plain", 0), "plain is free")
	check(not Looks.is_paint_unlocked(&"stripes", 7) and Looks.is_paint_unlocked(&"stripes", 8), "at 8")
	equal(Looks.unlocked_between(23, 24), [&"brass"] as Array[StringName], "the last medal opens something")
	for list: Array in [Looks.paints(), Looks.armours()]:
		for i in range(1, list.size()):
			check(list[i].medals > list[i - 1].medals and list[i].medals <= 24, "%s in reach" % list[i].id)
	for car_id in CarSpec.ids():
		var v := CarVisual.create(CarSpec.get_spec(car_id), Color.RED)
		Looks.apply(v, {"paint": "stripes", "armour": "brass"})
		var steel: ShaderMaterial = (v as CarModel).materials["steel_raw"]
		equal(steel.get_shader_parameter(&"tint"), Color("a87b2e"), "%s wears brass" % car_id)
		Looks.apply(v, {"paint": "no such paint"})
		equal(steel.get_shader_parameter(&"tint"), Color(CarModel.LOOKS["steel_raw"][0]), "and can go back")
		v.free()


# Tutorial


func test_tutorial_teaches_everything() -> void:
	_use_test_save()
	var c := _config(&"tutorial", HumanDriver.DEVICE_KEYBOARD)
	var r: TutorialRunner = Modes.create_runner(c)
	await _open(r, c)
	var pupil := Pupil.new(r.cars[0], r.map, 1, 4)
	pupil.lesson = r
	r.drivers[0] = pupil
	var got := []
	r.finished.connect(func(x: Dictionary) -> void: got.append(x))
	r.start_match()
	var spent := {}
	var pushed := false
	var ticks := 0
	while got.is_empty() and ticks < 60 * 240:
		await get_tree().physics_frame
		ticks += 1
		if r.step_id() != &"":
			spent[r.step_id()] = snappedf(r.step_time, 0.1)
		if r.step_id() == &"plant" and not pushed and r.step_time > 1.5:
			pushed = true
			r.cars[0].input.fire = true
	print("    %.0f s in all, %s" % [ticks / 60.0, spent])
	check(not got.is_empty(), "it ends")
	equal(spent.size(), TutorialRunner.STEPS.size(), "every step was shown")
	for row: Array in TutorialRunner.STEPS:
		if row[0] in [&"drive", &"drift", &"shoot", &"out", &"plant", &"fall", &"wreckage"]:
			check(spent.get(row[0], 99.0) < row[2] - 0.5, "%s was done, not timed out" % row[0])
	check(ticks / 60.0 > 60.0 and ticks / 60.0 < 150.0, "about two minutes")
	equal(r.map.mask(), 1, "the piece they chose is down")
	equal(Saves.progress("tutorial_done", false), true, "remembered")
	await drop_match(r)
	_restore_save()


func test_tutorial_never_traps_anyone() -> void:
	_use_test_save()
	var c := _config(&"tutorial", HumanDriver.DEVICE_KEYBOARD)
	var r: TutorialRunner = Modes.create_runner(c)
	await _open(r, c)
	var got := []
	r.finished.connect(func(x: Dictionary) -> void: got.append(x))
	r.start_match()
	var t := await _run(300.0, func() -> bool: return not got.is_empty())
	print("    %.0f s with nobody at the wheel" % t)
	check(t > 0.0, "it ends even if nothing is pressed")
	await drop_match(r)
	_restore_save()
