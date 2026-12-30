class_name LookBack
extends CanvasLayer
## A driving mirror for whoever holds "look back". The one shared camera cannot turn round
## for a single player, so they get a small view behind their car, framed in their colour.

const SIZE := Vector2i(440, 212)
const TOP := 100.0
## Jobs, practice and the tutorial keep their own panel at the top.
const TOP_WITH_PANEL := 270.0
const EDGE := 34.0
const GAP := 16.0
const RIM := 6.0

var runner: MatchRunner

## player -> {view, eye, frame}, made the first time that player looks back
var _mirrors := {}


func is_shown(p: int) -> bool:
	return _mirrors.has(p) and _mirrors[p].frame.visible


## Makes every person's mirror and draws it once, unseen.
func warm_up() -> void:
	for car in runner.cars:
		if runner.config.is_human(car.player):
			var m: Dictionary = _mirror(car.player)
			m.frame.hide()
			_aim(m.eye, car)
			m.view.render_target_update_mode = SubViewport.UPDATE_ONCE


func _wants(car: Car) -> bool:
	# Some solo jobs keep a larger mirror up all the time.
	return (
		car.input.look_back and not car.out and runner.config.is_local(car.player)
		and get_tree().get_first_node_in_group(&"job_mirror") == null
	)


func _process(_dt: float) -> void:
	var up: Array[Car] = runner.cars.filter(_wants)
	for p: int in _mirrors:
		if _mirrors[p].frame.visible and not up.has(runner.cars[p]):
			_mirrors[p].frame.hide()
			_mirrors[p].view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	for car in up:
		var m: Dictionary = _mirror(car.player)
		m.view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		m.frame.position = _place(car.player)
		m.frame.show()
		_aim(m.eye, car)


## Each player's own corner, down the sides: the middle of the screen is the road ahead.
func _place(p: int) -> Vector2:
	var outer := Vector2(SIZE) + Vector2.ONE * RIM * 2.0
	var right := get_viewport().get_visible_rect().size.x - EDGE - outer.x
	var top := TOP if runner.shows_scores() else TOP_WITH_PANEL
	return Vector2(EDGE if p % 2 == 0 else right, top + (p / 2) * (outer.y + GAP))


func _aim(eye: Camera3D, car: Car) -> void:
	var at := car.get_global_transform_interpolated()
	var back := Vector3(at.basis.z.x, 0.0, at.basis.z.z).normalized()
	var from := at.origin + Vector3.UP * 2.3
	eye.look_at_from_position(from, from + back + Vector3.DOWN * 0.12)


func _mirror(p: int) -> Dictionary:
	if _mirrors.has(p):
		return _mirrors[p]
	var view := SubViewport.new()
	view.size = SIZE
	add_child(view)
	var eye := Camera3D.new()
	eye.fov = 52.0
	eye.far = 220.0
	eye.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	view.add_child(eye)
	var look := UiStyle.chip(Palette.player(p), 12)
	look.set_content_margin_all(RIM)
	var frame := PanelContainer.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel", look)
	add_child(frame)
	var glass := TextureRect.new()
	glass.texture = view.get_texture()
	glass.flip_h = true
	glass.custom_minimum_size = Vector2(SIZE)
	frame.add_child(glass)
	_mirrors[p] = {"view": view, "eye": eye, "frame": frame}
	return _mirrors[p]
