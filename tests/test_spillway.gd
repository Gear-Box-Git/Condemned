extends TestSuite
## What only Spillway has: a jump over the burst bay, rafts on the flood, and deep water.

const ID := &"spillway"


func _drive(m: MatchRunner, s: float, speed: float, seconds: float, lateral := 0.0) -> Car:
	var car := m.cars[0]
	car.start_fresh(m.map.road_transform(s, lateral))
	car.place(m.map.road_transform(s, lateral), speed)
	car.controls_locked = false
	car.spot = m.map.routes.locate(car.global_position, s, m.map.mask())
	for i in int(seconds * 60.0):
		car.input.throttle = 1.0
		car.input.steer = clampf(-(car.spot.lateral - lateral) * 0.12 - car.side_speed * 0.05, -0.4, 0.4)
		await get_tree().physics_frame
		car.spot = m.map.routes.locate(car.global_position, car.spot.s, m.map.mask())
	return car


func test_every_car_clears_the_jump() -> void:
	for spec: StringName in CarSpec.ids():
		var config := GameConfig.new()
		config.map_id = ID
		config.cars[0] = spec
		config.devices.fill(GameConfig.DEVICE_BOT)
		var m := MatchRunner.new()
		add_child(m)
		m.setup(config)
		m.set_physics_process(false)
		m.map.set_mask(1)
		await get_tree().physics_frame
		await get_tree().physics_frame
		# As slow as after a reset at the start of the run-up, and as fast as they go.
		for speed: float in [21.0, 32.0]:
			var car := await _drive(m, 38.0, speed, 2.2)
			var what := "%s at %.0f m/s: s=%.0f y=%.1f" % [spec, speed, car.spot.s, car.global_position.y]
			check(car.spot.s > 72.0 and car.global_position.y > 11.0, what)
			check(car.damage.total < 0.08, "%s lands hurt %.2f" % [what, car.damage.total])
		await drop_match(m)


func test_rafts_carry_a_slow_car_across() -> void:
	var m := await make_match(1, 1, 1, ID)
	m.set_physics_process(false)
	for lateral: float in [-1.6, 0.0, 1.6]:
		var car := await _drive(m, 214.0, 8.0, 5.2, lateral)
		check(car.spot.s > 296.0, "lane %.1f got to %.0f" % [lateral, car.spot.s])
		check(car.global_position.y > -0.5, "lane %.1f is at %.1f" % [lateral, car.global_position.y])
	await drop_match(m)


func test_off_the_rafts_a_car_is_out_and_before_the_flood_it_is_not() -> void:
	var m := await make_match(1, 0, 1, ID)
	m.set_physics_process(false)
	for mask: int in [0, 1]:
		m.map.set_mask(mask)
		await get_tree().physics_frame
		var car := m.cars[0]
		car.start_fresh(m.map.road_transform(247.0, 0.0))
		car.place(Transform3D(Basis(), m.map.routes.main.point(247.0, -12.0) + Vector3.UP * 0.5))
		for i in 120:
			await get_tree().physics_frame
		var sunk := car.global_position.y < m.map.kill_y
		check(sunk == (mask == 1), "mask %d: beside the low road y is %.1f" % [mask, car.global_position.y])
	await drop_match(m)


func test_a_reset_never_leaves_a_car_short_of_the_jump() -> void:
	var m := await make_match(1, 1, 1, ID)
	m.set_physics_process(false)
	for s: float in [30.0, 44.0, 52.0, 58.0]:
		var car := m.cars[0]
		car.start_fresh(m.map.road_transform(20.0, 0.0))
		car.spot.s = s
		m.reset_car(car)
		check(car.global_position.x > 5.0, "reset at %.0f puts it at x=%.1f" % [s, car.global_position.x])
	await drop_match(m)


func test_drops_land_on_the_road() -> void:
	var m := await make_match(1, 1, 1, ID)
	for d in m.map.small_drops:
		var at := d.place()
		var on := m.map.routes.locate(at, m.map.routes.main.project(at).x, 1)
		var road := m.map.road_transform(on.s, on.lateral, 0.0).origin.y
		check(on.off_road == 0.0, "%s is on the road" % d.title)
		check(absf(at.y - road) < 0.5, "%s lands %.1f m off" % [d.title, at.y - road])
	await drop_match(m)
