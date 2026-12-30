class_name BaggageTrolley
extends SmallDrop
## A loaded trolley that lets go of its brake and rolls out into a lane.

const START_LATERAL := 13.0

var _body: RigidBody3D
var _from := Transform3D.IDENTITY
var _to := Transform3D.IDENTITY


func setup(map: GameMap, label: String, s: float, side: float, lateral: float) -> void:
	title = label
	radius = 1.8
	fall_seconds = 1.5
	var line := map.routes.main
	at = line.point(s, lateral)
	at.y = 0.07
	var start := line.point(s - 3.0, START_LATERAL * side)
	start.y = 0.0
	var way := at - start
	way.y = 0.0
	_from = Transform3D(Basis.looking_at(way.normalized()), start)
	_to = Transform3D(Basis.looking_at(way.normalized()) * Basis(Vector3.UP, 0.7 * side), at)
	_body = RigidBody3D.new()
	_body.mass = 120.0
	_body.collision_layer = 0
	_body.collision_mask = 0
	_body.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	_body.freeze = true
	_body.angular_damp = 1.5
	_body.linear_damp = 0.8
	TownKit.add_shape(_body, TownKit.box(Vector3(1.4, 0.9, 2.6)), Transform3D(Basis(), Vector3(0, 0.55, 0)))
	TownKit.place(_body, AirPiece.part("drops", "trolley"), Transform3D.IDENTITY)
	add_child(_body)
	_pose(0.0)


func _pose(t: float) -> void:
	var k := 1.0 - (1.0 - t) * (1.0 - t)
	# It holds its line, then jack-knifes as it stops.
	var turn := _from.basis.get_rotation_quaternion().slerp(
		_to.basis.get_rotation_quaternion(), smoothstep(0.6, 1.0, t)
	)
	var rattle := absf(sin(t * 31.0)) * 0.05 * (1.0 - t)
	_body.transform = Transform3D(Basis(turn), _from.origin.lerp(_to.origin, k) + Vector3.UP * rattle)


func loose_body() -> RigidBody3D:
	return _body


func _land() -> void:
	_body.collision_layer = Car.LAYER_DEBRIS
	_body.collision_mask = Car.LAYER_GROUND | Car.LAYER_SCENERY | Car.LAYER_CAR | Car.LAYER_DEBRIS
	_body.freeze = false
	_body.sleeping = true
	_body.add_to_group(&"bot_avoid")
	_body.set_meta(&"avoid_radius", 2.1)
	Fx.dust(get_parent(), at, 0.5, Color(0.55, 0.5, 0.44, 0.4), 6)
