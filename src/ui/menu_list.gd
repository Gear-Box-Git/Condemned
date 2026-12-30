class_name MenuList
extends VBoxContainer
## A column of MenuRows with one selected. Screens pass actions to nav().

signal moved(row: MenuRow)

var rows: Array[MenuRow] = []
var index := -1
var row_size := 30


func _init(width := 640.0, size := 30) -> void:
	custom_minimum_size.x = width
	row_size = size
	add_theme_constant_override("separation", 2)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func button(title: String, action: Callable, help := "") -> MenuRow:
	return _add(MenuRow.make(MenuRow.Kind.BUTTON, title, action, row_size), help)


func heading(title: String) -> MenuRow:
	return _add(MenuRow.make(MenuRow.Kind.HEADING, title, Callable(), row_size), "")


func choice(title: String, values: Array, titles: Array, value: Variant, change: Callable, help := "") -> MenuRow:
	var r := MenuRow.make(MenuRow.Kind.CHOICE, title, change, row_size)
	r.values = values
	r.titles = titles
	r.value = value
	return _add(r, help)


func toggle(title: String, value: bool, change: Callable, help := "") -> MenuRow:
	return choice(title, [false, true], ["Off", "On"], value, change, help)


func slider(title: String, value: float, change: Callable, help := "") -> MenuRow:
	var r := MenuRow.make(MenuRow.Kind.SLIDER, title, change, row_size)
	r.value = value
	return _add(r, help)


func _add(r: MenuRow, help: String) -> MenuRow:
	r.help = help
	rows.append(r)
	add_child(r)
	var at := rows.size() - 1
	r.hovered.connect(func() -> void: select(at))
	r.clicked.connect(
		func(side: int) -> void:
			select(at)
			nav(&"accept" if side == 0 else (&"right" if side > 0 else &"left"))
	)
	if index < 0 and r.can_select():
		select(at, true)
	return r


func clear() -> void:
	for r in rows:
		r.queue_free()
		remove_child(r)
	rows.clear()
	index = -1


func select(at: int, quiet := false) -> void:
	if at == index or at < 0 or at >= rows.size() or not rows[at].can_select():
		return
	if index >= 0:
		rows[index].select(false)
	index = at
	rows[at].select(true)
	if not quiet:
		UiStyle.sound(&"ui_move")
	moved.emit(rows[at])


func selected() -> MenuRow:
	return rows[index] if index >= 0 else null


## Returns true if the action meant something here.
func nav(action: StringName) -> bool:
	if index < 0:
		return false
	var r := rows[index]
	match action:
		&"up", &"down":
			var by := -1 if action == &"up" else 1
			var at := index
			for i in rows.size():
				at = posmod(at + by, rows.size())
				if rows[at].can_select():
					break
			select(at)
			return true
		&"left", &"right":
			if r.kind == MenuRow.Kind.BUTTON:
				return false
			if r.step(-1 if action == &"left" else 1):
				UiStyle.sound(&"ui_slider" if r.kind == MenuRow.Kind.SLIDER else &"ui_move")
			return true
		&"accept":
			if r.disabled:
				UiStyle.sound(&"ui_error")
			elif r.kind == MenuRow.Kind.BUTTON:
				UiStyle.sound(&"ui_accept")
				r.on_change.call()
			elif r.kind == MenuRow.Kind.CHOICE and r.step(1):
				UiStyle.sound(&"ui_move")
			return true
	return false
