extends TestSuite


func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func test_keyboard_drives() -> void:
	var d := HumanDriver.new(HumanDriver.DEVICE_KEYBOARD)
	d.bindings = HumanDriver.default_bindings(HumanDriver.DEVICE_KEYBOARD)
	var i := CarInput.new()
	_key(KEY_W, true)
	_key(KEY_A, true)
	d.poll(i)
	equal(i.throttle, 1.0, "W accelerates")
	equal(i.steer, -1.0, "A steers left")
	_key(KEY_W, false)
	_key(KEY_A, false)
	d.poll(i)
	equal(i.throttle, 0.0, "released")


func test_two_keyboard_players_do_not_share_keys() -> void:
	var a := HumanDriver.default_bindings(HumanDriver.DEVICE_KEYBOARD).values()
	for code: int in HumanDriver.default_bindings(HumanDriver.DEVICE_KEYBOARD_2).values():
		check(not a.has(code), "key %d is shared" % code)


func test_every_action_is_bound() -> void:
	for device: int in [-1, -2, 0]:
		var b := HumanDriver.default_bindings(device)
		for action in HumanDriver.ACTIONS:
			check(b.has(String(action)), "%s on device %d" % [action, device])


func test_dead_zone() -> void:
	equal(HumanDriver._axis(0.1), 0.0, "stick noise ignored")
	equal(HumanDriver._axis(1.0), 1.0, "full stick is full")
