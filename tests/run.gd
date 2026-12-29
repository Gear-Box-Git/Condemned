extends Node
## Runs every tests/test_*.gd. Usage: godot --headless --fixed-fps 60 tests/run.tscn
## [-- name filter]. Each test method may await; a failed check marks the run red.

var failures := 0
var checks := 0


func _ready() -> void:
	var filter := "" if OS.get_cmdline_user_args().is_empty() else OS.get_cmdline_user_args()[0]
	for file in DirAccess.get_files_at("res://tests"):
		if not file.begins_with("test_") or not file.ends_with(".gd") or (filter != "" and not file.contains(filter)):
			continue
		var suite: TestSuite = (load("res://tests/" + file) as GDScript).new()
		suite.runner = self
		add_child(suite)
		for m in suite.get_method_list():
			if not String(m.name).begins_with("test_"):
				continue
			var before := failures
			var t := Time.get_ticks_msec()
			await suite.call(m.name)
			print("%s %s.%s (%d ms)" % [
				"ok  " if failures == before else "FAIL", file.get_basename(), m.name,
				Time.get_ticks_msec() - t
			])
		suite.queue_free()
		await get_tree().process_frame
	print("%d checks, %d failures" % [checks, failures])
	# No checks at all means a script failed to load; that is red too.
	get_tree().quit(1 if failures > 0 or checks == 0 else 0)
