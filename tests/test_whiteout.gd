extends TestSuite
## What only Whiteout has: a road that snow lifts, and ice that carries one car.


func _fits(m: MatchRunner, s: float, lateral: float) -> bool:
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.1, 1.0, 3.0)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	# From the line, not road_transform, which would stand the box on top of a wreck.
	var line := m.map.routes.main
	q.transform = Transform3D(Basis.looking_at(line.tangent(s)), line.point(s, lateral) + Vector3.UP * 1.25)
	q.collision_mask = Car.LAYER_SCENERY
	return m.get_world_3d().direct_space_state.intersect_shape(q).is_empty()


func _wait(ticks: int) -> void:
	for i in ticks:
		await get_tree().physics_frame


func test_line_follows_the_snow_up_and_back() -> void:
	var m := await make_match(1, 0, 1, &"whiteout")
	var line := m.map.routes.main
	var slide := (m.map as Whiteout).avalanche
	var top := slide.s_from + Avalanche.LENGTH * 0.5
	var low := line.point(top).y
	for mask: int in [1, 0, 1]:
		m.map.set_mask(mask)
		await _wait(2)
		var worst := 0.0
		var s := 0.0
		while s < line.length:
			worst = maxf(worst, absf(m.map.road_transform(s, 0.0, 0.0).origin.y - line.point(s).y))
			s += 2.0
		check(worst < 0.3, "mask %d: line is %.2f m off the road" % [mask, worst])
		var up := line.point(top).y - low
		check(absf(up - (Avalanche.HEIGHT if mask else 0.0)) < 0.1, "mask %d: raised %.1f m" % [mask, up])
	await drop_match(m)


func test_avalanche_buries_the_middle_and_lifts_the_ends() -> void:
	var m := await make_match(1, 0, 1, &"whiteout")
	m.set_physics_process(false)
	var slide := (m.map as Whiteout).avalanche
	var spots := [slide.s_from + 40.0, slide.s_from + 5.0]
	for i in 2:
		m.cars[i].start_fresh(m.map.road_transform(spots[i], 0.0))
		m.cars[i].spot = m.map.routes.locate(m.cars[i].global_position, spots[i], 0)
	slide.set_charges(3, true)
	while slide.state != DemolitionPiece.State.DOWN:
		await get_tree().physics_frame
	await _wait(30)
	check(m.cars[0].has_meta(&"crushed"), "a car under the slide is wrecked")
	check(not m.cars[1].has_meta(&"crushed"), "a car at its edge is not")
	var above := m.cars[1].global_position.y - m.map.road_transform(spots[1], 0.0, 0.0).origin.y
	check(above > -0.3 and above < 1.0, "it stands on the new road, %.2f m above" % above)
	await drop_match(m)


func test_each_cabin_leaves_a_wide_gap() -> void:
	var m := await make_match(1, 2, 1, &"whiteout")
	for i in 2:
		var x: float = CableTower.CABINS[i][1]
		var side: float = -signf(CableTower.CABINS[i][2])
		var s := m.map.routes.main.project(Vector3(x, 0, 57)).x
		for lateral: float in [0.1, 2.2, 4.4]:
			check(_fits(m, s, lateral * side), "cabin %d blocks lateral %.1f" % [i, lateral * side])
		check(not _fits(m, s, -3.4 * side), "cabin %d is in the road" % i)
	await drop_match(m)


## Drives one car straight over the pond and reports whether it got across.
func _cross(m: MatchRunner, car: Car, lateral: float) -> bool:
	var pond := (m.map as Whiteout).pond
	var s := pond.centre_s - 18.0
	car.start_fresh(m.map.road_transform(s, lateral))
	car.place(m.map.road_transform(s, lateral), 16.0)
	car.spot = m.map.routes.locate(car.global_position, s, m.map.mask())
	car.controls_locked = false
	for i in 180:
		car.input.clear()
		car.input.throttle = 0.6
		await get_tree().physics_frame
		car.spot = m.map.routes.locate(car.global_position, car.spot.s, m.map.mask())
		if car.global_position.y < m.map.kill_y:
			return false
		if m.map.routes.main.delta(pond.centre_s, car.spot.s) > IcePond.HALF + 3.0:
			return true
	return false


func test_a_sheet_carries_one_car_and_the_shelf_carries_all() -> void:
	var m := await make_match(1, 4, 1, &"whiteout")
	m.set_physics_process(false)
	var pond := (m.map as Whiteout).pond
	for c in m.cars:
		c.global_position = Vector3(c.player * 6.0, 40, 10)
		c.freeze = true
	for lateral: float in [-3.9, 0.0]:
		check(await _cross(m, m.cars[0], lateral), "the first car crosses at %.1f" % lateral)
		await _wait(120)
		check(not await _cross(m, m.cars[0], lateral), "the second goes in at %.1f" % lateral)
	for i in 3:
		check(await _cross(m, m.cars[0], 4.0), "crossing %d on the shelf" % i)
	check(not pond.is_fresh(0) and not pond.is_fresh(1), "both lanes are used")
	m.map.on_round_start()
	await _wait(2)
	check(pond.is_fresh(0) and pond.is_fresh(1), "a new round floats the sheets again")
	check(await _cross(m, m.cars[0], 0.0), "and they carry a car")
	await drop_match(m)


func test_whole_ice_carries_everyone() -> void:
	var m := await make_match(1, 0, 1, &"whiteout")
	m.set_physics_process(false)
	for i in 3:
		check(await _cross(m, m.cars[0], -2.0), "crossing %d on whole ice" % i)
	await drop_match(m)
