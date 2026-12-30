extends TestSuite
## Plays Blast Pit's solo job with a bot that brakes for the rings.

const SAVE := "user://test_pit_job_save.json"


## Drives the lap as usual, but slows down for whatever the job marks.
class Carrier:
	extends BotDriver
	var job: SoloJob
	var careful := true

	func poll(into: CarInput, rivals: Array[Car], dt: float) -> void:
		super(into, rivals, dt)
		if not careful:
			return
		var on := map.routes.main.project(job.marks()[0])
		var gap := map.routes.main.delta(car.spot.s, on.x)
		if car.spot.branch >= 0 or gap < -1.0 or gap > 45.0:
			return
		var pace := sqrt(49.0 + 2.0 * 8.0 * maxf(gap - 4.0, 0.0))
		into.handbrake = false
		into.throttle = 1.0 if car.forward_speed < pace - 1.0 else 0.0
		into.brake = clampf((car.forward_speed - pace) * 0.6, 0.0, 1.0)


func _play(car_id: StringName, seed_value: int) -> JobRunner:
	var c := GameConfig.new()
	c.mode = &"job"
	c.map_id = &"blast_pit"
	c.match_seed = seed_value
	c.cars[0] = car_id
	c.devices = [-99, -98, -98, -98]
	var r: JobRunner = Modes.create_runner(c)
	add_child(r)
	r.setup(c)
	await get_tree().physics_frame
	await get_tree().physics_frame
	r.start_match()
	return r


func _save_aside() -> String:
	var real: String = Saves.path
	for ext: String in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(SAVE + ext)
	Saves.path = SAVE
	Saves.load_file()
	return real


func test_job_can_be_done() -> void:
	var real := _save_aside()
	for i in 3:
		var id: StringName = [&"muscle", &"pickup", &"buggy"][i]
		var r: JobRunner = await _play(id, i + 1)
		equal(r.job.problems().size(), 0, "the job's facts hold")
		var bot := Carrier.new(r.cars[0], r.map, 1 + i % 2, i + 1)
		bot.job = r.job
		r.drivers[0] = bot
		var got := []
		r.finished.connect(func(x: Dictionary) -> void: got.append(x))
		var ticks := 0
		while got.is_empty() and ticks < 60 * 140:
			await get_tree().physics_frame
			ticks += 1
		check(got.size() == 1 and got[0].done, "%s delivers both loads" % id)
		print("    %s: %s, resets %d, at %d, %.1f s" % [
			id, got[0].lines if got else ["no end"], r.stats.resets, r.cars[0].spot.s, r.job.elapsed
		])
		equal(r.map.mask(), 7, "everything is down by the second run")
		await drop_match(r)
	Saves.path = real
	Saves.load_file()


func test_scree_is_safe_with_a_load() -> void:
	var real := _save_aside()
	for id: StringName in [&"muscle", &"pickup", &"buggy"]:
		var r: JobRunner = await _play(id, 1)
		while r.phase != MatchRunner.Phase.RACING:
			await get_tree().physics_frame
		r.set_mask(1)
		var c := r.cars[0]
		var way: RouteMap.Branch = r.map.routes.branches[0]
		c.place(r.map.road_transform(way.s_from - 12.0, 2.0), 12.0)
		c.spot = r.map.routes.locate(c.global_position, way.s_from - 12.0, 1)
		var bot := Carrier.new(c, r.map, 1, 1)
		bot.careful = false
		r.drivers[0] = bot
		var took := false
		for tick in 60 * 9:
			await get_tree().physics_frame
			if not took and c.spot.branch < 0:
				bot._branch = 0
			took = took or c.spot.branch == 0
		check(took, "%s goes down the scree" % id)
		equal(r.job.state, SoloJob.State.RUNNING, "%s keeps its load on the scree" % id)
		await drop_match(r)
	Saves.path = real
	Saves.load_file()


func test_hard_knocks_end_it() -> void:
	var real := _save_aside()
	for id: StringName in [&"muscle", &"pickup", &"buggy"]:
		var r: JobRunner = await _play(id, 1)
		while r.phase != MatchRunner.Phase.RACING:
			await get_tree().physics_frame
		r.job._on_hit(5.0 / Car.SCRAPE_SPEED)
		equal(r.job.state, SoloJob.State.RUNNING, "a firm knock is survived")
		# Straight over the edge to the floor, ten metres down.
		r.cars[0].place(Transform3D(Basis(), r.map.routes.main.point(70.0, 14.0) + Vector3.UP * 0.5))
		for i in 150:
			await get_tree().physics_frame
		equal(r.job.why, "Blown up", "jumping off the ledge sets the load off")
		await drop_match(r)
	Saves.path = real
	Saves.load_file()
