extends TestSuite
## Menus by button press alone: joining, every page, launching, pausing, lost controllers.

const KEYS := HumanDriver.DEVICE_KEYBOARD
const ARROWS := HumanDriver.DEVICE_KEYBOARD_2

var _was := {}
var _path := ""


func _hold() -> void:
	_was = Saves.data.duplicate(true)
	_path = Saves.path
	Saves.path = "user://test_menus.json"
	Flow.held = true
	Flow.config = null
	Flow.cup = null


func _let_go() -> void:
	Saves.data = _was
	Saves.path = _path
	Saves.changed.emit()
	Flow.held = false
	Flow.config = null
	Flow.cup = null
	get_tree().paused = false


func _menus(screen := &"title") -> Menus:
	Flow.screen = screen
	var m := Menus.new()
	add_child(m)
	await get_tree().process_frame
	return m


func _press(host: MenuHost, actions: String, device := KEYS) -> void:
	for a in actions.split(" "):
		host.input.pressed.emit(StringName(a), device)
		await get_tree().process_frame


func test_seats() -> void:
	var s := Seats.new()
	equal(s.press(&"accept", KEYS), Seats.Did.JOINED, "first in")
	equal(s.press(&"accept", 0), Seats.Did.JOINED, "a controller joins")
	equal(s.seat_of(0), 1, "as P2")
	equal(s.press(&"right", 0), Seats.Did.CHANGED, "changes car")
	equal(s.press(&"accept", KEYS), Seats.Did.READY, "P1 ready")
	equal(s.press(&"accept", KEYS), Seats.Did.NOTHING, "waits for P2")
	equal(s.press(&"left", KEYS), Seats.Did.NOTHING, "ready means locked")
	equal(s.press(&"accept", 0), Seats.Did.READY, "P2 ready")
	equal(s.press(&"accept", 0), Seats.Did.GO, "off we go")
	s.press(&"back", KEYS)
	equal(s.press(&"back", KEYS), Seats.Did.LEFT, "P1 leaves")
	equal(s.press(&"accept", ARROWS), Seats.Did.JOINED, "the free seat is taken")
	equal(s.seat_of(ARROWS), 0, "as P1")
	for d: int in [2, 3]:
		s.press(&"accept", d)
	equal(s.press(&"accept", 4), Seats.Did.NOTHING, "four at most")


func test_bots_bring_other_cars() -> void:
	var rng := RandomNumberGenerator.new()
	for i in 40:
		rng.seed = i
		var s := Seats.new()
		s.device[0] = KEYS
		s.car[0] = CarSpec.ids()[i % CarSpec.ids().size()]
		s.deal_bot_cars(rng)
		for p in 4:
			equal(s.car.count(s.car[p]), 1, "four different cars")


func test_every_colour_set_stays_apart() -> void:
	# Machado 2009 matrices for full protan, deutan and tritan vision, on linear RGB.
	var eyes := {
		"standard": [[1, 0, 0, 0, 1, 0, 0, 0, 1]],
		"red_green": [
			[0.152286, 1.052583, -0.204868, 0.114503, 0.786281, 0.099216, -0.003882, -0.048116, 1.051998],
			[0.367322, 0.860646, -0.227968, 0.280085, 0.672501, 0.047413, -0.011820, 0.042940, 0.968881]
		],
		"blue_yellow": [[1.255528, -0.076749, -0.178779, -0.078411, 0.930809, 0.147602, 0.004733, 0.691367, 0.303900]]
	}
	for mode: String in eyes:
		for m: Array in eyes[mode]:
			var seen: Array[Vector3] = []
			for hex: String in Palette.SETS[mode]:
				var c := Color(hex).srgb_to_linear()
				var out := Color(
					clampf(m[0] * c.r + m[1] * c.g + m[2] * c.b, 0, 1), clampf(m[3] * c.r + m[4] * c.g + m[5] * c.b, 0, 1),
					clampf(m[6] * c.r + m[7] * c.g + m[8] * c.b, 0, 1)
				)
				seen.append(_oklab(out))
			for a in 4:
				for b in range(a + 1, 4):
					var d := seen[a].distance_to(seen[b])
					check(d > 0.2, "%s: players %d and %d only %.2f apart" % [mode, a + 1, b + 1, d])


func _oklab(linear: Color) -> Vector3:
	var l := pow(0.4122214708 * linear.r + 0.5363325363 * linear.g + 0.0514459929 * linear.b, 1.0 / 3.0)
	var m := pow(0.2119034982 * linear.r + 0.6806995451 * linear.g + 0.1073969566 * linear.b, 1.0 / 3.0)
	var s := pow(0.0883024619 * linear.r + 0.2817188376 * linear.g + 0.6299787005 * linear.b, 1.0 / 3.0)
	var light := 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s
	return Vector3(light, 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
		0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s)


func test_party_from_title_to_launch() -> void:
	_hold()
	Saves.data["progress"]["tutorial_done"] = true
	var m := await _menus()
	check(m.host.top() is TitleScreen, "opens on the title")
	await _press(m.host, "accept")
	check(m.host.top() is ModeScreen, "then modes")
	await _press(m.host, "accept")
	check(m.host.top() is PlayersScreen, "then players")
	equal(m.seats.people(), 1, "whoever chose the mode is in")
	await _press(m.host, "accept right accept", 0)
	await _press(m.host, "accept accept")
	check(m.host.top() is MapScreen, "then maps")
	# Up to the options, points to 12, back down, start.
	await _press(m.host, "up up right down down accept")
	equal(Flow.heading, Flow.MATCH, "launches")
	equal(Flow.config.points_target, 12, "option used")
	equal(Flow.config.devices, [KEYS, 0, GameConfig.DEVICE_BOT, GameConfig.DEVICE_BOT] as Array[int], "seats used")
	equal(Flow.config.map_id, &"old_town", "map used")
	equal(int(Saves.data["setup"]["points"]), 12, "choice remembered")
	m.queue_free()
	# Coming back for another map keeps everyone's seat.
	m = await _menus(&"maps")
	check(m.host.top() is MapScreen, "back on maps")
	equal(m.seats.people(), 2, "both still here")
	await _press(m.host, "back back")
	check(m.host.top() is PlayersScreen, "back goes one page at a time")
	m.queue_free()
	_let_go()


func test_every_page_opens_and_closes() -> void:
	_hold()
	var m := await _menus(&"modes")
	for i in 7:
		var list := m.host.top().list
		list.select(i)
		await _press(m.host, "accept")
		check(not m.host.top() is ModeScreen, "row %d opens a page" % i)
		for step in ["up", "down", "left", "right"]:
			await _press(m.host, step)
		await _press(m.host, "back")
		check(m.host.top() is ModeScreen, "row %d comes back" % i)
	m.queue_free()
	_let_go()


func test_rebinding_swaps() -> void:
	_hold()
	Saves.rebind(KEYS, &"fire", KEY_W)
	var b := Saves.bindings_for(KEYS)
	equal(b["fire"], KEY_W, "new key")
	equal(b["accelerate"], KEY_F, "the other action takes the old key")
	Saves.reset_bindings(KEYS)
	equal(Saves.bindings_for(KEYS)["fire"], KEY_F, "reset")
	_let_go()


func test_listening_for_a_key() -> void:
	_hold()
	var m := await _menus(&"modes")
	m.host.push(ControlsScreen.new())
	m.host.top().list.select(6)
	await _press(m.host, "accept")
	var e := InputEventKey.new()
	e.physical_keycode = KEY_G
	e.pressed = true
	m.host.input._input(e)
	equal(Saves.bindings_for(KEYS)["fire"], KEY_G, "the pressed key is bound")
	check(not m.host.input.raw.is_valid(), "stopped listening")
	m.queue_free()
	_let_go()


func test_held_direction_repeats() -> void:
	var i := MenuInput.new()
	add_child(i)
	i.set_process(false)
	var got: Array = []
	i.pressed.connect(func(a: StringName, d: int) -> void: got.append([a, d]))
	var e := InputEventJoypadMotion.new()
	e.device = 3
	e.axis = JOY_AXIS_LEFT_Y
	e.axis_value = 0.9
	i._input(e)
	i._process(0.3)
	equal(got, [[&"down", 3]], "one step at first")
	i._process(0.1)
	i._process(0.12)
	equal(got.size(), 3, "then it repeats")
	e.axis_value = 0.0
	i._input(e)
	i._process(1.0)
	equal(got.size(), 3, "until let go")
	i.queue_free()


func _match_scene(devices: Array[int]) -> Node:
	var c := GameConfig.new()
	c.devices = devices
	Flow.config = c
	var scene: Node = (load(Flow.MATCH) as PackedScene).instantiate()
	add_child(scene)
	for i in 4:
		await get_tree().physics_frame
	return scene


func test_lost_controller() -> void:
	_hold()
	var bot := GameConfig.DEVICE_BOT
	var scene := await _match_scene([0, 1, bot, bot])
	var pause: PauseMenu = scene.get_node("PauseMenu")
	pause._on_pad(5, false)
	check(not get_tree().paused, "a spare controller does not matter")
	pause._on_pad(1, false)
	check(get_tree().paused and pause.host.top() is PadLostScreen, "pauses and says so")
	await _press(pause.host, "accept", 0)
	equal(scene.runner.config.devices[1], 1, "P1 cannot take P2's car as well")
	await _press(pause.host, "back", 0)
	check(get_tree().paused, "back does not skip it")
	pause._on_pad(1, true)
	check(pause.host.top() is PauseScreen, "back again: normal pause menu")
	await _press(pause.host, "accept", 0)
	check(not get_tree().paused, "and on we go")
	pause._on_pad(1, false)
	await _press(pause.host, "accept", KEYS)
	equal(scene.runner.config.devices[1], KEYS, "a free device takes over")
	equal(scene.runner.drivers[1].device, KEYS, "and drives")
	pause.resume()
	pause._on_pad(0, false)
	await _press(pause.host, "down accept", KEYS)
	equal(scene.runner.config.devices[0], bot, "or a bot does")
	check(scene.runner.drivers[0] is BotDriver, "really")
	get_tree().paused = false
	scene.queue_free()
	await get_tree().physics_frame
	_let_go()


func test_results_offer_what_comes_next() -> void:
	_hold()
	var bot := GameConfig.DEVICE_BOT
	var scene := await _match_scene([KEYS, bot, bot, bot])
	var pause: PauseMenu = scene.get_node("PauseMenu")
	scene.runner.finished.emit({
		"mode": &"party", "map_id": &"old_town", "winner": 2, "points": PackedInt32Array([5, 3, 8, 8])
	})
	for i in 110:
		await get_tree().process_frame
	check(pause.host.top() is ResultsScreen, "results show")
	await _press(pause.host, "back down accept")
	equal(Flow.heading, Flow.MENUS, "pick another map")
	equal(Flow.screen, &"maps", "on the right page")
	Flow.config = null
	await _press(pause.host, "up accept")
	equal(Flow.heading, Flow.MATCH, "play again")
	equal(Flow.config.devices[0], KEYS, "same people")
	scene.queue_free()
	await get_tree().physics_frame
	_let_go()
