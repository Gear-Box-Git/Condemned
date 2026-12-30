extends TestSuite
## The knocked-out get the launcher that rides with the camera.


func test_the_knocked_out_get_the_launcher() -> void:
	var m := await make_match(5)
	m.start_match()
	while m.phase != MatchRunner.Phase.RACING:
		await get_tree().physics_frame
	await _wait(2.0)
	equal(_gunners().size(), 0, "nobody is at it while all four race")
	m.config.devices[3] = HumanDriver.DEVICE_KEYBOARD
	m.drivers[3] = HumanDriver.new(HumanDriver.DEVICE_KEYBOARD)
	m.cars[3].damage.total = 2.0
	await _wait(0.1)
	check(m.cars[3].out and m.choices.has(3), "P4 is out and has a choice to make")
	equal(_gunners().size(), 0, "the choice comes first")
	m._choose(3, m.choices[3].options[0], false)
	await _wait(0.05)
	equal(_gunners().size(), 1, "then the launcher")
	var g: Gunner = _gunners()[0]
	equal(g.player, 3, "for the one who is out")

	# Aim at a car by hand, as a pad would.
	var mark: Car = m.live()[0]
	var fired := false
	var hits := [0]
	var count := func(w: StringName, what: StringName, _at: Vector3, _k: float) -> void:
		hits[0] += int(w == &"camera_rocket" and what == &"hit")
	Bus.weapon_moment.connect(count)
	m.drivers[3] = null
	for c in m.live():
		c.damage.reset()
	for i in 400:
		var rockets := _rockets(m)
		if rockets.is_empty() and fired:
			break
		if not rockets.is_empty() and not fired:
			fired = true
			var r: CameraRocket = rockets[0]
			check(r.from.distance_to(m.camera.global_position) < 6.0, "it leaves from the camera")
			check(r._ring != null, "the spot it is going to is marked")
			check(r.seconds > 1.0, "there is time to dodge, %.2f s" % r.seconds)
		var side := m.map.routes.main.project(mark.global_position, mark.spot.s).y
		var input := m.cars[3].input
		input.steer = clampf(side - g._lateral, -1.0, 1.0)
		var on := mark.race_s - g._pack_s - g._ahead
		input.throttle = clampf(on, 0.0, 1.0)
		input.brake = clampf(-on, 0.0, 1.0)
		input.fire = i > 100 and not fired and absf(on) < 1.0 and absf(side - g._lateral) < 1.0
		await get_tree().physics_frame
	check(fired, "it fires")
	print("    hits %d, damage %s" % [hits[0], m.cars.map(func(c: Car) -> float: return snappedf(c.damage.total, 0.01))])
	check(g.loaded < 0.9, "and has to be loaded again")
	Bus.weapon_moment.disconnect(count)

	m._end_round()
	await _wait(0.05)
	equal(_gunners().size(), 0, "a new round clears it")
	await drop_match(m)


func test_a_rocket_can_be_dodged() -> void:
	var m := await make_match(6)
	m.start_match()
	while m.phase != MatchRunner.Phase.RACING:
		await get_tree().physics_frame
	var near := m.cars[0]
	var clear := m.cars[1]
	var at := near.global_position + near.forward() * 1.0
	clear.place(m.map.road_transform(near.spot.s - 25.0, 0.0))
	for c in m.cars:
		c.controls_locked = true
		c.damage.reset()
		c.linear_velocity = Vector3.ZERO
	var r := CameraRocket.launch(m, 3, at)
	if r.on_road:
		await _wait(r.seconds - 0.1)
		equal(near.damage.total, 0.0, "nothing before it lands")
		await _wait(0.2)
		check(near.damage.total > 0.05 and near.damage.total < 0.3, "it hurts, not kills: %.2f" % near.damage.total)
		equal(clear.damage.total, 0.0, "off the ring is safe")
	else:
		check(false, "the grid is open to the sky")
	await drop_match(m)


func test_bots_use_it() -> void:
	var m := await make_match(7)
	var fired := [0]
	var count := func(w: StringName, what: StringName, _at: Vector3, _k: float) -> void:
		fired[0] += int(w == &"camera_rocket" and what == &"launch")
	Bus.weapon_moment.connect(count)
	m.start_match()
	while m.phase != MatchRunner.Phase.RACING:
		await get_tree().physics_frame
	await _wait(1.0)
	m.cars[2].damage.total = 2.0
	await _wait(9.0)
	check(fired[0] >= 1, "a bot that is out fires, %d times" % fired[0])
	Bus.weapon_moment.disconnect(count)
	await drop_match(m)


func test_copies_for_other_computers() -> void:
	var m := await make_match(8)
	var car := m.cars[1]
	for id: StringName in [&"thumper", &"girder", &"crash_cage"]:
		car.weapon = Weapon.create(id, car, m.world)
		await _wait(0.05)
		var w := car.weapon
		if w.has_method(&"net_state"):
			w.active = true
			w.apply_net_state(w.net_state())
	var args := {
		&"saw": [], &"tow": [1], &"thumper": [1], &"gunner": [2, 0.25],
		&"rocket": [2, Vector3(0, 30, 0), m.map.road_transform(m.map.start_s, 0.0).origin, 1.0, true, 0.0]
	}
	var before := m.cars.map(func(c: Car) -> float: return c.damage.total)
	for kind: StringName in args:
		var copy := NetProps.make(kind, m, args[kind])
		check(copy != null and copy.get(&"replica"), "%s can be copied" % kind)
		equal(copy.call(&"net_kind"), kind, "and knows its kind")
		equal(copy.call(&"net_args"), args[kind], "and its details")
		if copy.has_method(&"apply_net_state"):
			copy.call(&"apply_net_state", NetProps.state(copy))
	await _wait(1.5)
	equal(m.cars.map(func(c: Car) -> float: return c.damage.total), before, "copies do no harm")
	await drop_match(m)


func _gunners() -> Array:
	return get_tree().get_nodes_in_group(Gunner.GROUP).filter(
		func(g: Node) -> bool: return not g.is_queued_for_deletion()
	)


func _rockets(m: MatchRunner) -> Array:
	return m.world.get_children().filter(func(n: Node) -> bool: return n is CameraRocket)


func _wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await get_tree().physics_frame
