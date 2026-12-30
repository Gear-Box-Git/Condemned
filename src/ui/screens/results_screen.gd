class_name ResultsScreen
extends MenuScreen
## Who won, the points, any medal, and what to do next.

var result := {}


func _init() -> void:
	super()
	back_hint = ""


static func _tag(p: int) -> String:
	return GameConfig.PLAYER_TAGS[p]


func _menu() -> PauseMenu:
	return host.get_parent() as PauseMenu


func build() -> void:
	var config := _menu().runner.config
	var cup := Flow.cup
	var winner := int(result.get("winner", -1))
	var solo := result.has("medal")
	var page := UiStyle.column(18)
	page.set_anchors_preset(Control.PRESET_CENTER)
	page.grow_horizontal = Control.GROW_DIRECTION_BOTH
	page.grow_vertical = Control.GROW_DIRECTION_BOTH
	page.offset_top = -30
	add_child(page)
	var colour := UiStyle.SLAB
	var words := MapInfo.title(StringName(result.get("map_id", config.map_id)))
	if solo:
		var medal := int(result.medal)
		colour = UiStyle.MEDALS[medal]
		words = UiStyle.MEDAL_NAMES[medal]
		if medal == 0:
			words = "Job done" if result.get("done", false) else "Not this time"
	elif config.mode == Modes.TUTORIAL:
		colour = Palette.player(0)
		words = "You're ready"
	elif winner >= 0:
		colour = Palette.player(winner)
		words = "%s wins" % GameConfig.PLAYER_TAGS[winner]
	if cup and cup.is_over():
		var champions := cup.champions()
		colour = Palette.player(champions[0])
		words = " and ".join(PackedStringArray(champions.map(_tag)))
		words += " wins the cup" if champions.size() == 1 else " share the cup"
	var head := UiStyle.panel(colour, 40, 8)
	head.add_child(UiStyle.label(words, 96, UiStyle.text_on(colour), UiStyle.heavy()))
	head.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	page.add_child(head)
	var body := UiStyle.panel(UiStyle.SLAB, 24, 22)
	page.add_child(body)
	var inner := UiStyle.column(12)
	body.add_child(inner)
	var points: PackedInt32Array = result.get("points", PackedInt32Array())
	if not solo and points.size() == 4 and winner >= 0 and config.mode != Modes.TUTORIAL:
		_table(inner, config, points, winner, cup)
	for l: String in result.get("lines", []):
		inner.add_child(UiStyle.label(l, 32))
	for id: StringName in result.get("unlocked", []):
		inner.add_child(UiStyle.label("Unlocked: %s" % Looks.title(id), 32, UiStyle.MEDALS[3]))
	if cup and not cup.is_over():
		inner.add_child(UiStyle.label("Map %d of %d. Next: %s" % [
			cup.played.size(), Cup.MAPS, MapInfo.title(cup.maps[cup.played.size()])
		], 28, UiStyle.SOFT))
	list = MenuList.new(620.0, 34)
	inner.add_child(list)
	_buttons(cup, String(config.mode))


func _table(into: Container, config: GameConfig, points: PackedInt32Array, winner: int, cup: Cup) -> void:
	var order: Array = config.seats()
	order.sort_custom(func(a: int, b: int) -> bool:
		if points[a] != points[b]:
			return points[a] > points[b]
		return a == winner or (b != winner and a < b))
	if cup:
		order = cup.standings()
	var best := maxi(points[winner], 1)
	for p: int in order:
		var line := UiStyle.row(20)
		line.add_child(UiStyle.player_chip(p, 32))
		var who := UiStyle.label(config.names[p] if config.names[p] != "" else KeyNames.device_name(config.devices[p]), 28)
		who.custom_minimum_size.x = 250
		line.add_child(who)
		var car := UiStyle.label(CarSpec.get_spec(config.cars[p]).title, 26, UiStyle.SOFT)
		car.custom_minimum_size.x = 190
		line.add_child(car)
		var track := Control.new()
		track.custom_minimum_size = Vector2(420, 26)
		track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var bar := ColorRect.new()
		bar.color = Palette.player(p)
		bar.size = Vector2(maxf(420.0 * points[p] / best, 4.0), 26)
		track.add_child(bar)
		line.add_child(track)
		line.add_child(_number(str(points[p]), UiStyle.PAPER))
		if cup:
			line.add_child(_number("Cup %d" % cup.table[p], UiStyle.MEDALS[3]))
		into.add_child(line)


func _number(words: String, colour: Color) -> Label:
	var n := UiStyle.label(words, 32, colour)
	n.custom_minimum_size.x = 60
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return n


func _buttons(cup: Cup, mode: String) -> void:
	if Net.is_guest():
		list.heading("The host chooses what comes next")
		list.button("Leave game", func() -> void: Flow.to_menus(&"modes"))
		return
	if cup and not cup.is_over():
		list.button("Next map", func() -> void: Flow.play(cup.next_config()))
	elif cup:
		list.button("New cup", func() -> void: Flow.to_menus(&"maps"))
	else:
		list.button("Try again" if mode in ["job", "tutorial"] else "Play again", func() -> void:
			var config := _menu().again.copy()
			config.match_seed += 1
			Flow.play(config))
		if mode != "tutorial":
			list.button("Pick another map", func() -> void: Flow.to_menus(&"maps"))
	list.button("Back to the lobby" if Net.hosting() else "Main menu", func() -> void: Flow.to_menus(&"modes"))


func nav(action: StringName, _device: int) -> bool:
	return list.nav(action) or action == &"back"
