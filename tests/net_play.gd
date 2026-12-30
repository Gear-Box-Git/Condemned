extends Node
## Two or more copies of the real game play each other over real sockets, by button press.
## Started by tests/net_play.sh, one copy per role:
##   godot --headless tests/net_play.tscn -- host|guest OUT.json guests=N place=ID points=N
## Each copy writes what it saw. The script then checks that everyone saw the same match.

var _role := ""
var _out := ""
var _opt := {
	"guests": "1",
	"place": "old_town",
	"points": "4",
	"cracked": "2",
	"quit": "",
	"name": "",
	"game": "Host",
	"pause": "",
	"hurry": "25",
	"car": "",
}
var _seen := {"downs": [], "rounds": [], "events": [], "kinds": {}}
var _runner: MatchRunner
var _clock := 0.0


## Steers a person's car like a bot would, through the same door as a keyboard.
class Hand:
	extends RefCounted
	var bot: BotDriver
	var runner: MatchRunner

	func poll(into: CarInput) -> void:
		var car := bot.car
		if car.out:
			# Pick whatever is offered after a moment.
			into.clear()
			into.fire = Engine.get_physics_frames() % 60 > 50
			into.steer = sin(Engine.get_physics_frames() * 0.03) * 0.5
			return
		bot.poll(into, runner.live().filter(func(c: Car) -> bool: return c != car), 1.0 / 60.0)


func _ready() -> void:
	Engine.max_fps = 60
	var args := OS.get_cmdline_user_args()
	_role = args[0]
	_out = args[1]
	for a in args.slice(2):
		var kv := a.split("=")
		_opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	Saves.path = "user://net_%s_%d.json" % [_role, OS.get_process_id()]
	Saves.data["progress"]["net_name"] = _opt.name if _opt.name != "" else _role.capitalize()
	Net.notice.connect(func(text: String) -> void: _seen.events.append(text))
	_play.call_deferred()


func _process(dt: float) -> void:
	_clock += dt
	if _clock > float(_opt.get("limit", 420)):
		_fail("took too long")


func _physics_process(_dt: float) -> void:
	if _runner and is_instance_valid(_runner) and not get_tree().paused:
		_seen["last_tick"] = _tick()
		# Everything that lay on the road or flew about, by kind.
		for node in get_tree().get_nodes_in_group(NetProps.GROUP):
			if not node.has_meta(&"counted") and _runner.is_ancestor_of(node):
				node.set_meta(&"counted", true)
				var kind := String(node.call(&"net_kind"))
				_seen.kinds[kind] = _seen.kinds.get(kind, 0) + 1


func _play() -> void:
	reparent(get_tree().root)
	get_tree().current_scene = null
	if _opt.has("lobby"):
		Net.closed.connect(func(why: String) -> void:
			if why != "":
				print("%5.1f %s: closed: %s" % [_clock, _role, why])
				get_tree().quit(0))
	Flow.show_menus(&"online")
	await _until(func() -> bool: return _top() is OnlineScreen, "the online page")
	if _role == "host":
		await _host()
	else:
		await _join()
	if _opt.has("lobby"):
		# Only seeing whether people find each other.
		_seen["names"] = Net.names.values()
		_save()
		await get_tree().create_timer(1.0).timeout
		get_tree().quit(0)
		return
	await _until(func() -> bool: return _pause() != null, "the match scene")
	_runner = _pause().runner
	_seen["cars"] = _runner.cars.map(func(c: Car) -> String: return "%s %s" % [c.spec.id, c.visual.get_child_count() > 0])
	for p in 4:
		if _runner.config.is_local(p):
			var hand := Hand.new()
			hand.runner = _runner
			hand.bot = BotDriver.new(_runner.cars[p], _runner.map, 1, 100 + p)
			_runner.drivers[p] = hand
	for i in 3:
		_runner.rules.charges[i] = int(_opt.cracked)
		_runner.map.pieces[i].set_charges(int(_opt.cracked), false)
	Bus.round_started.connect(func(n: int, _d: bool) -> void: _seen.rounds.append(n))
	Bus.piece_down.connect(func(i: int) -> void: _seen.downs.append([i, _tick()]))
	if _role == "host":
		# Start each round late in its forty seconds, to be done sooner.
		Bus.racing_started.connect(func() -> void: _runner.clock = float(_opt.hurry))
	_runner.finished.connect(func(r: Dictionary) -> void:
		_seen["result"] = r
		_seen["charges"] = Array(_runner.rules.charges)
		_seen["mask"] = _runner.rules.fallen_mask())
	await _until(func() -> bool: return _runner.phase == MatchRunner.Phase.RACING, "racing")
	if _opt.pause != "":
		await get_tree().create_timer(3.0).timeout
		await _try_pause()
	if _opt.quit != "":
		await get_tree().create_timer(float(_opt.quit)).timeout
		print(_role, " quits")
		Net.leave()
		_save()
		get_tree().quit(0)
		return
	await _until(func() -> bool: return _seen.has("result") or _top() is OnlineScreen, "the end")
	if not is_instance_valid(_runner):
		# The host went away under us.
		_seen["words"] = Flow.net_words
		_save()
		get_tree().quit(0)
		return
	if _runner is GuestRunner:
		var e: PackedFloat32Array = _runner.errors
		e.sort()
		_seen["error"] = [e[e.size() / 2], e[e.size() * 95 / 100], e[-1], _runner.snaps, e.size()]
	_seen["scores"] = Array(_runner.rules.points)
	_seen["words"] = Flow.net_words
	_save()
	await get_tree().create_timer(3.0).timeout
	if _role == "host":
		Flow.to_menus()
	if _seen.has("result"):
		await _until(func() -> bool: return _top() is LobbyScreen, "back in the lobby")
	get_tree().quit(0)


func _host() -> void:
	if _opt.has("online"):
		_top().list.select(1)
	_press("accept")
	await _until(func() -> bool: return _top() is LobbyScreen, "the lobby")
	if _opt.has("online"):
		var f := FileAccess.open(_opt.online, FileAccess.WRITE)
		f.store_string(Room.pretty(Net.room.code))
		f.close()
	await _until(func() -> bool: return Net.names.size() == int(_opt.guests) + 1, "guests")
	if _opt.has("lobby"):
		return
	await _until(func() -> bool: return Net.seats.people() == int(_opt.guests) + 1, "their seats")
	_pick_car()
	_press("accept")
	await _until(Net.seats.all_ready, "everyone ready")
	_press("accept")
	await _until(func() -> bool: return _top() is MapScreen, "the map page")
	var menus := get_tree().current_scene as Menus
	menus.draft.points_target = int(_opt.points)
	_top()._focus_maps(GameMap.IDS.find(StringName(_opt.place)))
	_press("accept")


func _join() -> void:
	if _opt.has("online"):
		var file: String = _opt.online
		await _until(func() -> bool: return FileAccess.file_exists(file), "a code")
		await get_tree().create_timer(0.3).timeout
		_top()._enter(FileAccess.get_file_as_string(file).to_lower())
	else:
		await _pick_from_list()
	await _until(func() -> bool: return _top() is LobbyScreen, "the lobby")
	await _until(func() -> bool: return Net.names.size() > 1, "names")
	if _opt.has("watch") or _opt.has("lobby"):
		return
	_press("accept")
	await _until(func() -> bool: return Net.seats.any_here(), "a seat")
	_pick_car()
	_press("accept")


## Presses right until the wanted car shows, or once when any will do.
func _pick_car() -> void:
	var seat := Net.seats.device.find_custom(func(d: int) -> bool: return d > GameConfig.DEVICE_EMPTY)
	_press("right")
	for i in CarSpec.ids().size():
		if _opt.car != "" and Net.seats.car[seat] != StringName(_opt.car):
			_press("right")
	_seen["picked"] = [seat, String(Net.seats.car[seat])]


func _pick_from_list() -> void:
	await _until(func() -> bool: return _row() >= 0, "the game on the network")
	_top().list.select(_row())
	_press("accept")


## The line of the game we want: other tests may be hosting on this network too.
func _row() -> int:
	for i in _top().list.rows.size():
		var key: Variant = _top().list.rows[i].get_meta(&"key", "")
		if key is int and Net.finder.games.has(key) and Net.finder.games[key].name == _opt.game:
			return i
	return -1


func _try_pause() -> void:
	_pause().open(PauseScreen.new())
	await get_tree().create_timer(1.0).timeout
	_seen["paused_at"] = _tick()
	await get_tree().create_timer(1.0).timeout
	_pause().resume()


func _press(action: String) -> void:
	(get_tree().current_scene as Menus).host.input.pressed.emit(StringName(action), -1)


func _tick() -> int:
	return _runner.tick if _runner is GuestRunner else (_runner.link.tick if _runner.link else 0)


func _top() -> MenuScreen:
	var m := get_tree().current_scene as Menus
	return m.host.top() if m else null


func _pause() -> PauseMenu:
	var s := get_tree().current_scene
	return s.get_node_or_null(^"PauseMenu") if s else null


func _save() -> void:
	var f := FileAccess.open(_out, FileAccess.WRITE)
	f.store_string(JSON.stringify(_seen))
	f.close()


func _until(done: Callable, what: String) -> void:
	while not done.call():
		await get_tree().process_frame
	print("%5.1f %s: %s" % [_clock, _role, what])


func _fail(why: String) -> void:
	printerr("FAIL %s: %s" % [_role, why])
	set_process(false)
	_save()
	get_tree().quit(1)
