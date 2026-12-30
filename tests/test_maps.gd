extends TestSuite
## Runs against every map that exists: all eight combinations, by geometry and by bots.


func _maps() -> Array:
	return Array(GameMap.IDS).filter(func(id: StringName) -> bool: return GameMap.exists(id))


func test_every_combination_has_a_route_on_paper() -> void:
	for id: StringName in _maps():
		var m := await make_match(1, 0, 1, id)
		for mask in 8:
			equal(m.map.routes.problems(mask), PackedStringArray(), "%s mask %d" % [id, mask])
		await drop_match(m)


func test_road_is_clear_in_every_combination() -> void:
	# Sweeps a car-sized box down the best lane at 2 m steps, just above the road.
	for id: StringName in _maps():
		var m := await make_match(1, 0, 1, id)
		var shape := BoxShape3D.new()
		shape.size = Vector3(1.8, 1.0, 2.0)
		for mask in 8:
			m.map.set_mask(mask)
			await get_tree().physics_frame
			await get_tree().physics_frame
			var blocked := 0
			var s := 0.0
			while s < m.map.routes.main.length:
				if not m.map.routes.main_closed_at(s, mask):
					var lane := m.map.routes.lane(s, mask)
					var x := m.map.road_transform(s, (lane.x + lane.y) * 0.5, 1.25)
					var q := PhysicsShapeQueryParameters3D.new()
					q.shape = shape
					q.transform = x
					q.collision_mask = Car.LAYER_SCENERY
					if not m.get_world_3d().direct_space_state.intersect_shape(q).is_empty():
						blocked += 1
				s += 2.0
			equal(blocked, 0, "%s mask %d blocked samples" % [id, mask])
		await drop_match(m)


func test_bots_lap_every_combination() -> void:
	for id: StringName in _maps():
		var m := await make_match(5, 0, 2, id, false)
		m.set_physics_process(false)
		for mask in 8:
			m.map.set_mask(mask)
			await get_tree().physics_frame
			await get_tree().physics_frame
			var done := await _lap(m)
			check(done == 4, "%s mask %d: %d of 4 bots finished a lap" % [id, mask, done])
			check(m.stats.resets <= 2, "%s mask %d needed %d resets" % [id, mask, m.stats.resets])
			m.stats.resets = 0
		await drop_match(m)


## All four bots together, no line and no weapons. Stuck cars get the same reset as in a
## match, but needing more than a couple means the route is a trap. Returns how many lapped.
func _lap(m: MatchRunner) -> int:
	for c in m.cars:
		c.start_fresh(m.map.grid_transform(c.player))
		c.spot = m.map.routes.locate(c.global_position, m.map.start_s, m.map.mask())
		c.race_s = m.map.routes.main.delta(m.map.start_s, c.spot.s)
		c.controls_locked = false
		m.drivers[c.player].on_round_start()
	var finished := {}
	for tick in 60 * 45:
		await get_tree().physics_frame
		m._track_progress(1.0 / 60.0)
		m._help_out(1.0 / 60.0)
		m._poll(1.0 / 60.0)
		for c in m.cars:
			if c.race_s > m.map.routes.main.length:
				finished[c.player] = true
		if finished.size() == 4:
			break
	for c in m.cars:
		if not finished.has(c.player):
			print("    P%d %s stopped at s=%.0f lateral=%.1f y=%.1f speed=%.1f tilt=%.2f" % [
				c.player + 1, c.spec.id, c.spot.s, c.spot.lateral, c.global_position.y,
				c.forward_speed, c.global_basis.y.y
			])
	return finished.size()
