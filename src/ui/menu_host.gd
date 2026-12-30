class_name MenuHost
extends Control
## Holds a stack of MenuScreens, feeds them input and draws the button hints. Used by the
## main menus and by the pause menu, so settings look and work the same in both.

signal emptied
signal shown(screen: MenuScreen)

var input := MenuInput.new()
var stack: Array[MenuScreen] = []

var _hints: HBoxContainer
var _hint_box: PanelContainer
var _hint_text := ""


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	add_child(input)
	input.pressed.connect(_on_pressed)
	_hints = UiStyle.row(26)
	_hint_box = UiStyle.panel(UiStyle.SLAB, 14, 8)
	_hint_box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_hint_box.offset_left = 112
	_hint_box.offset_top = -92
	_hint_box.add_child(_hints)
	add_child(_hint_box)


func top() -> MenuScreen:
	return stack.back() if not stack.is_empty() else null


## `quiet` pages are put on the stack to go back to, without being shown first.
func push(screen: MenuScreen, quiet := false) -> void:
	if top():
		top().hide()
	screen.host = self
	stack.append(screen)
	add_child(screen)
	move_child(_hint_box, -1)
	if quiet:
		screen.hide()
	else:
		_show_top()


func pop() -> void:
	var gone: MenuScreen = stack.pop_back()
	gone.queue_free()
	if stack.is_empty():
		_hint_box.hide()
		emptied.emit()
	else:
		_show_top()


func clear() -> void:
	for s in stack:
		s.queue_free()
	stack.clear()


func _show_top() -> void:
	input.release_all()
	var s := top()
	s.show()
	s.rebuild()
	_hint_box.show()
	shown.emit(s)


func _on_pressed(action: StringName, device: int) -> void:
	var s := top()
	if s == null or s.nav(action, device):
		return
	if action == &"back":
		UiStyle.sound(&"ui_back")
		pop()


func _process(_dt: float) -> void:
	var s := top()
	if s == null:
		return
	var pad := input.last_device >= 0
	var ok := "A" if pad else ("Enter" if input.last_device == HumanDriver.DEVICE_KEYBOARD_2 else "Space")
	var no := "B" if pad else ("Backspace" if input.last_device == HumanDriver.DEVICE_KEYBOARD_2 else "Esc")
	var now := "%s|%s|%s|%s" % [ok, s.accept_hint, no, s.back_hint]
	if now == _hint_text:
		return
	_hint_text = now
	# Shrink to the new words once they are in.
	_hint_box.reset_size.call_deferred()
	for c in _hints.get_children():
		_hints.remove_child(c)
		c.queue_free()
	for pair: Array in [[ok, s.accept_hint], [no, s.back_hint]]:
		if pair[1] == "":
			continue
		var h := UiStyle.row(10)
		var key := UiStyle.panel(UiStyle.PAPER, 12, 2)
		key.add_child(UiStyle.label(pair[0], 22, UiStyle.INK))
		key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(key)
		var words := UiStyle.label(pair[1], 24)
		h.add_child(words)
		_hints.add_child(h)
