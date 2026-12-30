extends TestSuite
## Plays bot matches and prints one JSON line of numbers for tuning. Not a pass/fail test.
## godot --headless --fixed-fps 60 tests/balance.tscn -- SEED SKILL MINUTES MAP


func _ready() -> void:
	runner = self
	var a := OS.get_cmdline_user_args()
	var seed_value := int(a[0]) if a.size() > 0 else 1
	var m := await make_match(
		seed_value, 0, int(a[1]) if a.size() > 1 else 1, StringName(a[3]) if a.size() > 3 else &"old_town"
	)
	var limit := 3600.0 * (float(a[2]) if a.size() > 2 else 8.0)
	var n := {
		"racing": 0, "spread": 0.0, "passes": 0, "airborne": 0, "drift": 0, "off_view": 0,
		"off_road": 0, "car_ticks": 0, "fired": 0, "hits": 0, "car_hits": 0
	}
	var used := {}
	var landed := {}
	Bus.weapon_fired.connect(func(_c: Car, w: StringName) -> void:
		n.fired += 1
		used[w] = used.get(w, 0) + 1)
	Bus.weapon_moment.connect(func(w: StringName, what: StringName, _p: Vector3, _k: float) -> void:
		if what in [&"hit", &"splash"]:
			landed[w] = landed.get(w, 0) + 1)
	Bus.car_hit.connect(func(_c: Car, _p: Vector3, _k: float) -> void: n.car_hits += 1)
	var outs := []
	Bus.car_out.connect(func(_p: int, why: StringName, _at: Vector3) -> void:
		outs.append("%s%d" % [why.left(1), m.clock])
	)
	var order: Array = []
	var wins := {}
	var wear := []
	Bus.round_ended.connect(func(w: int, _p: PackedInt32Array) -> void:
		var id := String(m.cars[w].spec.id)
		wins[id] = wins.get(id, 0) + 1
		for c in m.cars:
			wear.append(c.damage.total)
	)
	m.start_match()
	var ticks := 0
	while m.phase != MatchRunner.Phase.MATCH_OVER and ticks < limit:
		await get_tree().physics_frame
		ticks += 1
		if m.phase != MatchRunner.Phase.RACING:
			continue
		var live := m.live()
		live.sort_custom(func(x: Car, y: Car) -> bool: return x.race_s > y.race_s)
		n.racing += 1
		n.spread += live[0].race_s - live[-1].race_s
		var now: Array = live.map(func(c: Car) -> int: return c.player)
		if ticks % 15 == 0:
			if now.size() == order.size() and now != order:
				n.passes += 1
			order = now
		for c in live:
			n.car_ticks += 1
			n.airborne += int(c.air_time() > 0.15)
			n.drift += int(c.drifting)
			n.off_road += int(c.spot.off_road > 0.5)
			var at := m.camera.unproject_position(c.global_position)
			var size := m.camera.get_viewport().get_visible_rect().size
			n.off_view += int(not Rect2(Vector2.ZERO, size).has_point(at))
	var r := maxf(n.racing, 1.0)
	var t := maxf(n.car_ticks, 1.0)
	print(JSON.stringify({
		"seed": seed_value, "rounds": m.stats.round_times.map(func(x: float) -> int: return int(x)),
		"outs": " ".join(outs), "causes": m.stats.causes, "resets": m.stats.resets, "spread": snappedf(n.spread / r, 0.1),
		"passes_per_min": snappedf(n.passes / (r / 3600.0), 0.1),
		"off_view_pct": snappedf(100.0 * n.off_view / t, 0.1),
		"drift_pct": snappedf(100.0 * n.drift / t, 0.1),
		"air_pct": snappedf(100.0 * n.airborne / t, 0.1),
		"off_road_pct": snappedf(100.0 * n.off_road / t, 0.1),
		"fired": n.fired, "used": used, "landed": landed,
		"bumps": n.car_hits, "wear": wear.map(func(x: float) -> float: return snappedf(x, 0.1)),
		"wins": wins, "points": m.rules.points, "minutes": snappedf(ticks / 3600.0, 0.1), "mask": m.map.mask()
	}))
	get_tree().quit()
