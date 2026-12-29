extends Node
## Records a bot match through the real mixer, in real time, with no screen or sound card:
##   godot --headless tools/audio/record.tscn -- --out=DIR --seconds=60 [--drop=0,12] [--as=whiteout]
## Writes one WAV per bus and prints when things happened. --drop=PIECE,SECOND sets off a
## fall. --as plays the match with the sounds of another map. Look at the result with tools/audio/mix_report.py.

const BUSES: Array[StringName] = [&"Master", &"Music", &"Effects", &"Engines"]

var _t := 0.0


func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	Sfx.silent = false
	var tapes: Array[AudioEffectRecord] = []
	for bus in BUSES:
		var tape := AudioEffectRecord.new()
		AudioServer.add_bus_effect(AudioServer.get_bus_index(bus), tape)
		tape.set_recording_active(true)
		tapes.append(tape)
	for s in Bus.get_signal_list():
		var title: String = s.name
		if title not in ["camera_shake", "tree_entered"] and Bus.get_script().has_script_signal(title):
			var note := _note.bind(title)
			Bus.connect(title, note.unbind(s.args.size()) if s.args.size() > 0 else note)
	var config := GameConfig.new()
	config.match_seed = int(args.get("seed", "3"))
	config.devices[0] = GameConfig.DEVICE_BOT
	var runner := MatchRunner.new()
	add_child(runner)
	runner.setup(config)
	if args.has("as"):
		runner.map.id = StringName(args.as)
	runner.start_match()
	if args.has("drop"):
		var drop: PackedStringArray = args.drop.split(",")
		get_tree().create_timer(float(drop[1])).timeout.connect(
			func() -> void: runner.map.pieces[int(drop[0])].set_charges(MatchRules.CHARGES_TO_FALL, true)
		)
	await get_tree().create_timer(float(args.get("seconds", "60"))).timeout
	DirAccess.make_dir_recursive_absolute(args.get("out", "/tmp/mix"))
	for i in BUSES.size():
		tapes[i].set_recording_active(false)
		tapes[i].get_recording().save_to_wav("%s/%s.wav" % [args.get("out", "/tmp/mix"), BUSES[i]])
	get_tree().quit()


func _process(dt: float) -> void:
	_t += dt


func _note(title: String) -> void:
	print("EVENT %.2f %s" % [_t, title])
