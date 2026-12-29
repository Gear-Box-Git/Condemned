class_name MenuStage
extends Node3D
## The real place behind the menus: a map with the four chosen cars parked on its road.
## The camera glides between a few viewpoints as pages change.

const CAR_GAP := 3.1

var map: GameMap
var cars: Array[CarVisual] = []
var camera := Camera3D.new()

var _spot := Transform3D.IDENTITY
var _view: StringName = &"title"
var _from := Transform3D.IDENTITY
var _fov_from := 40.0
var _t := 1.0
var _clock := 0.0
var _shown: Array[String] = ["", "", "", ""]


func _ready() -> void:
	map = GameMap.create(MapInfo.playable(&"old_town"))
	add_child(map)
	map.build()
	var line := map.routes.main
	# A stretch of road with the skyline behind it.
	var s := line.project(Vector3(-20, 0, 39)).x
	_spot = Transform3D(Basis.looking_at(line.tangent(s)), line.point(s, 0.0))
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera.far = 900.0
	add_child(camera)
	camera.make_current()
	for p in 4:
		cars.append(null)
	look_from(&"title", true)


func set_car(p: int, id: StringName, look: Dictionary) -> void:
	var key := "%s %s %s" % [id, look, Palette.player(p)]
	if _shown[p] == key:
		return
	_shown[p] = key
	if cars[p]:
		cars[p].queue_free()
	var v := CarVisual.create(CarSpec.get_spec(id), Palette.player(p))
	v.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(v)
	if v.has_method(&"set_look"):
		v.call(&"set_look", look)
	# Side by side across the road, noses toward the camera.
	v.global_transform = _spot * Transform3D(Basis.IDENTITY, Vector3((1.5 - p) * CAR_GAP, 0.07, 0))
	v.pose(0.0, 0.0, PackedFloat32Array([0, 0, 0, 0]), Vector2.ZERO)
	cars[p] = v


## Screen x of the middle of each car in the garage view.
func car_x(p: int) -> float:
	return camera.unproject_position(cars[p].global_position).x


func look_from(view: StringName, now := false) -> void:
	if view == _view and not now:
		return
	_from = camera.global_transform
	_fov_from = camera.fov
	_view = view
	_t = 1.0 if now else 0.0
	_place()


## Eye and target beside the parked cars, x to their right and -z ahead of them.
func _shot(view: StringName) -> Array:
	match view:
		&"garage":
			return [Vector3(0, 2.7, -12.6), Vector3(0, 0.5, 0), 38.0]
		&"modes":
			return [Vector3(5.6, 1.5, -8.6), Vector3(4.2, 1.2, 0), 46.0]
		&"far":
			return [Vector3(16, 21, -34), Vector3(4, 0, 6), 44.0]
	return [Vector3(4.4, 1.15, -9.8), Vector3(3.4, 2.0, 0), 50.0]


func _place() -> void:
	var shot := _shot(_view)
	var sway := Vector3(sin(_clock * 0.21) * 0.35, sin(_clock * 0.17) * 0.12, 0)
	if _view == &"garage":
		sway = Vector3.ZERO
	var goal := Transform3D(Basis.IDENTITY, _spot * (shot[0] + sway)).looking_at(_spot * (shot[1] as Vector3))
	var k := smoothstep(0.0, 1.0, _t)
	camera.global_transform = _from.interpolate_with(goal, k) if _t < 1.0 else goal
	camera.fov = lerpf(_fov_from, shot[2], k)


func _process(dt: float) -> void:
	_clock += dt
	_t = minf(_t + dt / 0.7, 1.0)
	_place()
