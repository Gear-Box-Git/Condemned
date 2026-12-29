class_name Hud
extends CanvasLayer
## Scores top left, map name top right, tags over cars, letters and charge pips on the
## big pieces, held weapon, and the choice prompt for whoever is out.

const OFF_SCREEN := Vector2(-999, -999)
const INK := Color("141618")
const DARK := Color(0.08, 0.09, 0.1, 0.88)

var runner: MatchRunner

var _font: FontVariation
var _root: Control
var _scores: Array[Label] = []
var _overlay: Control
var _big: Label
var _big_left := 0.0
var _prompt: Label
var _prompt_box: PanelContainer


func _ready() -> void:
	_font = make_font(110.0, 860.0)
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
	_big = _label("", 120, Color.WHITE)
	_big.set_anchors_preset(Control.PRESET_FULL_RECT)
	_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_big.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_big.add_theme_color_override("font_outline_color", INK)
	_big.add_theme_constant_override("outline_size", 26)
	_root.add_child(_big)
	_prompt_box = PanelContainer.new()
	_prompt_box.add_theme_stylebox_override("panel", _chip(DARK, 10, 26, 12))
	_prompt = _label("", 30, Color.WHITE)
	_prompt_box.add_child(_prompt)
	_prompt_box.hide()
	_root.add_child(_prompt_box)
	Bus.countdown.connect(func(n: int) -> void: _shout(str(n), 0.9))
	Bus.racing_started.connect(func() -> void: _shout("GO", 0.7))
	Bus.overtime_started.connect(func() -> void: _shout("LINE CLOSING", 1.2))
	Bus.round_started.connect(_on_round)
	Bus.round_ended.connect(_on_round_end)
	Bus.match_ended.connect(_on_match_end)


static func make_font(width: float, weight: float) -> FontVariation:
	var f := FontVariation.new()
	f.base_font = load("res://assets/fonts/archivo.woff2")
	var ts := TextServerManager.get_primary_interface()
	f.variation_opentype = {ts.name_to_tag("wdth"): width, ts.name_to_tag("wght"): weight}
	return f


func _label(text: String, size: int, colour: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", colour)
	return l


static func _chip(colour: Color, radius := 8, pad_x := 14, pad_y := 4) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = colour
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	return s


static func text_on(colour: Color) -> Color:
	return INK if colour.get_luminance() > 0.32 else Color.WHITE


func _build_scores() -> void:
	var row := HBoxContainer.new()
	row.position = Vector2(34, 30)
	row.add_theme_constant_override("separation", 12)
	_root.add_child(row)
	for p in MatchRules.PLAYERS:
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override("separation", 0)
		row.add_child(pair)
		var colour := GameConfig.PLAYER_COLOURS[p]
		var left := _chip(colour)
		left.corner_radius_top_right = 0
		left.corner_radius_bottom_right = 0
		var tag := PanelContainer.new()
		tag.add_theme_stylebox_override("panel", left)
		tag.add_child(_label(GameConfig.PLAYER_TAGS[p], 34, text_on(colour)))
		pair.add_child(tag)
		var right := _chip(DARK)
		right.corner_radius_top_left = 0
		right.corner_radius_bottom_left = 0
		var box := PanelContainer.new()
		box.add_theme_stylebox_override("panel", right)
		var n := _label("0", 34, Color.WHITE)
		n.custom_minimum_size.x = 46
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(n)
		pair.add_child(box)
		_scores.append(n)


func _build_title() -> void:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", _chip(DARK, 8, 28, 6))
	box.add_child(_label(runner.map.title, 38, Color.WHITE))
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
	_shout("%s SURVIVES" % GameConfig.PLAYER_TAGS[winner], 2.6)


func _on_match_end(winner: int, _points: PackedInt32Array) -> void:
	_shout("%s WINS" % GameConfig.PLAYER_TAGS[winner], 999.0)


func _refresh_scores() -> void:
	for p in MatchRules.PLAYERS:
		_scores[p].text = str(runner.rules.points[p])


func _process(dt: float) -> void:
	_big_left -= dt
	if _big_left < 0.25:
		_big.modulate.a = clampf(_big_left * 4.0, 0.0, 1.0)
	_update_prompt()
	_overlay.queue_redraw()


func _update_prompt() -> void:
	var human := -1
	for p: int in runner.choices:
		if not runner.config.is_bot(p):
			human = p
	_prompt_box.visible = human >= 0
	if human < 0:
		return
	var c: Dictionary = runner.choices[human]
	var o: int = c.options[c.index]
	var what := (
		"%s  %s" % ["ABC"[o], runner.map.pieces[o].title]
		if c.kind == MatchRules.Choice.BIG
		else runner.map.small_drops[o].title
	)
	var verb := "Charge" if c.kind == MatchRules.Choice.BIG else "Drop"
	_prompt.text = "%s  %s   < %s >   %d" % [GameConfig.PLAYER_TAGS[human], verb, what, ceili(c.left)]
	_prompt_box.reset_size()
	var size := _root.size
	_prompt_box.position = Vector2((size.x - _prompt_box.size.x) * 0.5, size.y - 130)


func _screen(world: Vector3) -> Vector2:
	if runner.camera.is_position_behind(world):
		return OFF_SCREEN
	return runner.camera.unproject_position(world)


func _draw_overlay() -> void:
	for i in runner.map.pieces.size():
		_draw_badge(i)
	for car in runner.cars:
		if not car.out:
			_draw_tag(car)
	for p: int in runner.choices:
		var c: Dictionary = runner.choices[p]
		if c.kind == MatchRules.Choice.SMALL and not runner.config.is_bot(p):
			var at := _screen(runner.map.small_drops[c.options[c.index]].at + Vector3.UP * 2.0)
			_overlay.draw_circle(at, 20, GameConfig.PLAYER_COLOURS[p], false, 6.0, true)


func _draw_tag(car: Car) -> void:
	var top := car.get_global_transform_interpolated().origin + Vector3.UP * 2.7
	var at := _screen(top)
	if at == OFF_SCREEN or not at.is_finite():
		return
	var colour := GameConfig.PLAYER_COLOURS[car.player]
	var text := GameConfig.PLAYER_TAGS[car.player]
	var size := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28)
	var rect := Rect2(at - Vector2(size.x * 0.5 + 12, 46), Vector2(size.x + 24, 38))
	_overlay.draw_style_box(_chip(colour, 7), rect)
	_overlay.draw_colored_polygon(
		PackedVector2Array([at + Vector2(-9, -9), at + Vector2(9, -9), at + Vector2(0, 2)]), colour
	)
	_overlay.draw_string(
		_font, rect.position + Vector2(12, 29), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, text_on(colour)
	)
	if car.weapon:
		_draw_weapon(car, rect)


func _draw_weapon(car: Car, tag: Rect2) -> void:
	var text := String(car.weapon.id).capitalize()
	if car.weapon.ammo > 1:
		text += " %d" % car.weapon.ammo
	var size := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18)
	var at := tag.position + Vector2(tag.size.x * 0.5 - size.x * 0.5, -10)
	var back := Rect2(at - Vector2(8, 19), size + Vector2(16, 4))
	_overlay.draw_style_box(_chip(DARK, 5), back)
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
	_overlay.draw_circle(at, r, Color("ff3b24") if hot else Color.WHITE, true, -1, true)
	var size := int(r * 1.35)
	var w := _font.get_string_size("ABC"[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	_overlay.draw_string(
		_font, at + Vector2(-w * 0.5, size * 0.36), "ABC"[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size, INK
	)
	for k in MatchRules.CHARGES_TO_FALL:
		var c := at + Vector2((k - 1) * 17, r + 17)
		_overlay.draw_circle(c, 7.5, INK, true, -1, true)
		_overlay.draw_circle(
			c, 5.0, Color("ff3b24") if k < piece.charges else Color(1, 1, 1, 0.35), true, -1, true
		)
