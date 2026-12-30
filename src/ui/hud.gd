class_name Hud
extends CanvasLayer
## Scores top left, map name top right, tags over cars, letters and charge pips on the
## big pieces, held weapon, and the choice prompt for whoever is out.

const OFF_SCREEN := Vector2(-999, -999)
const INK := UiStyle.INK
const DARK := UiStyle.SLAB
const PROMPT := Vector2(560, 104)
const AIM_HELP_SECONDS := 5.0

var runner: MatchRunner

var _font: FontVariation
var _root: Control
var _scores: Array[Label] = []
var _overlay: Control
var _big: Label
var _big_left := 0.0
## Points just won, shown under each score for a moment.
var _gains: Array[Label] = []
var _score_row: HBoxContainer


func _ready() -> void:
	_font = UiStyle.font()
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	_root.add_child(_overlay)
	_build_scores()
	_build_title()
	_big = UiStyle.label("", 120, Color.WHITE)
	_big.set_anchors_preset(Control.PRESET_FULL_RECT)
	_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_big.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_big.add_theme_color_override("font_outline_color", INK)
	_big.add_theme_constant_override("outline_size", 26)
	_root.add_child(_big)
	Bus.countdown.connect(func(n: int) -> void: _shout(str(n), 0.9))
	Bus.racing_started.connect(func() -> void: _shout("GO", 0.7))
	Bus.overtime_started.connect(func() -> void: _shout("LINE CLOSING", 1.2))
	Bus.round_started.connect(_on_round)
	Bus.round_ended.connect(_on_round_end)
	Bus.match_ended.connect(_on_match_end)


static func make_font(width: float, weight: float) -> FontVariation:
	return UiStyle.font(width, weight)


func _build_scores() -> void:
	var row := HBoxContainer.new()
	row.position = Vector2(34, 30)
	row.visible = runner.shows_scores()
	_score_row = row
	row.add_theme_constant_override("separation", 12)
	_root.add_child(row)
	for p in MatchRules.PLAYERS:
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override("separation", 0)
		row.add_child(pair)
		pair.visible = runner.config.devices[p] != GameConfig.DEVICE_EMPTY
		var colour := Palette.player(p)
		var left := UiStyle.chip(colour)
		left.corner_radius_top_right = 0
		left.corner_radius_bottom_right = 0
		var tag := PanelContainer.new()
		tag.add_theme_stylebox_override("panel", left)
		tag.add_child(UiStyle.label(GameConfig.PLAYER_TAGS[p], 34, UiStyle.text_on(colour)))
		pair.add_child(tag)
		var right := UiStyle.chip(DARK)
		right.corner_radius_top_left = 0
		right.corner_radius_bottom_left = 0
		var box := PanelContainer.new()
		box.add_theme_stylebox_override("panel", right)
		var n := UiStyle.label("0", 34, Color.WHITE)
		n.custom_minimum_size.x = 46
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(n)
		pair.add_child(box)
		_scores.append(n)
		var gain := UiStyle.label("", 30)
		gain.add_theme_constant_override("outline_size", 12)
		gain.add_theme_color_override("font_outline_color", INK)
		_root.add_child(gain)
		_gains.append(gain)


func _build_title() -> void:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", UiStyle.chip(DARK, 8, 28, 6))
	box.add_child(UiStyle.label(runner.map.title, 38, Color.WHITE))
	box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	box.offset_right = -34
	box.offset_top = 30
	_root.add_child(box)


func _shout(text: String, seconds: float) -> void:
	_big.text = text
	_big.modulate.a = 1.0
	_big_left = seconds


func _on_round(_n: int, decider: bool) -> void:
	_refresh_scores()
	if decider:
		_shout("DECIDER", 1.0)


func _on_round_end(winner: int, _points: PackedInt32Array) -> void:
	_refresh_scores()
	_show_gain(winner, MatchRules.POINTS_LAST)
	_show_gain(runner.rules.out_order.back(), MatchRules.POINTS_SECOND)
	_shout("%s SURVIVES" % GameConfig.PLAYER_TAGS[winner], 2.6)


func _on_match_end(winner: int, _points: PackedInt32Array) -> void:
	_shout("%s WINS" % GameConfig.PLAYER_TAGS[winner], 999.0)


func _refresh_scores() -> void:
	for p in MatchRules.PLAYERS:
		_scores[p].text = str(runner.rules.points[p])


func _show_gain(p: int, points: int) -> void:
	if not _score_row.visible:
		return
	var g := _gains[p]
	g.text = "+%d" % points
	g.modulate.a = 1.0
	g.position = Vector2(_scores[p].global_position.x + 4, 92)
	var t := g.create_tween()
	t.tween_property(g, "position:y", 84.0, 0.25)
	t.tween_interval(2.0)
	t.tween_property(g, "modulate:a", 0.0, 0.4)


func _process(dt: float) -> void:
	_big_left -= dt
	if _big_left < 0.25:
		_big.modulate.a = clampf(_big_left * 4.0, 0.0, 1.0)
	_overlay.queue_redraw()


## One panel for each person who is choosing, side by side along the bottom.
func _draw_prompts() -> void:
	var people: Array = runner.choices.keys().filter(func(p: int) -> bool: return not runner.config.is_bot(p))
	var new_gunners := get_tree().get_nodes_in_group(Gunner.GROUP).filter(
		func(g: Gunner) -> bool: return g.age < AIM_HELP_SECONDS and not runner.config.is_bot(g.player)
	)
	var span := (people.size() + new_gunners.size()) * (PROMPT.x + 24.0) - 24.0
	var at := Vector2((_root.size.x - span) * 0.5, _root.size.y - PROMPT.y - 40.0)
	for p: int in people:
		_draw_prompt(p, runner.choices[p], at)
		at.x += PROMPT.x + 24.0
	for g: Gunner in new_gunners:
		_draw_aim_help(g, at)
		at.x += PROMPT.x + 24.0


func _draw_prompt(p: int, c: Dictionary, at: Vector2) -> void:
	var big: bool = c.kind == MatchRules.Choice.BIG
	var o: int = c.options[c.index]
	var colour := Palette.player(p)
	_overlay.draw_style_box(UiStyle.chip(DARK, 10), Rect2(at, PROMPT))
	_overlay.draw_style_box(UiStyle.chip(colour, 10), Rect2(at, Vector2(92, PROMPT.y)))
	_words(GameConfig.PLAYER_TAGS[p], at + Vector2(46, 66), 40, UiStyle.text_on(colour))
	var mid := at.x + 92 + (PROMPT.x - 92) * 0.5
	var device: int = runner.config.devices[p]
	var how := "%s to %s" % [KeyNames.text(device, &"fire"), "plant a charge" if big else "drop it"]
	if runner.config.is_remote(p):
		how = "%s is choosing" % runner.config.names[p]
	_words(how, Vector2(mid, at.y + 30), 19, UiStyle.SOFT)
	var what: String = (
		"%s  %s" % ["ABC"[o], runner.map.pieces[o].title] if big else String(runner.map.small_drops[o].title)
	)
	_words(what, Vector2(mid, at.y + 68), 32, Color.WHITE)
	if c.options.size() > 1:
		for side: float in [-1.0, 1.0]:
			var tip := Vector2(mid + side * 212.0, at.y + 57)
			_overlay.draw_colored_polygon(PackedVector2Array([
				tip, tip + Vector2(-side * 14, -11), tip + Vector2(-side * 14, 11)
			]), Color.WHITE)
	var left := clampf(c.left / MatchRunner.CHOICE_SECONDS, 0.0, 1.0)
	_overlay.draw_rect(Rect2(at + Vector2(110, 86), Vector2((PROMPT.x - 128) * left, 7)), colour)


## The marker of a knocked-out player at the camera's launcher: four brackets round the spot,
## and a bar that fills as the next rocket is loaded.
func _draw_aim(g: Gunner) -> void:
	var at := _screen(g.get_global_transform_interpolated().origin + Vector3.UP * 0.4)
	if at == OFF_SCREEN or not at.is_finite():
		return
	var colour := Palette.player(g.player)
	var ready := g.loaded >= 1.0
	var r := 30.0 if ready else 36.0
	for pass_no in 2:
		for x: float in [-1.0, 1.0]:
			for y: float in [-1.0, 1.0]:
				var corner := at + Vector2(x * r * 1.25, y * r * 0.8)
				_overlay.draw_polyline(
					PackedVector2Array([corner - Vector2(x * 15, 0), corner, corner - Vector2(0, y * 11)]),
					INK if pass_no == 0 else colour, 9.0 if pass_no == 0 else 5.0, true
				)
	_overlay.draw_circle(at, 6.0, INK, true, -1, true)
	_overlay.draw_circle(at, 4.0, colour, true, -1, true)
	var bar := Rect2(at + Vector2(-34, r * 0.8 + 9), Vector2(68, 8))
	_overlay.draw_rect(bar.grow(2), INK)
	_overlay.draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(g.loaded, 0.0, 1.0), 8)), colour)
	var tag := GameConfig.PLAYER_TAGS[g.player]
	var chip := Rect2(at + Vector2(r * 1.25 + 8, -14), Vector2(44, 28))
	_overlay.draw_style_box(UiStyle.chip(colour, 6), chip)
	_words(tag, chip.position + Vector2(22, 21), 21, UiStyle.text_on(colour))
	if Saves.setting("player_shapes"):
		UiStyle.draw_player_shape(_overlay, g.player, chip.position + Vector2(22, -14), 11, colour)


## For a person's first seconds at the launcher.
func _draw_aim_help(g: Gunner, at: Vector2) -> void:
	var colour := Palette.player(g.player)
	_overlay.draw_style_box(UiStyle.chip(DARK, 10), Rect2(at, PROMPT))
	_overlay.draw_style_box(UiStyle.chip(colour, 10), Rect2(at, Vector2(92, PROMPT.y)))
	_words(GameConfig.PLAYER_TAGS[g.player], at + Vector2(46, 66), 40, UiStyle.text_on(colour))
	var mid := at.x + 92 + (PROMPT.x - 92) * 0.5
	_words("Camera rockets", Vector2(mid, at.y + 44), 32, Color.WHITE)
	var device: int = runner.config.devices[g.player]
	var how := "Drive to aim, %s to fire" % KeyNames.text(device, &"fire")
	_words(how, Vector2(mid, at.y + 78), 22, UiStyle.SOFT)


## Text centred on x with its baseline at y.
func _words(text: String, at: Vector2, size: int, colour: Color) -> void:
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	_overlay.draw_string(_font, at - Vector2(w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, colour)


func _screen(world: Vector3) -> Vector2:
	if runner.camera.is_position_behind(world):
		return OFF_SCREEN
	return runner.camera.unproject_position(world)


func _draw_overlay() -> void:
	for i in runner.map.pieces.size():
		_draw_badge(i)
	var live := runner.live()
	# Nearest first: in a crowd its label keeps its place and those behind move up.
	live.sort_custom(func(a: Car, b: Car) -> bool: return a.race_s < b.race_s)
	var taken: Array[Rect2] = []
	for car in live:
		if car.weapon:
			_draw_weapon(car, taken)
	# Tags last: knowing who is who matters more than what they hold.
	for car in live:
		_draw_tag(car)
	for g: Gunner in get_tree().get_nodes_in_group(Gunner.GROUP):
		_draw_aim(g)
	_draw_prompts()
	for p: int in runner.choices:
		var c: Dictionary = runner.choices[p]
		if c.kind == MatchRules.Choice.SMALL and not runner.config.is_bot(p):
			var at := _screen(runner.map.small_drops[c.options[c.index]].place() + Vector3.UP * 2.0)
			_overlay.draw_circle(at, 20, Palette.player(p), false, 6.0, true)


func _draw_tag(car: Car) -> void:
	var top := car.get_global_transform_interpolated().origin + Vector3.UP * 2.7
	var at := _screen(top)
	if at == OFF_SCREEN or not at.is_finite():
		return
	var colour := Palette.player(car.player)
	var text := GameConfig.PLAYER_TAGS[car.player]
	if runner.phase == MatchRunner.Phase.COUNTDOWN and runner.config.names[car.player] != "":
		text += "  " + runner.config.names[car.player]
	var size := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28)
	var shape := 30.0 if Saves.setting("player_shapes") else 0.0
	var wide := size.x + shape + 24.0
	var rect := Rect2(at - Vector2(wide * 0.5, 46), Vector2(wide, 38))
	_overlay.draw_style_box(UiStyle.chip(colour, 7), rect)
	_overlay.draw_colored_polygon(
		PackedVector2Array([at + Vector2(-9, -9), at + Vector2(9, -9), at + Vector2(0, 2)]), colour
	)
	_overlay.draw_string(
		_font, rect.position + Vector2(12 + shape, 29), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, UiStyle.text_on(colour)
	)
	if shape > 0.0:
		UiStyle.draw_player_shape(_overlay, car.player, rect.position + Vector2(24, 19), 11, UiStyle.text_on(colour))


func _draw_weapon(car: Car, taken: Array[Rect2]) -> void:
	var over := _screen(car.get_global_transform_interpolated().origin + Vector3.UP * 2.7)
	if over == OFF_SCREEN or not over.is_finite():
		return
	var text := String(car.weapon.id).replace("_", " ")
	text = text[0].to_upper() + text.substr(1)
	if car.weapon.ammo > 1:
		text += " %d" % car.weapon.ammo
	var size := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18)
	var at := over + Vector2(-size.x * 0.5, -56)
	var back := Rect2(at - Vector2(14, 19), size + Vector2(22, 4))
	while taken.any(func(r: Rect2) -> bool: return r.intersects(back)):
		at.y -= 4.0
		back.position.y -= 4.0
	taken.append(back)
	_overlay.draw_style_box(UiStyle.chip(DARK, 5), back)
	# Its owner's colour, for when it had to move away from the tag.
	_overlay.draw_rect(Rect2(back.position + Vector2(5, 4), Vector2(4, back.size.y - 8)), Palette.player(car.player))
	_overlay.draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)


func _draw_badge(i: int) -> void:
	var piece := runner.map.pieces[i]
	var choosing := false
	for p: int in runner.choices:
		var c: Dictionary = runner.choices[p]
		if c.kind == MatchRules.Choice.BIG and c.options[c.index] == i and not runner.config.is_bot(p):
			choosing = true
	if piece.state == DemolitionPiece.State.DOWN:
		return
	var at := _screen(piece.badge_position())
	if not Rect2(Vector2.ZERO, _root.size).grow(-30).has_point(at):
		if not choosing:
			return
		at = at.clamp(Vector2(60, 130), _root.size - Vector2(60, 180))
	var r := 34.0 if choosing else 24.0
	var hot := piece.is_busy()
	_overlay.draw_circle(at, r + 5, INK, true, -1, true)
	_overlay.draw_circle(at, r, Palette.warning() if hot else Color.WHITE, true, -1, true)
	var size := int(r * 1.35)
	var w := _font.get_string_size("ABC"[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	_overlay.draw_string(
		_font, at + Vector2(-w * 0.5, size * 0.36), "ABC"[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size, INK
	)
	for k in MatchRules.CHARGES_TO_FALL:
		var c := at + Vector2((k - 1) * 17, r + 17)
		_overlay.draw_circle(c, 7.5, INK, true, -1, true)
		_overlay.draw_circle(
			c, 5.0, Palette.warning() if k < piece.charges else Color(1, 1, 1, 0.35), true, -1, true
		)
