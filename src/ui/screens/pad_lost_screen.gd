class_name PadLostScreen
extends MenuScreen
## A controller went away in a match. Plugging it back in is enough; any free device can
## also take the car, or a bot can.

var _note: Label


func _init() -> void:
	super()
	back_hint = ""


func _menu() -> PauseMenu:
	return host.get_parent() as PauseMenu


func build() -> void:
	var p: int = _menu().lost[0]
	var tag := GameConfig.PLAYER_TAGS[p]
	var box := slab("%s lost their controller" % tag, 760.0)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 20)
	_note = UiStyle.text("Plug it back in to carry on.", 28, 700.0)
	pad.add_child(_note)
	box.add_child(pad)
	list = MenuList.new(760.0, 32)
	box.add_child(list)
	list.button("Drive with this device instead", Callable())
	if _menu().runner.config.devices.filter(func(d: int) -> bool: return d > GameConfig.DEVICE_EMPTY).size() > 1:
		list.button("Let a bot drive %s" % tag, _menu().hand_over.bind(p, GameConfig.DEVICE_BOT))
	list.button("Leave match", func() -> void: Flow.to_menus(&"modes"))


func nav(action: StringName, device: int) -> bool:
	if action == &"accept" and list.index == 0:
		if _menu().runner.config.devices.has(device):
			UiStyle.sound(&"ui_error")
			_note.text = "%s is already driving. Press the button on a free one." % KeyNames.device_name(device)
		else:
			UiStyle.sound(&"ui_accept")
			_menu().hand_over(_menu().lost[0], device)
		return true
	return list.nav(action) or action == &"back"
