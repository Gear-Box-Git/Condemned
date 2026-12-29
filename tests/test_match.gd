extends TestSuite
## Whole matches with bots. Prints the numbers used for balance.


func test_full_bot_match_finishes() -> void:
	var m := await make_match(11)
	m.start_match()
	var ticks := 0
	while m.phase != MatchRunner.Phase.MATCH_OVER and ticks < 60 * 60 * 16:
		await get_tree().physics_frame
		ticks += 1
	check(m.phase == MatchRunner.Phase.MATCH_OVER, "a winner within 16 minutes")
	var worst := 0.0
	for t: float in m.stats.round_times:
		worst = maxf(worst, t)
	check(worst < 65.0, "longest round %.0f s" % worst)
	print("    rounds %s, causes %s, resets %d, mask %d, points %s" % [
		m.stats.round_times.map(func(t: float) -> int: return int(t)), m.stats.causes,
		m.stats.resets, m.map.mask(), m.rules.points
	])
	await drop_match(m)
