class_name JobMirror
extends CanvasLayer
## A driving mirror along the top of the screen: the view back up the road from the
## player's roof. The chase camera looks ahead, so this is how you see what is coming.

const SIZE := Vector2(560, 270)
const TOP := 26.0
const RIM := 7.0

var car: Car
var line: TrackLine

var _view: SubViewport
var _eye: Camera3D
var _frame: PanelContainer


func _ready() -> void:
	add_to_group(&"job_mirror")
	_view = SubViewport.new()
	_view.size = Vector2i(SIZE)
	add_child(_view)
	_eye = Camera3D.new()
	_eye.fov = 74.0
	_eye.far = 260.0
	_eye.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_view.add_child(_eye)
	var look := StyleBoxFlat.new()
	look.bg_color = Color(0.05, 0.05, 0.06)
	look.set_corner_radius_all(16)
	look.set_content_margin_all(RIM)
	_frame = PanelContainer.new()
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_theme_stylebox_override("panel", look)
	add_child(_frame)
	var glass := TextureRect.new()
	glass.texture = _view.get_texture()
	glass.flip_h = true
	glass.custom_minimum_size = SIZE
	_frame.add_child(glass)


func _process(_dt: float) -> void:
	var idle := get_viewport().disable_3d
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED if idle else SubViewport.UPDATE_ALWAYS
	_frame.reset_size()
	_frame.position = Vector2((_frame.get_viewport_rect().size.x - _frame.size.x) * 0.5, TOP)
	var at := car.get_global_transform_interpolated().origin
	var back := -line.smooth_tangent(car.spot.s - 14.0, 10.0)
	back.y = 0.34
	_eye.look_at_from_position(at + Vector3.UP * 2.4, at + Vector3.UP * 2.4 + back)
