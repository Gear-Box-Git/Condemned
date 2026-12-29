extends TestSuite


func _snapshot(root: Node, into: Array) -> void:
	if root is Node3D:
		into.append((root as Node3D).global_transform)
	for c in root.get_children():
		_snapshot(c, into)


func _drop(m: MatchRunner, i: int) -> Array:
	var piece := m.map.pieces[i]
	piece.reset_piece()
	piece.set_charges(3, true)
	var frames := []
	var guard := 0
	while piece.state != DemolitionPiece.State.DOWN and guard < 60 * 20:
		await get_tree().physics_frame
		guard += 1
		if guard % 20 == 0:
			_snapshot(piece, frames)
	check(guard < 60 * 20, "piece %d comes to rest" % i)
	_snapshot(piece, frames)
	return frames


func test_each_piece_falls_the_same_every_time() -> void:
	for id in GameMap.IDS:
		if not GameMap.exists(id):
			continue
		var m := await make_match(3, 0, 1, id)
		m.set_physics_process(false)
		for i in 3:
			var first := await _drop(m, i)
			var second := await _drop(m, i)
			check(first == second, "%s piece %d differs between falls" % [id, i])
		await drop_match(m)


func test_warning_lasts_three_seconds_and_fall_wrecks() -> void:
	var m := await make_match(4)
	m.set_physics_process(false)
	var piece := m.map.pieces[0]
	var c := m.cars[0]
	c.start_fresh(m.map.road_transform(piece.get(&"s"), 0.0))
	piece.set_charges(3, true)
	var ticks := 0
	while piece.state == DemolitionPiece.State.WARNING:
		await get_tree().physics_frame
		ticks += 1
	check(absf(ticks / 60.0 - 3.0) < 0.1, "warning was %.2f s" % (ticks / 60.0))
	check(not c.has_meta(&"crushed"), "nobody is hurt during the warning")
	while piece.state != DemolitionPiece.State.DOWN:
		await get_tree().physics_frame
	check(c.has_meta(&"crushed"), "a car under the chimney is wrecked")
	await drop_match(m)
