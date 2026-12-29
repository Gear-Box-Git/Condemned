class_name PauseScreen
extends MenuScreen
## The menu during a match.


func _init() -> void:
	super()
	back_hint = "Resume"


func build() -> void:
	var menu := host.get_parent() as PauseMenu
	var box := slab("Paused", 560.0)
	list = MenuList.new(560.0, 38)
	box.add_child(list)
	list.button("Resume", menu.resume)
	list.button("Restart", func() -> void: Flow.play(menu.again))
	list.button("Settings", func() -> void: host.push(SettingsScreen.new()))
	list.button("Leave match", func() -> void: Flow.to_menus(&"modes"))
