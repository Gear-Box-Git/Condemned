class_name UiStyle
extends RefCounted
## The look shared by the HUD and the menus: heavy wide Archivo on near-black slabs, white
## for what is selected, and strong colour only for players and warnings.

const INK := Color("141618")
const SLAB := Color(0.08, 0.09, 0.1, 0.88)
const SLAB_LIGHT := Color(0.2, 0.22, 0.24, 0.9)
const PAPER := Color("ffffff")
const SOFT := Color("b9bdc1")
const DIM := Color("7d8387")
const RED := Color("d2311c")
const MEDALS: Array[Color] = [Color("4a4f54"), Color("c07a45"), Color("c9d0d6"), Color("f0b93a")]
const MEDAL_NAMES: Array[String] = ["No medal", "Bronze", "Silver", "Gold"]

static var _fonts := {}


static func font(width := 110.0, weight := 860.0) -> FontVariation:
	var key := Vector2(width, weight)
	if not _fonts.has(key):
		var f := FontVariation.new()
		f.base_font = load("res://assets/fonts/archivo.woff2")
		var ts := TextServerManager.get_primary_interface()
		f.variation_opentype = {ts.name_to_tag("wdth"): width, ts.name_to_tag("wght"): weight}
		_fonts[key] = f
	return _fonts[key]


static func heavy() -> FontVariation:
	return font(125.0, 900.0)


static func plain() -> FontVariation:
	return font(100.0, 560.0)


static func label(text: String, size: int, colour := PAPER, face: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", face if face else font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", colour)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## A paragraph that wraps at `width`.
static func text(words: String, size: int, width: float, colour := PAPER) -> Label:
	var l := label(words, size, colour, plain())
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	return l


static func chip(colour: Color, radius := 8, pad_x := 14, pad_y := 4) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = colour
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	return s


static func panel(colour := SLAB, pad_x := 28, pad_y := 20) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", chip(colour, 10, pad_x, pad_y))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


static func column(gap := 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v


static func row(gap := 12) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", gap)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return h


static func player_chip(p: int, size := 34) -> PanelContainer:
	var colour := Palette.player(p)
	var c := PanelContainer.new()
	c.add_theme_stylebox_override("panel", chip(colour))
	c.add_child(label(GameConfig.PLAYER_TAGS[p], size, text_on(colour)))
	return c


static func text_on(colour: Color) -> Color:
	return INK if colour.get_luminance() > 0.45 else Color.WHITE


## Circle, square, triangle, diamond: a second way to tell players apart.
static func draw_player_shape(on: CanvasItem, p: int, at: Vector2, r: float, colour: Color) -> void:
	match p:
		0:
			on.draw_circle(at, r, colour, true, -1, true)
		1:
			on.draw_rect(Rect2(at - Vector2.ONE * r * 0.86, Vector2.ONE * r * 1.72), colour)
		2:
			on.draw_colored_polygon(
				PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, r * 0.85), at + Vector2(-r, r * 0.85)]), colour
			)
		3:
			var d := r * 1.15
			on.draw_colored_polygon(PackedVector2Array([
				at + Vector2(0, -d), at + Vector2(d, 0), at + Vector2(0, d), at + Vector2(-d, 0)
			]), colour)


## Menu sounds. Falls back to a near one while an event has no sound yet.
static func sound(event: StringName) -> void:
	var spare := {&"ui_error": &"ui_back", &"ui_slider": &"ui_move", &"ui_pause": &"ui_accept"}
	Sfx.play(event if SoundBank.EVENTS.has(event) else spare[event])
