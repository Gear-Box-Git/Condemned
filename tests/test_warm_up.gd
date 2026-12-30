extends TestSuite
## What happens behind the loading card must leave no trace in the race.


func _state(m: MatchRunner) -> Dictionary:
	var out := {}
	for root: Node in [m.map, m.line] + m.cars:
		for n: Node in [root] + root.find_children("*", "Node3D", true, false):
			var all := [n.visible]
			if n is GeometryInstance3D:
				all.append(n.extra_cull_margin)
			if n is GPUParticles3D:
				all.append(n.emitting)
			out[n] = all
	return out


func test_leaves_everything_as_it_was() -> void:
	for id in GameMap.IDS:
		var m := await make_match(1, 0, 1, id)
		var before := _state(m)
		var warm := WarmUp.new()
		warm.runner = m
		add_child(warm)
		await warm.run()
		warm.free()
		await get_tree().physics_frame
		var after := _state(m)
		var changed := before.keys().filter(func(n: Node) -> bool: return before[n] != after.get(n))
		check(changed.is_empty(), "%s is unchanged, but for %s" % [id, changed.slice(0, 5)])
		equal(after.size(), before.size(), "%s has nothing extra" % id)
		equal(m.world.get_child_count(), 0, "%s has a clean road" % id)
		for group: StringName in [&"road_dent", &"cement", &"bot_avoid"]:
			equal(get_tree().get_nodes_in_group(group).size(), 0, "no %s left on %s" % [group, id])
		m.start_match()
		check(not m.cars.any(func(c: Car) -> bool: return c.freeze or c.out), "%s: cars are free to go" % id)
		await drop_match(m)


func test_pickup_knows_its_place_on_the_road() -> void:
	var m := await make_match(1)
	var line := m.map.routes.main
	var pick := m._pickups[0]
	equal(pick.road_spot(line), line.project(pick.global_position), "found")
	pick.global_position += line.tangent(pick.road_spot(line).x) * 5.0
	equal(pick.road_spot(line), line.project(pick.global_position), "found again after it moved")
	line.follow(func(p: Vector3) -> float: return p.y - 3.0)
	equal(pick.road_spot(line), line.project(pick.global_position), "and after the road did")
	await drop_match(m)
