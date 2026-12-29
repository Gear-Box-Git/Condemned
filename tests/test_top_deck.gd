extends TestSuite
## What only Top Deck has: a roof that sinks with everything on it, and slippery pools.


func _fits(m: MatchRunner, s: float, lateral: float) -> bool:
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.1, 1.0, 3.0)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = m.map.road_transform(s, lateral, 1.25)
	q.collision_mask = Car.LAYER_SCENERY
	return m.get_world_3d().direct_space_state.intersect_shape(q).is_empty()


func test_line_and_pickups_follow_the_roof_down_and_back() -> void:
	var m := await make_match(1, 0, 1, &"top_deck")
	var line := m.map.routes.main
	var picks := get_tree().get_nodes_in_group(&"pickups")
	for mask: int in [1, 0, 1]:
		m.map.set_mask(mask)
		await get_tree().physics_frame
		await get_tree().physics_frame
		var worst := 0.0
		var s := 0.0
		while s < line.length:
			var p := line.point(s)
			worst = maxf(worst, absf(m.map.road_transform(s, 0.0, 0.0).origin.y - p.y))
			s += 2.0
		check(worst < 0.3, "mask %d: line is %.2f m off the road" % [mask, worst])
		check((line.point(155.0).y < -5.0) == (mask == 1), "mask %d: far bend at %.1f" % [mask, line.point(155.0).y])
		for p: Node3D in picks:
			var road := m.map.road_transform(line.project(p.global_position).x, 0.0, 0.0).origin.y
			check(
				absf(p.global_position.y - road) < 0.3,
				"mask %d: a pick-up is %.1f m off" % [mask, p.global_position.y - road]
			)
	await drop_match(m)


func test_both_halves_of_the_far_bend_are_open() -> void:
	var m := await make_match(1, 5, 1, &"top_deck")
	for lateral: float in [0.8, 2.8, 4.5]:
		check(_fits(m, 156.0, lateral), "past the parked cars at %.1f" % lateral)
	for lateral: float in [-4.5, -2.6, -0.6]:
		check(_fits(m, 182.0, lateral), "past the ramp's rubble at %.1f" % lateral)
	await drop_match(m)


func test_pools_take_grip_only_once_the_tank_is_down() -> void:
	var m := await make_match(1, 0, 1, &"top_deck")
	m.set_physics_process(false)
	var car := m.cars[0]
	for mask: int in [0, 2]:
		m.map.set_mask(mask)
		await get_tree().physics_frame
		car.start_fresh(m.map.road_transform(49.0, -0.6))
		for i in 30:
			await get_tree().physics_frame
		check((car.slick > 0.3) == (mask == 2), "mask %d: slick is %.2f" % [mask, car.slick])
	car.start_fresh(m.map.road_transform(90.0, 0.0))
	for i in 10:
		await get_tree().physics_frame
	check(car.slick == 0.0, "dry road grips")
	await drop_match(m)


func test_a_sign_lands_on_the_sunken_roof() -> void:
	var m := await make_match(1, 1, 1, &"top_deck")
	m.set_physics_process(false)
	var drop := m.map.small_drops[0]
	var car := m.cars[0]
	car.start_fresh(m.map.road_transform(112.0, 2.6))
	drop.drop()
	for i in 240:
		await get_tree().physics_frame
	check(drop.place().y < -2.0, "it lands at %.1f" % drop.place().y)
	check(car.damage.total > 0.2, "the car under it is hurt: %.2f" % car.damage.total)
	await drop_match(m)
