class_name TextScreen
extends MenuScreen
## Type a short text. A real keyboard just types; a controller picks letters from the grid.

const KEYS := ["ABCDEFGHIJ", "KLMNOPQRST", "UVWXYZ -'.", "0123456789"]

var title := ""
var value := ""
var most := 16
var help := ""
var done := Callable()
## Letters allowed; empty means any.
var allowed := ""

var _field: Label
var _cells: Array[PanelContainer] = []
var _at := Vector2i.ZERO


static func make(heading: String, text: String, length: int, about: String, then: Callable) -> TextScreen:
	var s := TextScreen.new()
	s.title = heading
	s.value = text
	s.most = length
	s.help = about
	s.done = then
	return s


func _init() -> void:
	super()
	view = &"far"
	accept_hint = "Done"


func build() -> void:
	var box := slab(title, 860.0)
	var field := UiStyle.panel(UiStyle.PAPER, 20, 6)
	_field = UiStyle.label("", 44, UiStyle.INK)
	field.add_child(_field)
	box.add_child(field)
	_cells.clear()
	for row: String in KEYS:
		var line := UiStyle.row(6)
		box.add_child(line)
		for letter in row:
			line.add_child(_cell("space" if letter == " " else letter, 74.0))
	var last := UiStyle.row(6)
	box.add_child(last)
	last.add_child(_cell("Delete", 234.0))
	last.add_child(_cell("Done", 234.0))
	box.add_child(UiStyle.text(help, 24, 820.0, UiStyle.SOFT))
	host.input.raw = _on_raw
	_show()


func _cell(words: String, width: float) -> PanelContainer:
	var c := UiStyle.panel(UiStyle.SLAB_LIGHT, 4, 6)
	c.custom_minimum_size.x = width
	var l := UiStyle.label(words, 22 if words.length() > 1 else 28)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(l)
	_cells.append(c)
	return c


func _show() -> void:
	_field.text = value + "|"
	var on := _at.y * 10 + _at.x
	for i in _cells.size():
		_cells[i].add_theme_stylebox_override(
			"panel", UiStyle.chip(UiStyle.PAPER if i == on else UiStyle.SLAB_LIGHT, 8, 4, 6)
		)
		_cells[i].get_child(0).add_theme_color_override("font_color", UiStyle.INK if i == on else UiStyle.PAPER)


func _exit_tree() -> void:
	host.input.raw = Callable()


func _on_raw(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		_on_key(event)
	elif event is InputEventJoypadButton and event.pressed:
		host.input.last_device = event.device
		var action: StringName = MenuInput.PAD.get(event.button_index, &"")
		if event.button_index == JOY_BUTTON_X:
			_erase()
		elif action != &"":
			nav(action, event.device)
	elif event is InputEventJoypadMotion:
		_on_stick(event)


func _on_stick(event: InputEventJoypadMotion) -> void:
	if not event.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		return
	var key := "stick%d" % event.axis
	var now := 0 if absf(event.axis_value) < 0.5 else int(signf(event.axis_value))
	if now != get_meta(key, 0):
		set_meta(key, now)
		if now != 0:
			nav([[&"left", &"right"], [&"up", &"down"]][event.axis][(now + 1) / 2], event.device)


func _on_key(event: InputEventKey) -> void:
	match event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode:
		KEY_ENTER, KEY_KP_ENTER:
			_finish()
		KEY_ESCAPE:
			_cancel()
		KEY_BACKSPACE:
			_erase()
		KEY_LEFT:
			nav(&"left", -1)
		KEY_RIGHT:
			nav(&"right", -1)
		KEY_UP:
			nav(&"up", -1)
		KEY_DOWN:
			nav(&"down", -1)
		KEY_V when event.ctrl_pressed or event.meta_pressed:
			for letter in DisplayServer.clipboard_get().strip_edges().left(most * 2):
				_put(letter)
		_:
			if event.unicode >= 32 and not event.ctrl_pressed:
				_put(String.chr(event.unicode))


func _put(letter: String) -> void:
	if allowed != "":
		letter = letter.to_upper()
		if not allowed.contains(letter):
			return
	if value.length() < most:
		value += letter
		UiStyle.sound(&"ui_move")
	_show()


func _erase() -> void:
	value = value.left(-1)
	UiStyle.sound(&"ui_move")
	_show()


func _finish() -> void:
	if value.strip_edges() == "":
		UiStyle.sound(&"ui_error")
		return
	UiStyle.sound(&"ui_accept")
	var then := done
	var text := value.strip_edges()
	host.pop()
	then.call(text)


func _cancel() -> void:
	UiStyle.sound(&"ui_back")
	host.pop()


func nav(action: StringName, _device: int) -> bool:
	match action:
		&"left", &"right":
			var wide := 10 if _at.y < KEYS.size() else 2
			_at.x = posmod(_at.x + (1 if action == &"right" else -1), wide)
		&"up", &"down":
			_at.y = posmod(_at.y + (1 if action == &"down" else -1), KEYS.size() + 1)
			if _at.y == KEYS.size():
				_at.x = mini(_at.x / 5, 1)
		&"accept":
			if _at.y < KEYS.size():
				_put(KEYS[_at.y][_at.x])
			elif _at.x == 0:
				_erase()
			else:
				_finish()
			return true
		&"back":
			_cancel()
			return true
	UiStyle.sound(&"ui_move")
	_show()
	return true
