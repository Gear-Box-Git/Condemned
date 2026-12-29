extends TestSuite
## What only Blast Pit has: a climb, a ramp of scree to drop down, a bridge to duck under.


func test_landslide_scree_takes_every_car_to_the_low_road() -> void:
	var m := await make_match(5, 1, 2, &"blast_pit", false)
	m.set_physics_process(false)
	var way := m.map.routes.branches[0]
	var stop := way.s_to
	for c in m.cars:
		c.start_fresh(m.map.road_transform(way.s_from - 10.0 - 7.0 * c.player, 0.0))
		c.spot = m.map.routes.locate(c.global_position, way.s_from - 10.0, 1)
		c.controls_locked = false
		m.drivers[c.player].on_round_start()
	var through := {}
	for tick in 60 * 16:
		await get_tree().physics_frame
		m._track_progress(1.0 / 60.0)
		for c in m.cars:
			if not through.has(c.player) and c.spot.branch < 0 and m.map.routes.main.delta(way.s_from, c.spot.s) < 12.0:
				(m.drivers[c.player] as BotDriver)._branch = 0
			if c.spot.branch == 0:
				through[c.player] = maxf(through.get(c.player, 0.0), 0.5)
			if through.has(c.player) and absf(m.map.routes.main.delta(stop, c.spot.s)) < 8.0 and c.spot.branch < 0:
				through[c.player] = 1.0
		m._poll(1.0 / 60.0)
	for c in m.cars:
		equal(through.get(c.player, 0.0), 1.0, "%s down the scree and back on the road" % c.spec.id)
	equal(m.stats.resets, 0, "resets on the scree")
	await drop_match(m)


func test_cars_fit_under_the_broken_conveyor() -> void:
	var m := await make_match(1, 2, 1, &"blast_pit")
	var line := m.map.routes.main
	var bridge := (m.map as BlastPit).conveyor
	var low := INF
	var points: PackedVector3Array = Conveyor.part_of("seg").surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for section in bridge._near:
		for k in range(0, points.size(), 3):
			var p := section.global_transform * points[k]
			var on := line.project(p, Conveyor.S, 20.0)
			if on.y > Conveyor.KEEP + 0.2 and on.y < BlastPit.HALF_ROAD and p.y < low:
				low = p.y
	check(low > 2.35 and low < 4.0, "lowest steel over the gap is %.2f m up" % low)
	await drop_match(m)


func test_walls_never_hide_a_car() -> void:
	# Faces have no collision of their own, so give them some for the lens to look through.
	var m := await make_match(3, 0, 1, &"blast_pit")
	var parts := TownKit.parts(BlastPit.MODELS % "terrain")
	var body := TownKit.body(m, 16)
	for id: String in parts:
		if id.begins_with("face") or id.begins_with("ledge") or id.begins_with("bench"):
			TownKit.add_shape(body, TownKit.trimesh(parts[id]["mesh"]))
	m.start_match()
	var looks := 0
	var hidden := 0
	for tick in 60 * 40:
		await get_tree().physics_frame
		if tick % 10 != 0 or m.phase != MatchRunner.Phase.RACING:
			continue
		for c in m.live():
			var q := PhysicsRayQueryParameters3D.create(
				m.camera.global_position, c.global_position + Vector3.UP * 1.2, 16
			)
			looks += 1
			hidden += int(not m.get_world_3d().direct_space_state.intersect_ray(q).is_empty())
	check(looks > 200, "the camera was watched")
	check(hidden <= looks / 100, "%d of %d looks at a car were blocked by rock" % [hidden, looks])
	await drop_match(m)
