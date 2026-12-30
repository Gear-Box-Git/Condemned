class_name LooseStone
extends SmallDrop
## A stone levered off the ledge above the road. It bounces once and lies in a lane until
## somebody shunts it.

var _body: RigidBody3D
var _from := Vector3.ZERO
var _axis := Vector3.RIGHT


## `side` is -1 for the outer face, `height` how far above the road it sits.
func setup(map: GameMap, label: String, s: float, side: float, height: float, lateral: float) -> void:
	title = label
	radius = 1.5
	fall_seconds = 1.35
	var line := map.routes.main
	at = line.point(s, lateral) + Vector3.UP * 0.5
	_from = line.point(s - 1.0, 11.4 * side) + Vector3.UP * (height + 0.45)
	_axis = Vector3.UP.cross(at - _from).normalized()
	_body = RigidBody3D.new()
	_body.mass = 90.0
	_body.collision_layer = 0
	_body.collision_mask = 0
	_body.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	_body.freeze = true
	_body.angular_damp = 2.0
	_body.linear_damp = 0.4
	var mesh := TownKit.mesh(BlastPit.MODELS % "drops", "stone")
	var shape := CollisionShape3D.new()
	shape.shape = mesh.create_convex_shape(true, true)
	_body.add_child(shape)
	TownKit.place(_body, mesh, Transform3D.IDENTITY)
	add_child(_body)
	_pose(0.0)


func _pose(t: float) -> void:
	# Over the edge, straight down, one hop.
	var spot := _from.lerp(at, 1.0 - (1.0 - t) * (1.0 - t))
	var hit := 0.62
	if t < hit:
		spot.y = lerpf(_from.y, at.y, pow(t / hit, 2.0))
	else:
		spot.y = at.y + sin(PI * (t - hit) / (1.0 - hit)) * 0.9
	_body.transform = Transform3D(Basis(_axis, (t - 1.0) * 7.0), spot)


func loose_body() -> RigidBody3D:
	return _body


func _land() -> void:
	_body.collision_layer = Car.LAYER_DEBRIS
	_body.collision_mask = Car.LAYER_GROUND | Car.LAYER_SCENERY | Car.LAYER_CAR | Car.LAYER_DEBRIS
	_body.freeze = false
	_body.sleeping = true
	_body.add_to_group(&"bot_avoid")
	_body.set_meta(&"avoid_radius", 1.7)
	Fx.dust(get_parent(), at, 0.8, Color(0.76, 0.62, 0.46, 0.45), 10)
