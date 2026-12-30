extends TestSuite


func _fresh() -> Node:
	return _fresh_at("user://test_save.json")


func _fresh_at(path: String) -> Node:
	var s: Node = (load("res://src/save/saves.gd") as GDScript).new()
	s.path = path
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


func test_stopped_between_the_two_steps_of_a_swap() -> void:
	var s := _fresh()
	s.set_setting("music", 0.2)
	s.set_setting("music", 0.8)
	DirAccess.rename_absolute(s.path, s.path + ".tmp")
	s.load_file()
	equal(s.setting("music"), 0.8, "the finished temporary file is used")
	s.free()


func test_wrong_types_are_dropped() -> void:
	var s := _fresh()
	_write(s.path, JSON.stringify({"settings": {"music": "loud", "shake": 0.5}}))
	s.load_file()
	equal(s.setting("music"), 0.7, "bad type keeps the default")
	equal(s.setting("shake"), 0.5, "good value kept")
	s.free()


func test_jobs_keep_the_best() -> void:
	var s := _fresh()
	check(s.record_job(&"old_town", 2, 41.5, true), "first run counts")
	check(not s.record_job(&"old_town", 1, 50.0, true), "a worse run changes nothing")
	check(s.record_job(&"old_town", 1, 40.0, true), "a better score counts")
	s.load_file()
	equal(s.medal(&"old_town"), 2, "best medal kept after loading")
	equal(s.best(&"old_town"), 40.0, "best score kept")
	equal(s.medal_total(), 2, "total")
	s.data["medals"]["pit"] = "junk"
	equal(s.medal(&"pit"), 0, "a damaged entry reads as none")
	s.free()


func test_progress_and_looks() -> void:
	var s := _fresh()
	equal(s.progress("tutorial_done", false), false, "default")
	s.set_progress("tutorial_done", true)
	s.set_look(1, &"buggy", {"paint": "rust"})
	s.load_file()
	equal(s.progress("tutorial_done", false), true, "progress kept")
	equal(s.look(1, &"buggy").get("paint"), "rust", "look kept")
	equal(s.look(0, &"buggy"), {}, "other players untouched")
	s.free()


func test_takes_over_a_save_from_the_old_name() -> void:
	var old := _fresh()
	old.set_setting("music", 0.35)
	old.record_job(&"old_town", 3, 30.0, true)
	var before := FileAccess.get_file_as_string(old.path)
	var s := _fresh_at("user://test_new_name.json")
	s.take_over(old.path)
	s.load_file()
	equal(s.setting("music"), 0.35, "settings carried over")
	equal(s.medal(&"old_town"), 3, "medals carried over")
	equal(FileAccess.get_file_as_string(old.path), before, "the old save is untouched")
	s.free()
	old.free()


func test_no_old_save_means_defaults() -> void:
	var s := _fresh_at("user://test_new_name.json")
	s.take_over("user://no_such_folder/save.json")
	equal(s.setting("music"), 0.7, "defaults")
	check(not FileAccess.file_exists(s.path), "nothing written")
	s.free()
