extends TestSuite
## Bots race on every map with everything already down, which is when things go wrong:
## cars that run into wreckage, get stuck, or leave the picture.

const SECONDS := 100
## A car losing this much speed in one tick has hit something square on.
const DEAD_STOP := 9.0


func test_bots_cope_with_every_fallen_map() -> void:
	for id: StringName in GameMap.IDS:
		var m := await make_match(41, 7, 1, id)
		var was := [0.0, 0.0, 0.0, 0.0]
		var stops := 0
		var ticks := 0
		var hidden := 0
		m.start_match()
		for t in 60 * SECONDS:
			await get_tree().physics_frame
			if m.phase == MatchRunner.Phase.MATCH_OVER:
				break
			for c in m.live():
				var v := c.linear_velocity.length()
				if m.phase == MatchRunner.Phase.RACING:
					var walls := c.get_colliding_bodies().filter(func(b: Node) -> bool: return b is StaticBody3D)
					stops += int(was[c.player] - v > DEAD_STOP and not walls.is_empty())
					var size := m.camera.get_viewport().get_visible_rect().size
					ticks += 1
					hidden += int(not Rect2(Vector2.ZERO, size).has_point(m.camera.unproject_position(c.global_position)))
				was[c.player] = v
		var off := 100.0 * hidden / maxi(ticks, 1)
		print("    %s: %d rounds, %d resets, %d dead stops, %.1f%% out of view" % [
			id, m.stats.round_times.size(), m.stats.resets, stops, off
		])
		check(m.stats.round_times.size() >= 1, "%s: a round was finished" % id)
		check(m.stats.resets <= 3, "%s: %d resets" % [id, m.stats.resets])
		check(stops <= 6, "%s: bots ran into something %d times" % [id, stops])
		check(off < 6.0, "%s: cars were out of view %.1f%% of the time" % [id, off])
		await drop_match(m)
