extends TestSuite
## What only Final Call has: a tunnel under a fuselage, a wing to jump off and burning fuel.


func _match(mask: int, players := 1) -> MatchRunner:
	var m := await make_match(1, players, 1, &"final_call")
	m.set_physics_process(false)
	m.map.set_mask(mask)
	await get_tree().physics_frame
	await get_tree().physics_frame
	return m


func _room(m: MatchRunner, at: Transform3D, size: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	q.shape = shape
	q.transform = at
	q.collision_mask = Car.LAYER_SCENERY
	return m.get_world_3d().direct_space_state.intersect_shape(q).is_empty()


func test_both_ways_past_each_piece_are_open() -> void:
	var m := await _match(7)
	var car := Vector3(2.4, 1.2, 4.5)
	for spot: Vector2 in [
		Vector2(82, ControlTower.INNER),
		Vector2(82, 5.0),
		Vector2(Airliner.TUNNEL_S, Airliner.TUNNEL_LAT),
		Vector2(Airliner.TUNNEL_S, Airliner.APRON_LAT),
		Vector2(Airliner.RAMP_S + 8.0, 0.0)
	]:
		var at := m.map.road_transform(spot.x, spot.y, 1.3)
		check(_room(m, at, car), "s=%.0f lateral=%.1f is blocked" % [spot.x, spot.y])
	await drop_match(m)


func test_every_car_fits_the_tunnel_and_resets_under_its_roof() -> void:
	var m := await _match(2)
	for c in m.cars:
		var size := c.spec.half * 2.0 + Vector3(0.3, 0.6, 0.0)
		for along: float in [-9.0, -4.5, 0.0, 4.5, 9.0]:
			var at := m.map.road_transform(Airliner.TUNNEL_S + along, Airliner.TUNNEL_LAT, 1.2)
			check(at.origin.y < 1.6, "%s would be put on the roof" % c.spec.id)
			check(_room(m, at, size), "%s does not fit at %.1f" % [c.spec.id, along])
	await drop_match(m)


func test_only_the_inside_of_the_bend_burns() -> void:
	var m := await _match(4)
	var map := m.map as FinalCall
	var fire := map.tanks.fire
	var burnt := 0
	for s in range(490, 535, 2):
		var clear := map.routes.main.point(s, 4.5) + Vector3.UP * 0.4
		check(not fire.burns_at(clear, s), "outer lane burns at %d" % s)
		if fire.burns_at(map.routes.main.point(s, -4.0) + Vector3.UP * 0.4, s):
			burnt += 1
	check(burnt > 8, "only %d places burn" % burnt)
	map.set_mask(0)
	check(not fire.burns_at(map.routes.main.point(512, -4.0), 512), "burns while the tanks stand")
	await drop_match(m)


func test_burning_fuel_costs_about_a_fifth_of_a_car() -> void:
	var m := await _match(4, 4)
	var map := m.map as FinalCall
	var p: Array = map.tanks.fire.patches[0]
	var car := m.cars[0]
	for other in m.cars.slice(1):
		other.global_position = map.road_transform(300, 0).origin
	car.global_transform = map.road_transform(p[0], p[1])
	car.shield = 0.0
	car.damage.total = 0.0
	car.spot = map.routes.locate(car.global_position, p[0], 0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(map.tanks.fire.is_alight(car), "not alight in the fire")
	car.global_transform = map.road_transform(420, 0)
	car.spot = map.routes.locate(car.global_position, 420, 0)
	for i in 180:
		await get_tree().physics_frame
	check(not map.tanks.fire.is_alight(car), "still alight after three seconds")
	check(car.damage.total > 0.1 and car.damage.total < 0.3, "one crossing cost %.2f of a car" % car.damage.total)
	await drop_match(m)
