class_name HumanDriver
extends RefCounted
## Reads one player's device. Bindings are per device kind and live in the save file.

const DEVICE_KEYBOARD := -1
const DEVICE_KEYBOARD_2 := -2
const DEAD_ZONE := 0.18

const ACTIONS: Array[StringName] = [
	&"accelerate", &"brake", &"left", &"right", &"handbrake", &"fire", &"look_back", &"pause"
]
const DEFAULT_KEYS := {
	"accelerate": KEY_W, "brake": KEY_S, "left": KEY_A, "right": KEY_D,
	"handbrake": KEY_SPACE, "fire": KEY_F, "look_back": KEY_Q, "pause": KEY_ESCAPE
}
const DEFAULT_KEYS_2 := {
	"accelerate": KEY_UP, "brake": KEY_DOWN, "left": KEY_LEFT, "right": KEY_RIGHT,
	"handbrake": KEY_CTRL, "fire": KEY_ENTER, "look_back": KEY_SHIFT, "pause": KEY_P
}
## Buttons are 0 and up; axes are stored as 100 + axis (positive) or 200 + axis (negative).
const DEFAULT_PAD := {
	"accelerate": 100 + JOY_AXIS_TRIGGER_RIGHT, "brake": 100 + JOY_AXIS_TRIGGER_LEFT,
	"left": 200 + JOY_AXIS_LEFT_X, "right": 100 + JOY_AXIS_LEFT_X,
	"handbrake": JOY_BUTTON_A, "fire": JOY_BUTTON_X, "look_back": JOY_BUTTON_Y,
	"pause": JOY_BUTTON_START
}

var device := DEVICE_KEYBOARD
var bindings := {}


func _init(device_id: int) -> void:
	device = device_id
	bindings = Saves.bindings_for(device_id)


static func default_bindings(device_id: int) -> Dictionary:
	match device_id:
		DEVICE_KEYBOARD:
			return DEFAULT_KEYS.duplicate()
		DEVICE_KEYBOARD_2:
			return DEFAULT_KEYS_2.duplicate()
	return DEFAULT_PAD.duplicate()


func strength(action: StringName) -> float:
	var code: int = bindings.get(String(action), -1)
	if code < 0:
		return 0.0
	if device < 0:
		return 1.0 if Input.is_physical_key_pressed(code as Key) else 0.0
	if code >= 200:
		return _axis(-Input.get_joy_axis(device, (code - 200) as JoyAxis))
	if code >= 100:
		return _axis(Input.get_joy_axis(device, (code - 100) as JoyAxis))
	return 1.0 if Input.is_joy_button_pressed(device, code as JoyButton) else 0.0


static func _axis(v: float) -> float:
	return clampf((v - DEAD_ZONE) / (1.0 - DEAD_ZONE), 0.0, 1.0)


func poll(into: CarInput) -> void:
	into.throttle = strength(&"accelerate")
	into.brake = strength(&"brake")
	var steer := strength(&"right") - strength(&"left")
	# Softer near the middle on a stick; keys are always full.
	into.steer = steer if device < 0 else signf(steer) * pow(absf(steer), 1.35)
	into.handbrake = strength(&"handbrake") > 0.5
	into.fire = strength(&"fire") > 0.5
	into.look_back = strength(&"look_back") > 0.5


func is_connected_now() -> bool:
	return device < 0 or Input.get_connected_joypads().has(device)
