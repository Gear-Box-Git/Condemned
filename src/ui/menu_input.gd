class_name MenuInput
extends Node
## Turns every keyboard and controller into the same few menu actions, and says which
## device they came from. Held directions repeat. Menu keys are fixed, so a bad binding
## can never lock anyone out.

signal pressed(action: StringName, device: int)

const REPEAT_AFTER := 0.38
const REPEAT_EVERY := 0.11
const STICK_ON := 0.6
const STICK_OFF := 0.4
const KEYS := {
	KEY_W: [&"up", -1], KEY_S: [&"down", -1], KEY_A: [&"left", -1], KEY_D: [&"right", -1],
	KEY_SPACE: [&"accept", -1], KEY_F: [&"accept", -1], KEY_ESCAPE: [&"back", -1], KEY_Q: [&"back", -1],
	KEY_UP: [&"up", -2], KEY_DOWN: [&"down", -2], KEY_LEFT: [&"left", -2], KEY_RIGHT: [&"right", -2],
	KEY_ENTER: [&"accept", -2], KEY_KP_ENTER: [&"accept", -2], KEY_BACKSPACE: [&"back", -2]
}
const PAD := {
	JOY_BUTTON_DPAD_UP: &"up", JOY_BUTTON_DPAD_DOWN: &"down", JOY_BUTTON_DPAD_LEFT: &"left",
	JOY_BUTTON_DPAD_RIGHT: &"right", JOY_BUTTON_A: &"accept", JOY_BUTTON_START: &"accept", JOY_BUTTON_B: &"back"
}
const DIRECTIONS: Array[StringName] = [&"up", &"down", &"left", &"right"]

## Set while listening for a new binding: gets every raw event instead.
var raw := Callable()
## Last device used, for showing the right button names.
var last_device := HumanDriver.DEVICE_KEYBOARD

## device -> [action, seconds until it repeats]
var _held := {}
## [device, axis] -> -1, 0 or 1
var _stick := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _input(event: InputEvent) -> void:
	if raw.is_valid():
		if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
			raw.call(event)
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey:
		var key := event as InputEventKey
		var code := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
		if KEYS.has(code) and not key.echo:
			_change(KEYS[code][0], KEYS[code][1], key.pressed)
			get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton:
		if PAD.has(event.button_index):
			_change(PAD[event.button_index], event.device, event.pressed)
	elif event is InputEventJoypadMotion and event.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		_on_stick(event)


func _on_stick(event: InputEventJoypadMotion) -> void:
	var key := [event.device, event.axis]
	var was: int = _stick.get(key, 0)
	var now := was
	if absf(event.axis_value) > STICK_ON:
		now = int(signf(event.axis_value))
	elif absf(event.axis_value) < STICK_OFF:
		now = 0
	if now == was:
		return
	_stick[key] = now
	var names: Array = [&"left", &"right"] if event.axis == JOY_AXIS_LEFT_X else [&"up", &"down"]
	if was != 0:
		_change(names[(was + 1) / 2], event.device, false)
	if now != 0:
		_change(names[(now + 1) / 2], event.device, true)


func _change(action: StringName, device: int, down: bool) -> void:
	if not down:
		if _held.has(device) and _held[device][0] == action:
			_held.erase(device)
		return
	last_device = device
	if action in DIRECTIONS:
		_held[device] = [action, REPEAT_AFTER]
	pressed.emit(action, device)


## Forget held buttons, so a press never carries over into the next screen.
func release_all() -> void:
	_held.clear()


func _process(dt: float) -> void:
	if raw.is_valid():
		return
	for device: int in _held.keys():
		var h: Array = _held[device]
		h[1] -= dt
		if h[1] <= 0.0:
			h[1] = REPEAT_EVERY
			pressed.emit(h[0], device)
