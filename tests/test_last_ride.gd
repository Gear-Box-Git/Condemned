extends TestSuite
## What only Last Ride has: a road that crosses itself and a wheel to drive under.


func test_both_gaps_past_the_cabins_are_open() -> void:
	var m := await make_match(1, 1, 1, &"last_ride")
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.1, 1.0, 3.0)
	for spot: Vector2 in [Vector2(54, -3.0), Vector2(54, 4.2), Vector2(82, -3.0), Vector2(82, 4.4)]:
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = shape
		q.transform = m.map.road_transform(spot.x, spot.y, 1.25)
		q.collision_mask = Car.LAYER_SCENERY
		var hits := m.get_world_3d().direct_space_state.intersect_shape(q)
		check(hits.is_empty(), "gap at s=%.0f lateral=%.1f is blocked" % [spot.x, spot.y])
	await drop_match(m)


func test_lying_wheel_clears_the_road() -> void:
	var m := await make_match(1, 1, 1, &"last_ride")
	var line := m.map.routes.main
	var at := (m.map.pieces[0] as BigWheel).frame_at(BigWheel.FALL)
	var low := INF
	var mesh := FairPiece.part("wheel", "wheel_bent")
	for i in mesh.get_surface_count():
		var points: PackedVector3Array = mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
		for k in range(0, points.size(), 7):
			var p := at * points[k]
			if p.y < low and absf(line.project(p, 68.0, 30.0).y) < LastRide.HALF_ROAD:
				low = p.y
	check(low > 2.2, "lowest rod over the road is %.2f m up" % low)
	await drop_match(m)


func test_crossing_keeps_each_car_on_its_own_pass() -> void:
	var m := await make_match(1, 0, 1, &"last_ride")
	var map := m.map as LastRide
	var line := map.routes.main
	for from: float in [-20.0, map.second_pass - 20.0]:
		var s := line.wrap_s(from)
		for step in 40:
			var want := line.wrap_s(from + step + 1.0)
			s = map.routes.locate(line.point(want, 3.0), s, 0).s
			check(absf(line.delta(s, want)) < 2.0, "s=%.0f read as %.0f" % [want, s])
	await drop_match(m)
