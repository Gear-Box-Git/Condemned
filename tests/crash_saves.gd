extends SceneTree
## Helper for crash_saves.sh. "write" saves a rising number for ever, printing each one
## once it is safe. "read" prints the number a fresh start would load.


func _init() -> void:
	var s: Node = (load("res://src/save/saves.gd") as GDScript).new()
	s.path = "user://crash_test.json"
	s.load_file()
	var n := int(s.progress("n", 0))
	if OS.get_cmdline_user_args()[0] == "read":
		print("n=%d" % n)
		s.free()
		quit()
		return
	while true:
		n += 1
		s.data["progress"]["n"] = n
		if s.save_file():
			print("n=%d" % n)
