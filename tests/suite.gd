class_name TestSuite
extends Node
## Base for tests: checks plus helpers to build a match with no rendering.

var runner: Object


func check(ok: bool, what: String) -> void:
	runner.checks += 1
	if not ok:
		runner.failures += 1
		printerr("    failed: ", what)


func equal(got: Variant, want: Variant, what: String) -> void:
	check(got == want, "%s: got %s, want %s" % [what, got, want])


func make_match(
	seed_value: int, mask := 0, skill := 1, map_id := &"old_town", armed := true
) -> MatchRunner:
	var config := GameConfig.new()
	config.map_id = map_id
	config.match_seed = seed_value
	config.bot_skill = skill
	config.weapons_enabled = armed
	config.devices.fill(GameConfig.DEVICE_BOT)
	var m := MatchRunner.new()
	add_child(m)
	m.setup(config)
	for i in 3:
		if mask & (1 << i):
			m.rules.charges[i] = MatchRules.CHARGES_TO_FALL
	m.map.set_mask(mask)
	await get_tree().physics_frame
	await get_tree().physics_frame
	return m


func drop_match(m: MatchRunner) -> void:
	m.queue_free()
	await get_tree().physics_frame
