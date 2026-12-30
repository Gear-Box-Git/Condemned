extends Node3D
## Plays one match. Command line, after "--": --bots, --map=ID, --mask=N, --seed=N,
## --skill=N, --cars=a,b,c,d, --mode=ID, --shots=DIR (see tools/capture.sh).

var runner: MatchRunner


func _ready() -> void:
	var config := GameConfig.new()
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	config.map_id = args.get("map", "old_town")
	config.mode = StringName(args.get("mode", "party"))
	config.match_seed = int(args.get("seed", "1"))
	config.bot_skill = int(args.get("skill", "1"))
	if args.has("bots"):
		config.devices[0] = GameConfig.DEVICE_BOT
	else:
		var pads := Input.get_connected_joypads()
		for i in mini(pads.size(), 4):
			config.devices[i] = pads[i]
	if args.has("cars"):
		var picks: PackedStringArray = args.cars.split(",")
		for i in 4:
			config.cars[i] = picks[i % picks.size()]
	runner = Modes.create_runner(config)
	add_child(runner)
	runner.setup(config)
	var hud := Hud.new()
	hud.runner = runner
	add_child(hud)
	if args.has("mask"):
		var m := int(args.mask)
		for i in 3:
			if m & (1 << i):
				runner.rules.charges[i] = MatchRules.CHARGES_TO_FALL
		runner.map.set_mask(m)
		await get_tree().physics_frame
	if args.has("shots"):
		var cap: Node = load("res://tools/capture.gd").new()
		cap.args = args
		cap.runner = runner
		add_child(cap)
	await get_tree().physics_frame
	runner.start_match()
