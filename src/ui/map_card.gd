class_name MapCard
extends Control
## A map's picture with its name and the shape of its track.

signal hovered
signal clicked

var map_id: StringName
var large := false
var selected := false
## Order in a cup, 0 when not picked.
var order := 0
var medal := -1

## Kept here: a texture nobody holds is gone before the frame is drawn.
var _picture: Texture2D
var _outline := PackedVector2Array()


static func make(id: StringName, card_size: Vector2, is_large := false) -> MapCard:
	var c := MapCard.new()
	c.map_id = id
	c.large = is_large
	c.custom_minimum_size = card_size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE if is_large else Control.MOUSE_FILTER_STOP
	c.show_map(id)
	return c


func show_map(id: StringName) -> void:
	map_id = id
	_picture = MapInfo.preview(id)
	_outline.clear()
	var plan := GameMap.plan(id)
	var box := Rect2(Vector2(plan[0][0], plan[0][1]), Vector2.ZERO)
	for p: Array in plan:
		box = box.expand(Vector2(p[0], p[1]))
	for p: Array in plan:
		_outline.append((Vector2(p[0], p[1]) - box.get_center()) / maxf(box.size.x, box.size.y * 1.6))
	_outline.append(_outline[0])
	queue_redraw()


func _draw() -> void:
	var box := Rect2(Vector2.ZERO, size)
	var picture := _picture
	var ready_to_play := GameMap.exists(map_id)
	if picture:
		var aspect := size.x / size.y
		var source := Rect2(Vector2.ZERO, picture.get_size())
		if source.size.x / source.size.y > aspect:
			source = Rect2((source.size.x - source.size.y * aspect) * 0.5, 0, source.size.y * aspect, source.size.y)
		draw_texture_rect_region(picture, box, source)
	else:
		draw_rect(box, Color("3a3d40"))
	if large or picture == null:
		var span := Vector2(230, 230) if large and picture else size * 0.62
		var mid := Vector2(size.x - 160, size.y - 95) if large and picture else size * Vector2(0.5, 0.42)
		if large and picture:
			draw_style_box(UiStyle.chip(UiStyle.SLAB, 8), Rect2(mid - Vector2(140, 78), Vector2(280, 156)))
		var points := PackedVector2Array()
		for p in _outline:
			points.append(mid + p * span.x)
		draw_polyline(points, UiStyle.PAPER, 7.0 if large else 5.0, true)
	if not large:
		var font := UiStyle.font()
		draw_rect(Rect2(0, size.y - 40, size.x, 40), UiStyle.PAPER if selected else UiStyle.SLAB)
		var ink := UiStyle.INK if selected else (UiStyle.PAPER if ready_to_play else UiStyle.DIM)
		var words := MapInfo.title(map_id)
		var room := size.x - (46.0 if medal > 0 else 24.0)
		var letters := 22
		while letters > 12 and font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x > room:
			letters -= 1
		draw_string(font, Vector2(12, size.y - 12), words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, ink)
		if medal > 0:
			draw_circle(Vector2(size.x - 22, size.y - 20), 10, UiStyle.MEDALS[medal], true, -1, true)
		if order > 0:
			draw_circle(Vector2(30, 30), 23, UiStyle.INK, true, -1, true)
			draw_circle(Vector2(30, 30), 19, UiStyle.PAPER, true, -1, true)
			var w := font.get_string_size(str(order), HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
			draw_string(font, Vector2(30 - w * 0.5, 39), str(order), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, UiStyle.INK)
	if not ready_to_play:
		draw_rect(box, Color(0.08, 0.09, 0.1, 0.45))
	if selected:
		draw_rect(box.grow(-3), UiStyle.PAPER, false, 6.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		hovered.emit()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		clicked.emit()
