extends Node3D
## Plays what Flow was asked for, with the HUD, pause menu, rumble and results around it.
## With nothing asked it reads the command line, after "--": --bots, --map=ID, --mask=N,
## --seed=N, --skill=N, --mode=ID, --cars=a,b,c,d, --shots=DIR (see tools/capture.sh).

var runner: MatchRunner
## True once the race can be shown. Flow keeps the loading card up until then.
var is_ready := false


func _ready() -> void:
	var args := {}
	var config := Flow.config
	if config == null:
		for a in OS.get_cmdline_user_args():
			var kv := a.trim_prefix("--").split("=")
			args[kv[0]] = kv[1] if kv.size() > 1 else "1"
		config = _from_args(args)
	var again := config.copy()
	runner = Modes.create_runner(config)
	add_child(runner)
	runner.setup(config)
	var hud := Hud.new()
	hud.runner = runner
	add_child(hud)
	var mirrors := LookBack.new()
	mirrors.runner = runner
	add_child(mirrors)
	var rumble := Rumble.new()
	rumble.runner = runner
	add_child(rumble)
	var pause := PauseMenu.new()
	pause.name = "PauseMenu"
	pause.runner = runner
	pause.hud = hud
	pause.again = again
	add_child(pause)
	if Net.active():
		add_child(NetNotice.make(runner))
	Sfx.set_music_intensity(0.0)
	if config.start_mask and not runner is FreeRunner:
		for i in 3:
			if config.start_mask & (1 << i):
				runner.rules.charges[i] = MatchRules.CHARGES_TO_FALL
		runner.map.set_mask(config.start_mask)
		await get_tree().physics_frame
	if args.has("shots"):
		var cap: Node = load("res://tools/capture.gd").new()
		cap.args = args
		cap.runner = runner
		add_child(cap)
	await get_tree().physics_frame
	var warm := WarmUp.new()
	warm.runner = runner
	warm.mirrors = mirrors
	add_child(warm)
	await warm.run()
	warm.free()
	await get_tree().physics_frame
	if Net.active():
		await Net.everyone_ready()
		if not is_inside_tree() or is_queued_for_deletion():
			return
	runner.start_match()
	is_ready = true


func _from_args(args: Dictionary) -> GameConfig:
	var config := GameConfig.new()
	config.mode = args.get("mode", "party")
	config.map_id = args.get("map", "old_town")
	config.match_seed = int(args.get("seed", "1"))
	config.bot_skill = int(args.get("skill", "1"))
	config.start_mask = int(args.get("mask", "0"))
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
	return config
