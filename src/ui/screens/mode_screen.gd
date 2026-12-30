class_name ModeScreen
extends MenuScreen
## The main menu.


func _init() -> void:
	super()
	view = &"modes"


func menus() -> Menus:
	return host.get_parent().get_parent() as Menus


func build() -> void:
	var box := slab(Flow.GAME_NAME, 640.0)
	list = MenuList.new(640.0, 38)
	box.add_child(list)
	list.button("Party match", _pick.bind(&"party"), "One map, one to four players. Bots fill the empty cars.")
	list.button("Cup", _pick.bind(&"cup"), "Four maps in a row. Points carry over.")
	list.button(
		"Solo jobs", _pick.bind(&"job"),
		"One job on every map, three medals each. Medals unlock paint and armour."
	)
	list.button("Practice", _pick.bind(&"practice"), "Any map with any pieces already down. No red line, no score.")
	list.button("Tutorial", _pick.bind(&"tutorial"), "Learn to drive, fight and demolish in two minutes.")
	list.button(
		"Play online", func() -> void: host.push(OnlineScreen.new()),
		"Race people on your network or over the internet."
	)
	list.button("Settings", func() -> void: host.push(SettingsScreen.new()), "Picture, sound, controls and accessibility.")
	list.button("Credits", func() -> void: host.push(CreditsScreen.new()), "Who and what made this.")
	list.button("Quit", func() -> void: get_tree().quit(), "Back to the desktop.")
	if not Saves.progress("tutorial_done", false) and Flow.config == null:
		list.select(4, true)
	add_help(box, 600.0)


func _pick(mode: StringName) -> void:
	menus().pick_mode(mode)
