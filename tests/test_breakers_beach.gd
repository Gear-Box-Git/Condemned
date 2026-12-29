extends TestSuite
## What only Breaker's Beach has: a way out through the ship's side, a crane that comes to
## rest above two roads, and a roof that must never hide the cars.

const MAP := &"breakers_beach"


func test_way_out_through_the_hull_is_clear() -> void:
	var m := await make_match(1, 0, 1, MAP)
	var way := (m.map as BreakersBeach).hull_wall.branch
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.4, 1.0, 2.0)
	var space := m.get_world_3d().direct_space_state
	for mask: int in [2, 3, 6, 7]:
		m.map.set_mask(mask)
		await get_tree().physics_frame
		await get_tree().physics_frame
		var blocked := PackedInt32Array()
		var s := 1.0
		while s < way.line.length:
			for lateral: float in [-1.6, 0.0, 1.6]:
				var p := way.line.point(s, lateral)
				var ray := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 5.0, p + Vector3.DOWN * 3.0, Car.LAYER_GROUND)
				p.y = space.intersect_ray(ray).position.y + 1.2
				var q := PhysicsShapeQueryParameters3D.new()
				q.shape = shape
				q.transform = Transform3D(Basis.looking_at(way.line.tangent(s)), p)
				q.collision_mask = Car.LAYER_SCENERY
				if not space.intersect_shape(q).is_empty():
					blocked.append(int(s))
			s += 2.0
		equal(blocked, PackedInt32Array(), "mask %d: way out blocked at" % mask)
	await drop_match(m)


func test_side_stays_shut_until_the_wall_falls() -> void:
	var m := await make_match(1, 0, 1, MAP)
	for mask: int in [0, 5]:
		m.map.set_mask(mask)
		await get_tree().physics_frame
		await get_tree().physics_frame
		var ray := PhysicsRayQueryParameters3D.create(Vector3(13, 2.5, -8), Vector3(13, 2.5, 2), Car.LAYER_SCENERY)
		var hit := m.get_world_3d().direct_space_state.intersect_ray(ray)
		check(not hit.is_empty(), "mask %d: hull side is open" % mask)
	await drop_match(m)


func test_every_car_can_leave_through_the_side() -> void:
	var m := await make_match(5, 0, 2, MAP, false)
	m.set_physics_process(false)
	var way := (m.map as BreakersBeach).hull_wall.branch
	way.appeal = 4.0
	for mask: int in [2, 7]:
		m.map.set_mask(mask)
		m.stats.resets = 0
		var used := {}
		var through := {}
		for c in m.cars:
			c.start_fresh(m.map.grid_transform(c.player))
			c.spot = m.map.routes.locate(c.global_position, m.map.start_s, mask)
			c.race_s = m.map.routes.main.delta(m.map.start_s, c.spot.s)
			c.controls_locked = false
			m.drivers[c.player].on_round_start()
		for tick in 60 * 20:
			await get_tree().physics_frame
			m._track_progress(1.0 / 60.0)
			m._help_out(1.0 / 60.0)
			m._poll(1.0 / 60.0)
			for c in m.cars:
				if c.spot.branch == 0:
					used[c.player] = true
				if c.race_s > 270.0:
					through[c.player] = true
			if through.size() == 4:
				break
		equal(through.size(), 4, "mask %d: cars back on the road" % mask)
		check(used.size() >= 3, "mask %d: only %d cars took the way out" % [mask, used.size()])
		check(m.stats.resets <= 1, "mask %d: %d resets" % [mask, m.stats.resets])
	await drop_match(m)


func test_fallen_girders_clear_both_roads() -> void:
	var m := await make_match(1, 4, 1, MAP)
	var map := m.map as BreakersBeach
	var line := map.routes.main
	var way := map.hull_wall.branch
	var mesh := BeachPiece.art("crane", "girder_bent")
	var low := INF
	for i in 2:
		var at := map.crane._girder_frame(i, DockCrane.FALL)
		for k in mesh.get_surface_count():
			for v: Vector3 in mesh.surface_get_arrays(k)[Mesh.ARRAY_VERTEX]:
				var p := at * v
				if absf(way.line.project(p).y) < way.half_width or absf(line.project(p).y) < BreakersBeach.HALF_ROAD:
					low = minf(low, p.y)
	check(low > 3.5, "lowest rod over a road is %.2f m up" % low)
	await drop_match(m)


func test_decks_dissolve_over_the_pack() -> void:
	var m := await make_match(1, 0, 1, MAP)
	var decks := (m.map as BreakersBeach).ship.find_children("*", "MeshInstance3D", true, false).filter(
		func(d: MeshInstance3D) -> bool: return d.mesh == BeachPiece.art("ship", "deck_aft")
	)
	equal(decks.size(), 1, "aft decks found")
	var line := m.map.routes.main
	for c in m.cars:
		c.place(m.map.road_transform(line.project(Vector3(-36, 0, -17)).x - c.player * 5.0, 0.0))
		c.spot = m.map.routes.locate(c.global_position, 48.0, 0)
		c.race_s = line.delta(m.map.start_s, c.spot.s)
		c.freeze = true
	m.camera.snap()
	for i in 60:
		await get_tree().process_frame
	equal(
		decks[0].cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "deck over the pack shows"
	)
	await drop_match(m)
