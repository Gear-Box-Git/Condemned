class_name MenuScreen
extends Control
## One page. The host adds it, calls build(), then passes menu actions to nav().

var host: MenuHost
## Where the stage camera goes while this page is up.
var view: StringName = &"title"
var accept_hint := "Select"
var back_hint := "Back"
var list: MenuList


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Override: add the controls. Called each time the page is shown again too.
func build() -> void:
	pass


func rebuild() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	list = null
	build()


## Return true when handled. The host turns an unhandled "back" into leaving the page.
func nav(action: StringName, _device: int) -> bool:
	return list != null and list.nav(action)


## The usual page: a heading and a slab on the left.
func slab(title: String, width := 700.0) -> VBoxContainer:
	var outer := UiStyle.column(22)
	outer.position = Vector2(110, 96)
	add_child(outer)
	if title != "":
		var head := UiStyle.label(title, 68, UiStyle.PAPER, UiStyle.heavy())
		head.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
		head.add_theme_constant_override("shadow_offset_y", 3)
		head.add_theme_constant_override("shadow_outline_size", 10)
		outer.add_child(head)
	var p := UiStyle.panel(UiStyle.SLAB, 16, 16)
	p.custom_minimum_size.x = width
	outer.add_child(p)
	var inner := UiStyle.column(6)
	p.add_child(inner)
	return inner


## A line under the list that explains the selected row.
func add_help(into: Control, width: float) -> void:
	var note := UiStyle.text("", 23, width, UiStyle.SOFT)
	note.custom_minimum_size.y = 64
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 20)
	pad.add_theme_constant_override("margin_top", 10)
	pad.add_child(note)
	into.add_child(pad)
	list.moved.connect(func(r: MenuRow) -> void: note.text = r.help)
	note.text = list.selected().help
