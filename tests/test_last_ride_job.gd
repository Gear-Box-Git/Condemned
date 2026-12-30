extends TestSuite
## Plays Last Ride's solo job: a clean lap wins, dawdling does not.

const SAVE := "user://test_last_ride_job_save.json"


class Parked:
	extends BotDriver

	func poll(into: CarInput, _rivals: Array[Car], _dt: float) -> void:
		into.clear()


func _play(car_id: String, skill: int, seed_value: int, parked := false) -> Dictionary:
	var c := GameConfig.new()
	c.mode = &"job"
	c.map_id = &"last_ride"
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
	var closest := INF
	var furthest := 0.0
	var ticks := 0
	var downs := {}
	var here := {}
	while got.is_empty() and ticks < 60 * 60:
		await get_tree().physics_frame
		ticks += 1
		if r.phase == MatchRunner.Phase.RACING and r.job.state == SoloJob.State.RUNNING:
			for i: int in [1, 2]:
				if not downs.has(i) and r.map.pieces[i].state == DemolitionPiece.State.DOWN:
					downs[i] = snappedf(r.job.elapsed, 0.1)
				var race: float = [0.0, Coaster.FROM_S, 200.0][i] - r.map.start_s + r.map.routes.main.length
				if not here.has(i) and r.cars[0].race_s >= race:
					here[i] = snappedf(r.job.elapsed, 0.1)
			closest = minf(closest, r.job.chase_gap())
			furthest = maxf(furthest, r.job.chase_gap())
	check(got.size() == 1, "it ends")
	var out: Dictionary = got[0] if got.size() == 1 else {"done": false, "medal": 0, "lines": []}
	out.mask = r.map.mask()
	print(
		(
			"    %s skill %d: %s, wheel %.0f to %.0f m behind, resets %d"
			% [car_id, skill, out.lines, closest, furthest, r.stats.resets]
		)
	)
	for i: int in here:
		check(
			downs.get(i, INF) < here[i], "piece %d down at %.1f, car there at %.1f" % [i, downs.get(i, INF), here[i]]
		)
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
			check(got.done, "%s at skill %d gets round" % [id, skill])
			equal(got.mask, 6, "the coaster and the carousel are down, the wheel piece is not")
	var lazy := await _play("muscle", 0, 1, true)
	check(not lazy.done, "standing still loses")
	equal(lazy.lines[0], "Flattened", "and says why")
	Saves.path = real
	Saves.load_file()
