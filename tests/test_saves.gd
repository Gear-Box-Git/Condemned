extends TestSuite


func _fresh() -> Node:
	var s: Node = (load("res://src/save/saves.gd") as GDScript).new()
	s.path = "user://test_save.json"
	for ext: String in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(s.path + ext)
	s.load_file()
	return s


func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func test_round_trip() -> void:
	var s := _fresh()
	s.set_setting("music", 0.25)
	s.bind(HumanDriver.DEVICE_KEYBOARD, &"fire", KEY_G)
	s.load_file()
	equal(s.setting("music"), 0.25, "setting kept")
	equal(s.bindings_for(HumanDriver.DEVICE_KEYBOARD)["fire"], KEY_G, "binding kept")
	equal(s.bindings_for(HumanDriver.DEVICE_KEYBOARD)["brake"], KEY_S, "others default")
	s.free()


func test_survives_a_torn_write() -> void:
	var s := _fresh()
	s.set_setting("music", 0.3)
	s.set_setting("music", 0.4)
	_write(s.path, "{\"settings\": {\"mus")
	s.load_file()
	equal(s.setting("music"), 0.3, "falls back to the backup")
	s.set_setting("music", 0.5)
	equal(s._read(s.path + ".bak")["settings"]["music"], 0.3, "a damaged file never becomes the backup")
	s.free()


func test_leftover_tmp_is_ignored() -> void:
	var s := _fresh()
	s.set_setting("music", 0.6)
	_write(s.path + ".tmp", "garbage")
	s.load_file()
	equal(s.setting("music"), 0.6, "a half-written temp file changes nothing")
	s.free()


func test_wrong_types_are_dropped() -> void:
	var s := _fresh()
	_write(s.path, JSON.stringify({"settings": {"music": "loud", "shake": 0.5}}))
	s.load_file()
	equal(s.setting("music"), 0.7, "bad type keeps the default")
	equal(s.setting("shake"), 0.5, "good value kept")
	s.free()
