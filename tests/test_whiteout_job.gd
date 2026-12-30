extends TestSuite
## Plays Whiteout's solo job: steady driving wins at any skill, dawdling does not.

const SAVE := "user://test_whiteout_job_save.json"


class Parked:
	extends BotDriver

	func poll(into: CarInput, _rivals: Array[Car], _dt: float) -> void:
		into.clear()


func _play(car_id: String, skill: int, seed_value: int, parked := false) -> Dictionary:
	var c := GameConfig.new()
	c.mode = &"job"
	c.map_id = &"whiteout"
	c.match_seed = seed_value
	c.devices = [-99, -98, -98, -98]
	c.cars[0] = car_id
	var r: JobRunner = Modes.create_runner(c)
	add_child(r)
	r.setup(c)
	await get_tree().physics_frame
	await get_tree().physics_frame
	r.start_match()
	r.drivers[0] = (
		Parked.new(r.cars[0], r.map, 0, 1) if parked else BotDriver.new(r.cars[0], r.map, skill, seed_value)
	)
	var got := []
	r.finished.connect(func(x: Dictionary) -> void: got.append(x))
	var closest := [INF, INF, INF, INF]
	var ends := []
	var ticks := 0
	while got.is_empty() and ticks < 60 * 180:
		await get_tree().physics_frame
		ticks += 1
		if r.phase == MatchRunner.Phase.RACING and r.job.state == SoloJob.State.RUNNING:
			var run: int = r.job.steps_done
			closest[run] = minf(closest[run], r.job.chase_gap())
			if ends.size() < run:
				ends.append(int(r.job.elapsed))
	check(got.size() == 1, "it ends")
	var out: Dictionary = got[0] if got.size() == 1 else {"done": false, "medal": 0, "lines": []}
	out.mask = r.map.mask()
	print("    %s skill %d: %s, snow no nearer than %s, runs end %s, resets %d" % [
		car_id, skill, out.lines, closest.slice(0, 3).map(func(x: float) -> int: return int(minf(x, 999.0))),
		ends, r.stats.resets
	])
	await drop_match(r)
	return out


func test_every_car_can_do_it() -> void:
	var real: String = Saves.path
	for ext: String in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(SAVE + ext)
	Saves.path = SAVE
	Saves.load_file()
	for id in CarSpec.ids():
		for skill in 3:
			var got := await _play(id, skill, 1 + skill)
			check(got.done, "%s at skill %d gets down three times" % [id, skill])
			equal(got.mask, 6, "the pond and the cable car are down, the road's own slide is not")
	var lazy := await _play("muscle", 0, 1, true)
	check(not lazy.done, "standing still loses")
	Saves.path = real
	Saves.load_file()
