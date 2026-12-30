extends Node
## Starts the real game and plays through it by button press, with real scene changes:
## title, party match, pause, back to the menus. Run by tests/smoke.tscn in CI.

var _host: MenuHost


func _ready() -> void:
	Saves.path = "user://smoke.json"
	_play.call_deferred()


func _play() -> void:
	# Out of the current scene, so changing scenes leaves this running.
	reparent(get_tree().root)
	get_tree().current_scene = null
	Flow.to_menus()
	await _until(func() -> bool: return _menus() != null, "the menus open")
	_host = _menus().host
	_host.top().nav(&"accept", -1)
	_host.top().list.select(0)
	for i in 4:
		_host.input.pressed.emit(&"accept", -1)
		await get_tree().process_frame
	await _until(func() -> bool: return _pause() != null, "a match starts")
	var runner := _pause().runner
	await _until(func() -> bool: return runner.phase == MatchRunner.Phase.RACING, "racing begins")
	_pause().open(PauseScreen.new())
	_pause().host.input.pressed.emit(&"up", -1)
	_pause().host.input.pressed.emit(&"accept", -1)
	await _until(func() -> bool: return _menus() != null, "and back to the menus")
	print("smoke test passed")
	get_tree().quit(0)


func _menus() -> Menus:
	var m := get_tree().current_scene as Menus
	return m if m and m.host.top() else null


func _pause() -> PauseMenu:
	var s := get_tree().current_scene
	return s.get_node_or_null(^"PauseMenu") if s else null


func _until(done: Callable, what: String) -> void:
	for i in 1200:
		if done.call():
			print("ok   ", what)
			return
		await get_tree().process_frame
	printerr("FAIL ", what)
	get_tree().quit(1)
	await get_tree().create_timer(60.0).timeout
