extends TestSuite
## Plays Spillway's solo job: every car can outrun the waves, dawdling loses.

const SAVE := "user://test_spillway_job_save.json"


class Parked:
	extends BotDriver

	func poll(into: CarInput, _rivals: Array[Car], _dt: float) -> void:
		into.clear()


func _play(car_id: String, skill: int, seed_value: int, parked := false) -> Dictionary:
	var c := GameConfig.new()
	c.mode = &"job"
	c.map_id = &"spillway"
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
	var lap := r.map.routes.main.length
	# Where each piece first matters, as a race distance: the gate, the pylon, the hall.
	var needed: Array[float] = [
		lap * 2.0 + DamGate.NEAR.x - r.map.start_s, 300.0 - r.map.start_s, lap + 115.0 - r.map.start_s
	]
	var down := {}
	var here := {}
	var closest := [INF, INF, INF]
	var ticks := 0
	while got.is_empty() and ticks < 60 * 150:
		await get_tree().physics_frame
		ticks += 1
		if r.phase != MatchRunner.Phase.RACING or r.job.state != SoloJob.State.RUNNING:
			continue
		if r.job.chase_s > -INF:
			closest[r.job.steps_done] = minf(closest[r.job.steps_done], r.job.chase_gap())
		for i in 3:
			if not down.has(i) and r.map.pieces[i].state == DemolitionPiece.State.DOWN:
				down[i] = r.job.elapsed
			if not here.has(i) and r.cars[0].race_s >= needed[i]:
				here[i] = r.job.elapsed
	check(got.size() == 1, "it ends")
	var out: Dictionary = got[0] if got.size() == 1 else {"done": false, "medal": 0, "lines": [""]}
	var gaps := closest.map(func(x: float) -> int: return int(minf(x, 999)))
	print("    %s skill %d: %s, water %s m behind, resets %d" % [car_id, skill, out.lines, gaps, r.stats.resets])
	for i: int in here:
		check(down.get(i, INF) < here[i], "piece %d down at %.1f, car there at %.1f" % [i, down.get(i, INF), here[i]])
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
			check(got.done, "%s at skill %d outruns all three" % [id, skill])
	var lazy := await _play("muscle", 0, 1, true)
	check(not lazy.done, "standing still loses")
	equal(lazy.lines[0], "Swept away", "and says why")
	Saves.path = real
	Saves.load_file()
