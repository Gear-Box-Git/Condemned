extends TestSuite
## Plays Top Deck's solo job with a bot that shoves what the job marks.

const SAVE := "user://test_top_deck_job_save.json"


## Follows the road to the next parked car, gets on the inside of it, and shoves it out.
class Shover:
	extends BotDriver
	var job: SoloJob
	var _back := 0.0

	func poll(into: CarInput, rivals: Array[Car], dt: float) -> void:
		super(into, rivals, dt)
		var line := map.routes.main
		var goal: ParkedCar = null
		var out := Vector3.ZERO
		var gap := INF
		var parked: Array = job.get(&"parked")
		for i in parked.size():
			var p: ParkedCar = parked[i]
			var d := fposmod(line.project(p.global_position).x - car.spot.s + 24.0, line.length) - 24.0
			if not p.is_gone and d < gap:
				gap = d
				goal = p
				# Toward a point a little beyond the gap, so one stuck in a corner is brought back.
				var exit: Vector2 = job.LEFT_BEHIND[i][4]
				out = Vector3(exit.x, 0.0, exit.y) * 1.06 - p.global_position
				out.y = 0.0
				out = out.normalized()
		_back -= dt
		var me := car.global_position
		# Never follow one over: stop short of the edge and back away.
		var room := minf(
			minf(me.x - TopDeck.ROOF.position.x, TopDeck.ROOF.end.x - me.x),
			minf(me.z - TopDeck.ROOF.position.y, TopDeck.ROOF.end.y - me.z)
		)
		if room < 2.6 and _back <= 0.0:
			_back = 1.3
		var aim := Vector3.INF
		if goal and gap < 30.0:
			aim = goal.global_position
			var from := aim - me
			from.y = 0.0
			if from.normalized().dot(out) < 0.6:
				aim -= out * 9.0
				if from.dot(out) < 2.0:
					# On the wrong side of it: go round, not through.
					var side := out.cross(Vector3.UP)
					aim += side * (5.0 if from.dot(side) < 0.0 else -5.0)
				if me.distance_to(aim) < 3.0:
					aim = goal.global_position
		if aim == Vector3.INF and _back <= 0.0:
			return
		var to := car.global_transform.affine_inverse() * (aim if aim != Vector3.INF else me)
		var angle := atan2(to.x, -to.z)
		if _back <= 0.0 and car.forward_speed < 1.5 and absf(angle) > 1.2:
			_back = 1.2
		into.handbrake = false
		var fast := 9.0 if absf(angle) < 0.5 else 6.0
		into.throttle = 1.0 if _back <= 0.0 and car.forward_speed < fast else 0.0
		into.brake = 1.0 if _back > 0.0 or car.forward_speed > fast + 3.0 else 0.0
		into.steer = clampf(angle * 2.5, -1.0, 1.0) * (-1.0 if car.forward_speed < -0.5 else 1.0)


var _real := ""


func _start(car_id: StringName) -> JobRunner:
	_real = Saves.path
	for ext: String in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(SAVE + ext)
	Saves.path = SAVE
	Saves.load_file()
	var c := GameConfig.new()
	c.map_id = &"top_deck"
	c.mode = &"job"
	c.cars[0] = car_id
	c.devices = [-99, -98, -98, -98]
	var r: JobRunner = Modes.create_runner(c)
	add_child(r)
	r.setup(c)
	await get_tree().physics_frame
	await get_tree().physics_frame
	r.start_match()
	return r


func _stop(r: JobRunner) -> void:
	await drop_match(r)
	Saves.path = _real
	Saves.load_file()


func _clear_with(car_id: StringName) -> void:
	var r := await _start(car_id)
	equal(r.job.marks().size(), 3, "the next three are marked")
	var w := Shover.new(r.cars[0], r.map, 2, 1)
	w.job = r.job
	r.drivers[0] = w
	var got := []
	r.finished.connect(func(x: Dictionary) -> void: got.append(x))
	var ticks := 0
	while got.is_empty() and ticks < 60 * 200:
		await get_tree().physics_frame
		ticks += 1
	check(got.size() == 1, "it ends")
	if got.size() == 1:
		print("    %s: %s, resets %d" % [car_id, got[0].lines, r.stats.resets])
		check(got[0].done, "%s: a bot can clear the roof" % car_id)
	await _stop(r)


func test_muscle_can_do_it() -> void:
	await _clear_with(&"muscle")


func test_pickup_can_do_it() -> void:
	await _clear_with(&"pickup")


func test_buggy_can_do_it() -> void:
	await _clear_with(&"buggy")


func test_going_over_is_forgiven() -> void:
	var r := await _start(&"muscle")
	for i in 60 * 4:
		await get_tree().physics_frame
	var c: Car = r.cars[0]
	c.place(Transform3D(Basis(), Vector3(-6.0, 0.5, 46.5)))
	var fell := false
	for i in 60 * 6:
		await get_tree().physics_frame
		fell = fell or c.out
	check(fell, "past the edge is off the roof")
	check(not c.out and c.global_position.y > -1.0, "and back on the road a moment later")
	equal(r.job.state, SoloJob.State.RUNNING, "with the job still on")
	await _stop(r)


func test_one_on_the_brink_goes() -> void:
	var r := await _start(&"muscle")
	var p: ParkedCar = r.job.parked[0]
	var walled: ParkedCar = r.job.parked[1]
	p.global_position = Vector3(-6.0, 0.05, TopDeck.ROOF.end.y - 1.0)
	walled.global_position = Vector3(16.0, 0.05, TopDeck.ROOF.end.y - 1.5)
	for i in 60 * 7:
		await get_tree().physics_frame
	check(p.is_gone, "a car on the brink of a gap tips out")
	check(not walled.is_gone, "one against the wall stays")
	equal(r.job.steps_done, 1, "one counted")
	await _stop(r)
