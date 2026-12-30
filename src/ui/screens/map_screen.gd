class_name MapScreen
extends MenuScreen
## Map select. A large picture and the facts on top, all eight maps below, options beside.

const COLUMNS := 8

var _cards: Array[MapCard] = []
var _big: MapCard
var _facts: VBoxContainer
var _at := 0
## False while the options list has the focus.
var _on_maps := true
var _cup: Array[StringName] = []
var _mask := 0
var _rivals := 3


func _init() -> void:
	super()
	view = &"far"


func _process(_dt: float) -> void:
	# Someone left meanwhile: their seat goes to a bot.
	if Net.hosting() and visible:
		Net.replace_missing(menus().draft)


func menus() -> Menus:
	return host.get_parent().get_parent() as Menus


func build() -> void:
	var draft := menus().draft
	_cards.clear()
	_on_maps = true
	accept_hint = {&"cup": "Add to cup", &"job": "Start job"}.get(draft.mode, "Start")
	var page := UiStyle.column(24)
	page.set_anchors_preset(Control.PRESET_CENTER)
	page.grow_horizontal = Control.GROW_DIRECTION_BOTH
	page.grow_vertical = Control.GROW_DIRECTION_BOTH
	page.offset_top = -30
	add_child(page)
	var upper := UiStyle.row(24)
	page.add_child(upper)
	_big = MapCard.make(draft.map_id, Vector2(1000, 562), true)
	upper.add_child(_big)
	var side := UiStyle.panel(UiStyle.SLAB, 28, 20)
	side.custom_minimum_size = Vector2(676, 562)
	upper.add_child(side)
	var right := UiStyle.column(14)
	side.add_child(right)
	_facts = UiStyle.column(14)
	_facts.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(_facts)
	list = MenuList.new(620.0, 27)
	right.add_child(list)
	_add_options(draft)
	var strip := UiStyle.row(12)
	page.add_child(strip)
	for i in GameMap.IDS.size():
		var id := GameMap.IDS[i]
		var card := MapCard.make(id, Vector2(202, 150))
		card.medal = Saves.medal(id) if draft.mode == &"job" else -1
		card.hovered.connect(func() -> void: _focus_maps(i))
		card.clicked.connect(func() -> void: nav(&"accept", HumanDriver.DEVICE_KEYBOARD))
		strip.add_child(card)
		_cards.append(card)
	_at = maxi(GameMap.IDS.find(draft.map_id), 0)
	_refresh()


func _add_options(draft: GameConfig) -> void:
	if draft.mode in [&"party", &"cup"]:
		list.choice(
			"Bot skill", [0, 1, 2], Modes.SKILLS, draft.bot_skill,
			func(v: int) -> void: draft.bot_skill = v
		)
		list.choice(
			"Points to win", Modes.POINT_TARGETS, Modes.POINT_TARGETS, draft.points_target,
			func(v: int) -> void: draft.points_target = v
		)
		# A match needs two cars.
		var free := 4 - draft.humans().size()
		var counts := range(maxi(free - 2, 0), free + 1)
		_rivals = free
		if counts.size() > 1:
			list.choice("Bots", counts, counts, _rivals, func(v: int) -> void: _rivals = v)
	elif draft.mode == &"practice":
		for i in 3:
			var bit := 1 << i
			list.toggle("Piece %s down" % "ABC"[i], _mask & bit != 0, func(on: bool) -> void:
				_mask = (_mask | bit) if on else (_mask & ~bit))
		var most := range(5 - draft.humans().size())
		_rivals = mini(_rivals, most.size() - 1)
		list.choice("Bots", most, most, _rivals, func(v: int) -> void: _rivals = v)
	if not list.rows.is_empty():
		list.rows[list.index].select(false)


func _refresh() -> void:
	var mode := menus().draft.mode
	var id := GameMap.IDS[_at]
	menus().draft.map_id = id
	_big.show_map(id)
	for i in _cards.size():
		_cards[i].selected = i == _at and _on_maps
		_cards[i].order = _cup.find(GameMap.IDS[i]) + 1
		_cards[i].queue_redraw()
	for c in _facts.get_children():
		_facts.remove_child(c)
		c.queue_free()
	_facts.add_child(UiStyle.label(MapInfo.title(id), 54, UiStyle.PAPER, UiStyle.heavy()))
	if not GameMap.exists(id):
		_facts.add_child(UiStyle.text("Still being built. It will open in a later version.", 26, 620.0, UiStyle.SOFT))
		return
	if mode == &"job":
		_job_facts(id)
		return
	_facts.add_child(UiStyle.text(MapInfo.blurb(id), 26, 620.0))
	for i in 3:
		var line := UiStyle.row(14)
		var disc := UiStyle.panel(UiStyle.PAPER, 0, 0)
		disc.add_theme_stylebox_override("panel", UiStyle.chip(UiStyle.PAPER, 20, 0, 0))
		disc.custom_minimum_size = Vector2(38, 38)
		var letter := UiStyle.label("ABC"[i], 24, UiStyle.INK)
		letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		disc.add_child(letter)
		line.add_child(disc)
		line.add_child(UiStyle.label(MapInfo.piece(id, i), 28))
		_facts.add_child(line)
	if mode == &"cup":
		_facts.add_child(UiStyle.label("%d of 4 maps picked" % _cup.size(), 26, UiStyle.SOFT))


func _job_facts(id: StringName) -> void:
	var job := Jobs.for_map(id)
	if job == null:
		_facts.add_child(UiStyle.text("No job here yet.", 26, 620.0, UiStyle.SOFT))
		return
	_facts.add_child(UiStyle.label(job.title, 34))
	_facts.add_child(UiStyle.text(job.goal, 26, 620.0))
	for i in range(2, -1, -1):
		var line := UiStyle.row(14)
		var dot := UiStyle.panel(UiStyle.MEDALS[i + 1], 0, 0)
		dot.add_theme_stylebox_override("panel", UiStyle.chip(UiStyle.MEDALS[i + 1], 17, 0, 0))
		dot.custom_minimum_size = Vector2(34, 34)
		line.add_child(dot)
		var words := "%s   %s" % [UiStyle.MEDAL_NAMES[i + 1], job.score_text(job.targets[i])]
		line.add_child(UiStyle.label(words, 27, UiStyle.PAPER if Saves.medal(id) > i else UiStyle.SOFT))
		_facts.add_child(line)
	var earned := Saves.medal(id)
	if earned > 0:
		var words := "Your best: %s, %s" % [UiStyle.MEDAL_NAMES[earned], job.score_text(Saves.best(id))]
		_facts.add_child(UiStyle.label(words, 26, UiStyle.SOFT))


func _focus_maps(i: int) -> void:
	if _on_maps and i == _at:
		return
	if not _on_maps:
		list.rows[list.index].select(false)
	_on_maps = true
	_at = i
	UiStyle.sound(&"ui_move")
	_refresh()


func nav(action: StringName, _device: int) -> bool:
	if not _on_maps:
		if action == &"down" and list.index == list.rows.size() - 1:
			_focus_maps(_at)
			return true
		if action == &"up" and list.index == 0:
			return true
		return list.nav(action)
	match action:
		&"left":
			_focus_maps(posmod(_at - 1, _cards.size()))
		&"right":
			_focus_maps(posmod(_at + 1, _cards.size()))
		&"up":
			if not list.rows.is_empty():
				_on_maps = false
				list.index = -1
				list.select(list.rows.size() - 1)
				_refresh()
		&"accept":
			_accept()
		&"back":
			if _cup.is_empty():
				return false
			_cup.pop_back()
			UiStyle.sound(&"ui_back")
			_refresh()
	return true


func _can_play(id: StringName) -> bool:
	return GameMap.exists(id) and (menus().draft.mode != &"job" or Jobs.exists(id))


func _accept() -> void:
	var id := GameMap.IDS[_at]
	var draft := menus().draft
	if not _can_play(id):
		UiStyle.sound(&"ui_error")
		return
	UiStyle.sound(&"ui_accept")
	if draft.mode == &"cup":
		_cup.append(id)
		_refresh()
		if _cup.size() == Cup.MAPS:
			draft.fill_with_bots(_rivals)
			menus().launch(_cup)
		return
	if draft.mode == &"practice":
		draft.start_mask = _mask
	if draft.mode != &"job":
		draft.fill_with_bots(_rivals)
	menus().launch()
