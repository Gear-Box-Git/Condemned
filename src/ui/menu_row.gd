class_name MenuRow
extends PanelContainer
## One line of a MenuList: a button, a choice between values, or a slider.

signal hovered
signal clicked(step: int)

enum Kind { BUTTON, CHOICE, SLIDER, HEADING }

var kind := Kind.BUTTON
## Called by a button when accepted, by the others with the new value.
var on_change := Callable()
## Values and their titles for a choice.
var values: Array = []
var titles: Array = []
var value: Variant
var disabled := false
## One line shown under the list while this row is selected.
var help := ""

var _name: Label
var _value: Control
var _selected := false
var _size := 30


static func make(row_kind: Kind, title: String, change := Callable(), size := 30) -> MenuRow:
	var r := MenuRow.new()
	r.kind = row_kind
	r.on_change = change
	r._size = size
	var line := UiStyle.row(30)
	r._name = UiStyle.label(title, size if row_kind != Kind.HEADING else int(size * 0.72))
	r._name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(r._name)
	if row_kind in [Kind.CHOICE, Kind.SLIDER]:
		r._value = Control.new()
		r._value.custom_minimum_size = Vector2(330, size + 8)
		r._value.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r._value.draw.connect(r._draw_value)
		line.add_child(r._value)
	r.add_child(line)
	r.mouse_filter = Control.MOUSE_FILTER_STOP if row_kind != Kind.HEADING else Control.MOUSE_FILTER_IGNORE
	r.select(false)
	return r


func can_select() -> bool:
	return kind != Kind.HEADING


func set_title(title: String) -> void:
	_name.text = title


func select(on: bool) -> void:
	_selected = on
	add_theme_stylebox_override("panel", UiStyle.chip(UiStyle.PAPER if on else Color.TRANSPARENT, 8, 20, 7))
	_name.add_theme_color_override("font_color", _colour())
	if _value:
		_value.queue_redraw()


func _colour() -> Color:
	if kind == Kind.HEADING:
		return UiStyle.SOFT
	if disabled:
		return UiStyle.DIM
	return UiStyle.INK if _selected else UiStyle.PAPER


## Move a choice or slider. Returns true if the value changed.
func step(by: int) -> bool:
	if disabled:
		return false
	var was: Variant = value
	if kind == Kind.CHOICE:
		value = values[posmod(values.find(value) + by, values.size())]
	elif kind == Kind.SLIDER:
		value = clampf(snappedf(float(value) + by * 0.1, 0.1), 0.0, 1.0)
	if value == was:
		return false
	_value.queue_redraw()
	on_change.call(value)
	return true


func refresh(new_value: Variant) -> void:
	value = new_value
	if _value:
		_value.queue_redraw()


func _draw_value() -> void:
	var colour := _colour()
	var w := _value.size.x
	var mid := _value.size.y * 0.5
	if kind == Kind.SLIDER:
		var lit := roundi(float(value) * 10.0)
		for i in 10:
			var bar := Rect2(i * (w / 10.0), mid - 11.0, w / 10.0 - 6.0, 22.0)
			_value.draw_rect(bar, colour if i < lit else Color(colour, 0.22))
		return
	var at := values.find(value)
	var shown: String = str(titles[at]) if at >= 0 else str(value)
	var font := UiStyle.font()
	var size := _size - 4
	var width := font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var from := Vector2((w - width) * 0.5, mid + size * 0.36)
	_value.draw_string(font, from, shown, HORIZONTAL_ALIGNMENT_LEFT, -1, size, colour)
	if _selected and not disabled and values.size() > 1:
		for side: float in [-1.0, 1.0]:
			var tip := Vector2(w * 0.5 + side * (w * 0.5 - 2.0), mid)
			_value.draw_colored_polygon(PackedVector2Array([
				tip, tip + Vector2(-side * 13.0, -10.0), tip + Vector2(-side * 13.0, 10.0)
			]), colour)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		hovered.emit()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var side := 0
		if _value:
			side = 1 if event.global_position.x > _value.global_position.x + _value.size.x * 0.5 else -1
		clicked.emit(side)
