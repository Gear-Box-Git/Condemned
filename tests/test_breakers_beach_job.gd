extends TestSuite
## Plays Breaker's Beach's solo job with a bot that steers for what the job marks.

const SAVE := "user://test_beach_job_save.json"


## Drives the lap, takes the way out it still has loot on, and leans over to each load.
class Thief:
	extends BotDriver
	var job: SoloJob

	func poll(into: CarInput, rivals: Array[Car], dt: float) -> void:
		var way := map.routes.branches[0]
		var on_way := 0
		var in_ship := 0
		for l: BeachLoot in job.get(&"loot"):
			var at := l.global_position
			if not l.is_taken:
				on_way += int(absf(way.line.project(at).y) < 4.5 and at.x > 10.0 and at.x < 95.0)
				in_ship += int(at.x > 20.0 and at.z < 2.0)
		way.appeal = 4.0 if on_way > 0 and (in_ship == 0 or job.elapsed > 20.0) else -4.0
		super(into, rivals, dt)
		var best := 24.0
		for l: BeachLoot in job.get(&"loot"):
			var to := car.global_transform.affine_inverse() * l.global_position
			var angle := atan2(to.x, -to.z)
			if not l.is_taken and to.length() < best and absf(angle) < 0.75 and absf(to.y) < 2.0:
				best = to.length()
				into.steer = clampf(angle * 2.4, -1.0, 1.0)


func test_job_can_be_done() -> void:
	var real: String = Saves.path
	for ext: String in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(SAVE + ext)
	Saves.path = SAVE
	Saves.load_file()
	var a := OS.get_cmdline_user_args()
	var seeds: Array = [1, 3] if a.size() < 2 else Array(a.slice(1)).map(func(x: String) -> int: return int(x))
	var won := 0
	for seed_value: int in seeds:
		var r := await _start(seed_value)
		equal(r.job.loot.size(), 10, "ten loads")
		equal(r.job.marks().size(), 3, "three marked at a time")
		var d := Thief.new(r.cars[0], r.map, 2, seed_value)
		d.job = r.job
		r.drivers[0] = d
		var got := []
		r.finished.connect(func(x: Dictionary) -> void: got.append(x))
		var ticks := 0
		while got.is_empty() and ticks < 60 * 140:
			await get_tree().physics_frame
			ticks += 1
		check(got.size() == 1, "it ends")
		print(
			(
				"    seed %d: %s, %d loads, left %s, resets %d, %s"
				% [
					seed_value,
					got[0].lines,
					r.job.steps_done,
					(
						r
						. job
						. loot
						. filter(func(l: BeachLoot) -> bool: return not l.is_taken)
						. map(func(l: BeachLoot) -> Vector2i: return Vector2i(l.position.x, l.position.z))
					),
					r.stats.resets,
					r.stats.causes
				]
			)
		)
		won += int(got[0].done)
		check(r.job.steps_done >= 8, "a bot reaches nearly every load")
		await drop_match(r)
	check(won > 0, "a bot can steal all ten")
	Saves.path = real
	Saves.load_file()


func test_tide_floods_the_hull_and_spares_the_road() -> void:
	var r := await _start(1)
	var tide: BeachTide = r.job.tide
	var wet := func() -> int:
		var n := 0
		for s in range(0, int(r.map.routes.main.length), 10):
			n += int(tide.level(r.map.routes.main.point(s).z) > 0.05)
		return n
	equal(wet.call(), 0, "dry at the start")
	tide.flow(1.0)
	check(tide.level(ShipHull.AT.z) > 0.4, "the hull is deep in water at the end")
	for s in range(240, 440, 10):
		check(tide.level(r.map.routes.main.point(s).z) < 0.0, "lower road dry at %d" % s)
	var c := r.cars[0]
	c.global_position = Vector3(0, 0.5, ShipHull.AT.z)
	tide.wade(c, 1.0 / 60.0)
	check(c.drag_factor > 0.2, "deep water slows a car")
	await drop_match(r)


func _start(seed_value: int) -> JobRunner:
	var c := GameConfig.new()
	c.mode = &"job"
	c.map_id = &"breakers_beach"
	c.match_seed = seed_value
	c.devices = [-99, -98, -98, -98]
	var r: JobRunner = Modes.create_runner(c)
	add_child(r)
	r.setup(c)
	await get_tree().physics_frame
	await get_tree().physics_frame
	r.start_match()
	return r
