class_name PlayersScreen
extends MenuScreen
## Four cars on the road, one card under each. Everyone joins and picks on their own device.

const NOTES := {
	&"muscle": "Fastest in a straight line", &"pickup": "Heaviest, hardest to shove", &"buggy": "Best grip, climbs rubble",
	&"hatch": "Sharpest steering", &"van": "Strongest brakes, hard to shove", &"rod": "Quickest away, loose tail"
}

var _cards: Array[PanelContainer] = []


func _init() -> void:
	super()
	view = &"garage"
	accept_hint = "Join / ready"


func menus() -> Menus:
	return host.get_parent().get_parent() as Menus


func menu_title() -> String:
	return "Pick your car" if menus().seats.limit == 1 else "Who's driving?"


func build() -> void:
	var m := menus()
	m.seats.paints = Looks.paints().map(_id).filter(func(id: StringName) -> bool: return Looks.is_paint_unlocked(id))
	m.seats.armours = Looks.armours().map(_id).filter(func(id: StringName) -> bool: return Looks.is_armour_unlocked(id))
	m.seats.ready.fill(false)
	m.seats.write_to(m.draft)
	var head := UiStyle.label(menu_title(), 68, UiStyle.PAPER, UiStyle.heavy())
	head.position = Vector2(110, 96)
	head.add_theme_constant_override("outline_size", 14)
	head.add_theme_color_override("font_outline_color", Color(UiStyle.INK, 0.7))
	add_child(head)
	_cards.clear()
	for p in 4:
		var c := UiStyle.panel(UiStyle.SLAB, 18, 14)
		c.custom_minimum_size = Vector2(330, 226)
		add_child(c)
		_cards.append(c)
		_fill(p)


static func _id(look: Dictionary) -> StringName:
	return look.id


static func _title(from: Array[Dictionary], id: StringName) -> String:
	for l in from:
		if l.id == id:
			return l.title
	return from[0].title


func _process(_dt: float) -> void:
	for p in _cards.size():
		# Cards sit under their cars but never overlap or leave the screen.
		var gap := maxf(menus().stage.car_x(1) - menus().stage.car_x(0), 350.0)
		var mid := size.x * 0.5 + (p - 1.5) * gap
		_cards[p].position = Vector2(mid - _cards[p].size.x * 0.5, size.y - 344)


func _fill(p: int) -> void:
	var seats := menus().seats
	for c in _cards[p].get_children():
		_cards[p].remove_child(c)
		c.queue_free()
	var box := UiStyle.column(8)
	_cards[p].add_child(box)
	var bot := seats.device[p] == GameConfig.DEVICE_BOT
	var top := UiStyle.row(12)
	top.add_child(UiStyle.player_chip(p, 32))
	var who := UiStyle.label(KeyNames.device_name(seats.device[p]), 24, UiStyle.SOFT)
	who.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(who)
	box.add_child(top)
	if bot:
		box.add_child(UiStyle.label(CarSpec.get_spec(seats.car[p]).title, 28, UiStyle.SOFT))
		if seats.people() < seats.limit:
			box.add_child(UiStyle.text("Press Space, Enter or A to join", 23, 290.0))
		return
	var chosen: Array[String] = [CarSpec.get_spec(seats.car[p]).title, "", ""]
	chosen[1] = _title(Looks.paints(), seats.look[p].get("paint", Looks.PLAIN)) + " paint"
	chosen[2] = _title(Looks.armours(), seats.look[p].get("armour", Looks.PLAIN))
	for r in seats.rows():
		var on := seats.row[p] == r and not seats.ready[p]
		var line := UiStyle.panel(UiStyle.PAPER if on else Color.TRANSPARENT, 12, 4)
		var words := UiStyle.label(("‹  %s  ›" if on else "%s") % chosen[r], 27, UiStyle.INK if on else UiStyle.PAPER)
		words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.add_child(words)
		box.add_child(line)
	box.add_child(UiStyle.text(NOTES[seats.car[p]], 22, 290.0, UiStyle.SOFT))
	if seats.ready[p]:
		var ok := UiStyle.panel(Palette.player(p), 14, 4)
		var words := "READY"
		if seats.all_ready():
			words = "READY   press again to go"
		ok.add_child(UiStyle.label(words, 22, UiStyle.text_on(Palette.player(p))))
		box.add_child(ok)


func nav(action: StringName, device: int) -> bool:
	var m := menus()
	var did := m.seats.press(action, device)
	match did:
		Seats.Did.NOTHING:
			return true
		Seats.Did.CLOSE:
			return false
		Seats.Did.GO:
			UiStyle.sound(&"ui_accept")
			m.seats_done()
			return true
		Seats.Did.JOINED, Seats.Did.READY:
			UiStyle.sound(&"ui_accept")
		Seats.Did.UNREADY, Seats.Did.LEFT:
			UiStyle.sound(&"ui_back")
		_:
			UiStyle.sound(&"ui_move")
	m.show_cars()
	for p in 4:
		_fill(p)
	return true
