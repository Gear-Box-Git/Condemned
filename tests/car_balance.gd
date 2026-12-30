extends TestSuite
## Plays one bot match with a chosen line-up and prints who won each round. Not a pass/fail test.
## Run all line-ups with tools/car_balance.sh. Arguments: MAP LINEUP SEED MINUTES, line-up as in MPBH.


func _ready() -> void:
	runner = self
	var a := OS.get_cmdline_user_args()
	var names := {"M": &"muscle", "P": &"pickup", "B": &"buggy", "H": &"hatch", "V": &"van", "R": &"rod"}
	var config := GameConfig.new()
	config.map_id = StringName(a[0])
	for i in 4:
		config.cars[i] = names[a[1][i]]
	config.match_seed = int(a[2])
	config.bot_skill = 1
	config.weapons_enabled = true
	config.devices.fill(GameConfig.DEVICE_BOT)
	var m := MatchRunner.new()
	add_child(m)
	m.setup(config)
	m.map.set_mask(0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var slots := {}
	var outs := []
	Bus.car_out.connect(func(p: int, why: StringName, _at: Vector3) -> void: outs.append([p, why]))
	Bus.round_ended.connect(func(w: int, _p: PackedInt32Array) -> void:
		var o := outs.map(func(x: Array) -> String: return a[1][x[0]] + str(slots.get(x[0], -1)) + ":" + str(x[1]))
		var winner := "%s%d" % [a[1][w] if w >= 0 else "-", slots.get(w, -1)]
		print("R %s win=%s outs=%s mask=%d" % [a[0], winner, ",".join(o), m.map.mask()])
		outs.clear())
	m.start_match()
	var was := false
	for t in int(float(a[3]) * 3600):
		await get_tree().physics_frame
		if m.phase == MatchRunner.Phase.MATCH_OVER:
			break
		var racing := m.phase == MatchRunner.Phase.RACING
		if racing and not was:
			var l: Array = m.cars.duplicate()
			l.sort_custom(func(x: Car, y: Car) -> bool: return x.race_s > y.race_s)
			for i in 4:
				slots[l[i].player] = i
		was = racing
	print("DONE")
	get_tree().quit()
