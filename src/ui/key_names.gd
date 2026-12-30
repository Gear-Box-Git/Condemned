class_name KeyNames
extends RefCounted
## What a binding is called on screen: "W", "RT", "Left stick right".

const ACTIONS := {
	&"accelerate": "Accelerate", &"brake": "Brake and reverse", &"left": "Steer left",
	&"right": "Steer right", &"handbrake": "Handbrake", &"fire": "Fire weapon",
	&"look_back": "Look back", &"pause": "Pause"
}
const BUTTONS := {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_BACK: "Back", JOY_BUTTON_START: "Start", JOY_BUTTON_LEFT_STICK: "L3",
	JOY_BUTTON_RIGHT_STICK: "R3", JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_DPAD_UP: "D-pad up", JOY_BUTTON_DPAD_DOWN: "D-pad down",
	JOY_BUTTON_DPAD_LEFT: "D-pad left", JOY_BUTTON_DPAD_RIGHT: "D-pad right"
}
const AXES := {
	JOY_AXIS_LEFT_X: ["Left stick right", "Left stick left"], JOY_AXIS_LEFT_Y: ["Left stick down", "Left stick up"],
	JOY_AXIS_RIGHT_X: ["Right stick right", "Right stick left"],
	JOY_AXIS_RIGHT_Y: ["Right stick down", "Right stick up"],
	JOY_AXIS_TRIGGER_LEFT: ["LT", "LT"], JOY_AXIS_TRIGGER_RIGHT: ["RT", "RT"]
}


## The control `device` uses for `action` right now.
static func text(device: int, action: StringName) -> String:
	return of_code(device, int(Saves.bindings_for(device).get(String(action), -1)))


static func of_code(device: int, code: int) -> String:
	if code < 0:
		return "Not set"
	if device < 0:
		var key := code as Key
		# Bindings are places on the keyboard; show what this layout prints there.
		if DisplayServer.get_name() != "headless":
			key = DisplayServer.keyboard_get_keycode_from_physical(key)
		return OS.get_keycode_string(key)
	if code >= 200:
		return AXES[code - 200][1] if AXES.has(code - 200) else "Axis %d -" % (code - 200)
	if code >= 100:
		return AXES[code - 100][0] if AXES.has(code - 100) else "Axis %d +" % (code - 100)
	return BUTTONS.get(code, "Button %d" % code)


static func device_name(device: int) -> String:
	match device:
		HumanDriver.DEVICE_KEYBOARD:
			return "Keyboard left"
		HumanDriver.DEVICE_KEYBOARD_2:
			return "Keyboard right"
		GameConfig.DEVICE_BOT:
			return "Bot"
		GameConfig.DEVICE_EMPTY:
			return "Empty"
	if device <= Net.REMOTE:
		return Net.seat_name(device)
	return "Controller %d" % (device + 1)
