class_name PauseScreen
extends MenuScreen
## The menu during a match.


## Who paused a networked match, when it was someone else.
var who := ""


func _init() -> void:
	super()
	back_hint = "Resume"


func build() -> void:
	var menu := host.get_parent() as PauseMenu
	var box := slab("Paused by %s" % who if who != "" else "Paused", 560.0)
	list = MenuList.new(560.0, 38)
	box.add_child(list)
	list.button("Resume", menu.resume.bind(true))
	if menu.runner is PracticeRunner:
		_practice(menu)
	if not Net.is_guest():
		list.button("Restart", func() -> void: Flow.play(menu.again))
	list.button("Settings", func() -> void: host.push(SettingsScreen.new()))
	list.button("Back to the lobby" if Net.hosting() else "Leave match", func() -> void: Flow.to_menus(&"modes"))


func _practice(menu: PauseMenu) -> void:
	var runner := menu.runner as PracticeRunner
	for i in 3:
		var down := runner.map.pieces[i].state == DemolitionPiece.State.DOWN
		var words := "Put back %s" if down else "Bring down %s"
		list.button(words % MapInfo.piece(runner.config.map_id, i), func() -> void:
			runner.toggle_piece(i)
			menu.resume())
	list.button("Back to the road", func() -> void:
		runner.reset_people()
		menu.resume())
