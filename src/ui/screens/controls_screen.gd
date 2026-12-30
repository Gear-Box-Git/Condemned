class_name ControlsScreen
extends MenuScreen
## Remapping. Pick a device, pick an action, press the new button. If that button is
## already used the two actions swap, so nothing is ever left without a button.

const DEVICES: Array[int] = [HumanDriver.DEVICE_KEYBOARD, HumanDriver.DEVICE_KEYBOARD_2, 0]
const TITLES: Array[String] = ["Keyboard left", "Keyboard right", "Controllers"]
const WAIT := 5.0

var _device := 0
var _waiting: StringName = &""
var _left := 0.0
var _note: Label


func _init() -> void:
	super()
	view = &"far"
	accept_hint = "Change"


func build() -> void:
	if host.input.last_device >= 0 and _note == null:
		_device = 2
	var box := slab("Buttons and keys", 860.0)
	list = MenuList.new(860.0, 30)
	box.add_child(list)
	list.choice("Device", [0, 1, 2], TITLES, _device, func(v: int) -> void:
		_device = v
		_refresh())
	for action in HumanDriver.ACTIONS:
		var r := list.choice(KeyNames.ACTIONS[action], [0], [""], 0, Callable())
		r.set_meta(&"action", action)
	list.button("Put back the standard buttons", func() -> void:
		Saves.reset_bindings(DEVICES[_device])
		_refresh())
	_note = UiStyle.text("", 24, 820.0, UiStyle.SOFT)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 20)
	pad.add_theme_constant_override("margin_top", 10)
	pad.add_child(_note)
	box.add_child(pad)
	_refresh()


func _refresh() -> void:
	for r in list.rows:
		if r.has_meta(&"action"):
			var action: StringName = r.get_meta(&"action")
			var words := KeyNames.text(DEVICES[_device], action)
			if action == _waiting:
				words = "Press one"
			r.titles = [words]
			r.refresh(0)
	_note.text = "Menu buttons never change, so you can always get back here."


func nav(action: StringName, _from: int) -> bool:
	var r := list.selected()
	if r.has_meta(&"action"):
		if action == &"accept":
			_listen(r.get_meta(&"action"))
			return true
		if action in [&"left", &"right"]:
			return true
	return list.nav(action)


func _listen(action: StringName) -> void:
	_waiting = action
	_left = WAIT
	UiStyle.sound(&"ui_accept")
	host.input.release_all()
	host.input.raw = _on_raw
	_refresh()


func _on_raw(event: InputEvent) -> void:
	# The press that opened this is still being let go; only new presses count.
	var pad := _device == 2
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE and _waiting != &"pause":
			_stop()
		elif not pad:
			_take(event.physical_keycode)
	elif event is InputEventJoypadButton and event.pressed and pad:
		_take(event.button_index)
	elif event is InputEventJoypadMotion and pad and absf(event.axis_value) > 0.7:
		_take((100 if event.axis_value > 0.0 else 200) + event.axis)


func _take(code: int) -> void:
	Saves.rebind(DEVICES[_device], _waiting, code)
	UiStyle.sound(&"ui_choose")
	_stop()


func _stop() -> void:
	_waiting = &""
	host.input.raw = Callable()
	_refresh()


func _process(dt: float) -> void:
	if _waiting == &"":
		return
	_left -= dt
	_note.text = "Press the new button for \"%s\". Waiting %d" % [KeyNames.ACTIONS[_waiting], ceili(_left)]
	if _left <= 0.0:
		_stop()


func _exit_tree() -> void:
	if _waiting != &"":
		host.input.raw = Callable()
