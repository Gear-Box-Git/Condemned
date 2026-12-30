class_name SettingsScreen
extends MenuScreen
## Every option on one page. Changes apply and save at once.


func _init() -> void:
	super()
	view = &"far"
	accept_hint = "Change"


func build() -> void:
	var box := slab("Settings", 860.0)
	list = MenuList.new(860.0, 28)
	box.add_child(list)
	list.heading("Picture")
	list.toggle("Full screen", Saves.setting("fullscreen"), _save.bind("fullscreen"))
	list.choice(
		"Quality", Display.QUALITIES, ["Low", "Medium", "High"], Saves.setting("quality"),
		_save.bind("quality"),
		"Lower it if the game does not feel smooth."
	)
	list.slider(
		"Camera shake", Saves.setting("shake"), _save.bind("shake"), "How hard hits and collapses move the picture."
	)
	list.heading("Players")
	list.choice(
		"Colours", Palette.MODES, Palette.MODES.map(func(m: String) -> String: return Palette.TITLES[m]),
		Saves.setting("colour_mode"), _set_colours,
		"Player and warning colours that stay apart with colour-blind vision."
	)
	list.toggle(
		"Player shapes", Saves.setting("player_shapes"), _save.bind("player_shapes"),
		"Adds a circle, square, triangle or diamond to each player's tag."
	)
	list.heading("Sound")
	list.slider("Everything", Saves.setting("master"), _save.bind("master"))
	list.slider("Music", Saves.setting("music"), _save.bind("music"))
	list.slider("Effects", Saves.setting("effects"), _save.bind("effects"))
	list.heading("Controls")
	list.slider("Rumble", Saves.setting("rumble"), _set_rumble, "How strongly controllers shake.")
	list.button(
		"Buttons and keys", func() -> void: host.push(ControlsScreen.new()), "Change what every button does."
	)
	_swatches()
	add_help(box, 820.0)


func _save(value: Variant, key: String) -> void:
	Saves.set_setting(key, value)


func _set_colours(value: String) -> void:
	Saves.set_setting("colour_mode", value)
	_swatches()


func _set_rumble(value: float) -> void:
	Saves.set_setting("rumble", value)
	if host.input.last_device >= 0:
		Rumble.pulse(host.input.last_device, 0.6, 0.25)


## The four player colours as they are now, top right.
func _swatches() -> void:
	var old := get_node_or_null(^"Swatches")
	if old:
		remove_child(old)
		old.queue_free()
	var line := UiStyle.row(12)
	line.name = "Swatches"
	line.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	line.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	line.offset_right = -110
	line.offset_top = 112
	for p in 4:
		line.add_child(UiStyle.player_chip(p, 40))
	add_child(line)
