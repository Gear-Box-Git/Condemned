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


func test_look_back_opens_a_mirror() -> void:
	var m := await make_match(3)
	var mirrors := LookBack.new()
	mirrors.runner = m
	add_child(mirrors)
	m.cars[0].input.look_back = true
	mirrors._process(0.0)
	check(not mirrors.is_shown(0), "bots get no mirror")
	m.config.devices[0] = HumanDriver.DEVICE_KEYBOARD
	mirrors._process(0.0)
	check(mirrors.is_shown(0), "holding look back opens a mirror")
	m.cars[0].input.look_back = false
	mirrors._process(0.0)
	check(not mirrors.is_shown(0), "letting go closes it")
	mirrors.queue_free()
	await drop_match(m)
