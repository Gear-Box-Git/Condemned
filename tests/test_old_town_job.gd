extends TestSuite
## Plays Old Town's solo job with a bot that rams what the job marks.

const SAVE := "user://test_job_save.json"


## Lines up with the next marked house, rams it, backs off and goes again.
class Wrecker:
	extends BotDriver
	var job: SoloJob
	var _back := 0.0

	func poll(into: CarInput, rivals: Array[Car], dt: float) -> void:
		super(into, rivals, dt)
		var line := map.routes.main
		var goal: CondemnedHouse = null
		var gap := INF
		for h: CondemnedHouse in job.get(&"houses"):
			var on := line.project(h.front())
			var d := fposmod(on.x - car.spot.s + 14.0, line.length) - 14.0
			if not h.is_down and d < gap:
				gap = d
				goal = h
		if goal == null or gap > 34.0:
			_back = 0.0
			return
		var to := car.global_transform.affine_inverse() * goal.front()
		var angle := atan2(to.x, -to.z)
		_back -= dt
		if _back <= 0.0 and car.forward_speed < 2.0 and (absf(angle) > 1.1 or to.length() < 5.0):
			_back = 1.1
		into.handbrake = false
		into.throttle = 0.0 if _back > 0.0 else 1.0
		into.brake = 1.0 if _back > 0.0 else 0.0
		into.steer = clampf(angle * 2.5, -1.0, 1.0) * (-1.0 if _back > 0.0 else 1.0)


func test_job_can_be_done() -> void:
	var real: String = Saves.path
	for ext: String in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(SAVE + ext)
	Saves.path = SAVE
	Saves.load_file()
	for seed_value: int in [1, 3]:
		var c := GameConfig.new()
		c.mode = &"job"
		c.match_seed = seed_value
		c.devices = [-99, -98, -98, -98]
		var r: JobRunner = Modes.create_runner(c)
		add_child(r)
		r.setup(c)
		await get_tree().physics_frame
		await get_tree().physics_frame
		r.start_match()
		equal(r.job.marks().size(), 5, "five houses marked")
		var w := Wrecker.new(r.cars[0], r.map, 2, seed_value)
		w.job = r.job
		r.drivers[0] = w
		var got := []
		r.finished.connect(func(x: Dictionary) -> void: got.append(x))
		var ticks := 0
		var falls := []
		var had := 0
		while got.is_empty() and ticks < 60 * 200:
			await get_tree().physics_frame
			ticks += 1
			if r.job.steps_done != had:
				had = r.job.steps_done
				falls.append(int(r.job.elapsed))
		check(got.size() == 1, "it ends")
		print("    seed %d: %s, fell at %s, resets %d, %s" % [
			seed_value, got[0].lines, falls, r.stats.resets, r.stats.causes
		])
		check(got[0].done, "a bot can flatten all five")
		await drop_match(r)
	Saves.path = real
	Saves.load_file()
