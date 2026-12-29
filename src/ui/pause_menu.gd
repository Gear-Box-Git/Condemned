class_name PauseMenu
extends CanvasLayer
## Everything that stops a match: the pause button, a lost controller, the game losing
## focus, and the results at the end. Keeps running while the tree is paused.

var runner: MatchRunner
var hud: CanvasLayer
## Copy of what was launched, for "Restart" and "Play again".
var again: GameConfig
var host := MenuHost.new()
## Players whose controller is gone.
var lost: Array[int] = []
var over := false

var _dim: ColorRect
var _was_down := true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	_dim = ColorRect.new()
	_dim.color = Color(0.04, 0.045, 0.05, 0.55)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_dim)
	add_child(host)
	host.emptied.connect(resume)
	host.input.set_process_input(false)
	hide()
	Input.joy_connection_changed.connect(_on_pad)
	runner.finished.connect(_on_finished)


func is_open() -> bool:
	return visible


func open(screen: MenuScreen) -> void:
	host.clear()
	_was_down = true
	show()
	host.input.set_process_input(true)
	get_tree().paused = true
	hud.hide()
	Rumble.stop_all()
	host.push(screen)


func resume() -> void:
	if not lost.is_empty():
		open(PadLostScreen.new())
		return
	host.clear()
	host.input.release_all()
	host.input.set_process_input(false)
	hide()
	hud.show()
	_was_down = true
	get_tree().paused = false


func _process(_dt: float) -> void:
	var down := Input.is_physical_key_pressed(KEY_ESCAPE)
	for p in runner.drivers.size():
		if runner.drivers[p] is HumanDriver and runner.drivers[p].strength(&"pause") > 0.5:
			down = true
	# Escape closes the menu too; wait for a fresh press before opening again.
	if down and not _was_down and not visible and not over:
		UiStyle.sound(&"ui_pause")
		open(PauseScreen.new())
	_was_down = down


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and runner and not visible and not over:
		if _anyone_playing() and OS.get_cmdline_user_args().is_empty():
			open(PauseScreen.new())


func _anyone_playing() -> bool:
	return runner.config.devices.any(func(d: int) -> bool: return d >= HumanDriver.DEVICE_KEYBOARD_2)


# Controllers


func _on_pad(device: int, connected: bool) -> void:
	if over:
		return
	var p := runner.config.devices.find(device)
	if p < 0:
		return
	if not connected and not lost.has(p):
		lost.append(p)
		if host.top() is PadLostScreen:
			host.top().rebuild()
		else:
			open(PadLostScreen.new())
	elif connected and lost.has(p):
		found(p)


## Player `p` can drive again. Shows the pause menu so nobody is thrown straight in.
func found(p: int) -> void:
	lost.erase(p)
	if lost.is_empty():
		open(PauseScreen.new())
	else:
		host.top().rebuild()


## Give a lost player's car to another device, or to a bot.
func hand_over(p: int, device: int) -> void:
	runner.set_driver(p, device)
	again.devices[p] = device
	found(p)


# End of the match


func _on_finished(result: Dictionary) -> void:
	if over:
		return
	over = true
	if Flow.cup:
		Flow.cup.record(result)
	# Let the winning moment play before covering it.
	await get_tree().create_timer(1.6, true).timeout
	if visible:
		host.clear()
	hud.hide()
	runner.process_mode = Node.PROCESS_MODE_DISABLED
	Rumble.stop_all()
	var page := ResultsScreen.new()
	page.result = result
	show()
	host.input.set_process_input(true)
	host.push(page)
