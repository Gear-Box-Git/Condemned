extends TestSuite
## Handy numbers while tuning: lap times, top speeds, where bots end up. Not a test.
## godot --headless --fixed-fps 60 tests/probe.tscn -- MASK SKILL


func _ready() -> void:
	runner = self
	var a := OS.get_cmdline_user_args()
	var m := await make_match(
		5, int(a[0]) if a.size() > 0 else 0, int(a[1]) if a.size() > 1 else 2, &"old_town", false
	)
	m.set_physics_process(false)
	var peak := [0.0, 0.0, 0.0, 0.0]
	var laps := [0, 0, 0, 0]
	var length := m.map.routes.main.length
	print("lap length ", length)
	for c in m.cars:
		c.start_fresh(m.map.grid_transform(c.player))
		c.spot = m.map.routes.locate(c.global_position, m.map.start_s, m.map.mask())
		c.race_s = m.map.routes.main.delta(m.map.start_s, c.spot.s)
		c.controls_locked = false
		m.drivers[c.player].on_round_start()
	for tick in 60 * 45:
		await get_tree().physics_frame
		m._track_progress(1.0 / 60.0)
		m._poll(1.0 / 60.0)
		for c in m.cars:
			peak[c.player] = maxf(peak[c.player], c.forward_speed)
			if c.race_s > length * (laps[c.player] + 1):
				laps[c.player] += 1
				print("P%d %s lap %d at %.1f s" % [c.player + 1, c.spec.id, laps[c.player], tick / 60.0])
		if tick % 300 == 0:
			for c in m.cars:
				print("  t%02d P%d s=%.0f lat=%.1f off=%.1f v=%.1f hurt=%.2f y=%.1f" % [
					tick / 60, c.player + 1, c.race_s, c.spot.lateral, c.spot.off_road,
					c.forward_speed, c.damage.total, c.global_position.y
				])
	print("peak ", peak)
	get_tree().quit()
