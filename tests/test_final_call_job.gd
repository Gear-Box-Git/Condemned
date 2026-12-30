extends TestSuite
## Plays Final Call's solo job with a bot that chases the plane.

const SAVE := "user://test_fc_job_save.json"


## Drives the lap like any bot, then lines up with the ramp when it is close.
class Chaser:
	extends BotDriver
	var plane: CargoPlane

	func poll(into: CarInput, rivals: Array[Car], dt: float) -> void:
		super(into, rivals, dt)
		var gap := plane.race_at(plane.time) - car.race_s
		if gap > 30.0 or gap < -5.0:
			return
		var to := car.global_transform.affine_inverse() * plane.mouth()
		into.steer = clampf(atan2(to.x, -to.z + 2.0) * 2.5, -1.0, 1.0)
		into.throttle = 1.0
		into.brake = 0.0
		into.handbrake = false


func _use_test_save(on: bool, real: String) -> void:
	for ext: String in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(SAVE + ext)
	Saves.path = SAVE if on else real
	Saves.load_file()


func _play(seed_value: int, car_id: StringName, chase: bool) -> Dictionary:
	var c := GameConfig.new()
	c.mode = &"job"
	c.map_id = &"final_call"
	c.match_seed = seed_value
	c.cars[0] = car_id
	c.devices = [-99, -98, -98, -98]
	var r: JobRunner = Modes.create_runner(c)
	add_child(r)
	r.setup(c)
	await get_tree().physics_frame
	await get_tree().physics_frame
	r.start_match()
	if chase:
		var d := Chaser.new(r.cars[0], r.map, 2, seed_value)
		d.plane = r.job.get(&"plane")
		r.drivers[0] = d
	var got := []
	r.finished.connect(func(x: Dictionary) -> void: got.append(x))
	var ticks := 0
	while got.is_empty() and ticks < 60 * 100:
		await get_tree().physics_frame
		ticks += 1
	check(got.size() == 1, "it ends")
	print("    %s seed %d: %s, resets %d, damage %.2f, %s" % [
		car_id, seed_value, got[0].lines, r.stats.resets, r.cars[0].damage.total, r.stats.causes
	])
	await drop_match(r)
	return got[0]


func test_every_car_can_catch_the_plane() -> void:
	var real: String = Saves.path
	_use_test_save(true, real)
	for id in CarSpec.ids():
		var got := await _play(1, id, true)
		check(got.done, "a bot in the %s catches it" % id)
	_use_test_save(false, real)


func test_the_plane_leaves_without_a_parked_car() -> void:
	var real: String = Saves.path
	_use_test_save(true, real)
	var got := await _play(1, &"pickup", false)
	check(not got.done and got.medal == 0, "no medal for standing still")
	_use_test_save(false, real)


func test_the_plane_keeps_to_open_ground_and_takes_off() -> void:
	var m := await make_match(1, 1, 1, &"final_call")
	m.map.set_mask(7)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var plane := CargoPlane.new()
	m.world.add_child(plane)
	plane.setup(m.map, m.map.start_s, 77.0)
	plane.collision_layer = 0
	var space := m.get_world_3d().direct_space_state
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.8, 1.6, 11.0)
	var before := plane.frame_at(0.0)
	for i in range(1, 79 * 5):
		var t := i * 0.2
		var at := plane.frame_at(t)
		check(before.origin.distance_to(at.origin) < 13.0, "jumps at %.1f" % t)
		check(before.basis.z.dot(at.basis.z) > 0.94, "snaps round at %.1f" % t)
		before = at
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = shape
		q.transform = at * Transform3D(Basis(), Vector3(0, 1.9, 0))
		q.collision_mask = Car.LAYER_SCENERY
		var spot := m.map.routes.main.project(at.origin)
		check(space.intersect_shape(q).is_empty(), "hits wreckage at %.1f, s=%.0f lat=%.1f" % [t, spot.x, spot.y])
	var off := plane.frame_at(77.0).origin
	check(FinalCall.on_runway(off) and absf(off.x) < FinalCall.RUNWAY_LONG, "leaves the ground off the runway")
	check(plane.frame_at(79.0).origin.y > 5.0, "still on the ground after take-off")
	await drop_match(m)
