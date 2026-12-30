class_name OilDrum
extends SmallDrop
## A drum that rolls off the pavement into a lane and stops there on its side. It weighs
## little, so a car can shunt it, at a price.

const DRUM_RADIUS := 0.3
const START_LATERAL := 10.7
const START_HEIGHT := 0.9

## Another map may bring its own, with the same node names.
var model := "res://maps/old_town/models/drops.glb"
var _body: RigidBody3D
var _from := Vector3.ZERO
var _roll := Vector3.RIGHT
var _axis_turn := Basis.IDENTITY


func setup(map: GameMap, label: String, s: float, side: float, lateral: float) -> void:
	title = label
	radius = 1.3
	fall_seconds = 1.3
	var line := map.routes.main
	at = line.point(s, lateral)
	at.y = DRUM_RADIUS + 0.06
	_from = line.point(s - 1.5, START_LATERAL * side)
	_from.y = START_HEIGHT
	var way := at - _from
	way.y = 0.0
	_roll = Vector3.UP.cross(way.normalized())
	# The model stands up; lay its axis along the axle it rolls on.
	_axis_turn = Basis(Quaternion(Vector3.UP, _roll))
	_body = RigidBody3D.new()
	_body.mass = 38.0
	_body.collision_layer = 0
	_body.collision_mask = 0
	_body.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	_body.freeze = true
	_body.angular_damp = 1.2
	_body.linear_damp = 0.3
	var shape := CollisionShape3D.new()
	var tube := CylinderShape3D.new()
	tube.radius = DRUM_RADIUS
	tube.height = 0.88
	shape.shape = tube
	_body.add_child(shape)
	var root := (load(model) as PackedScene).instantiate()
	MatLib.apply(root)
	var m := root.find_child("drum") as MeshInstance3D
	m.owner = null
	m.get_parent().remove_child(m)
	_body.add_child(m)
	root.free()
	add_child(_body)
	_pose(0.0)


func _pose(t: float) -> void:
	# Off its stack, over the kerb with a hop, then slowing to a stop.
	var k := 1.0 - (1.0 - t) * (1.0 - t)
	var spot := _from.lerp(at, k)
	var drop := lerpf(START_HEIGHT, 0.44, smoothstep(0.0, 0.16, t))
	var kerb := smoothstep(0.30, 0.42, k)
	spot.y = lerpf(drop, at.y, kerb) + absf(sin(PI * clampf((t - 0.2) / 0.32, 0.0, 1.0))) * 0.2
	var way := Vector2(at.x - _from.x, at.z - _from.z).length()
	_body.transform = Transform3D(Basis(_roll, (k - 1.0) * way / DRUM_RADIUS) * _axis_turn, spot)


func loose_body() -> RigidBody3D:
	return _body


func _land() -> void:
	_body.collision_layer = Car.LAYER_DEBRIS
	_body.collision_mask = Car.LAYER_GROUND | Car.LAYER_SCENERY | Car.LAYER_CAR | Car.LAYER_DEBRIS
	_body.freeze = false
	_body.sleeping = true
	_body.add_to_group(&"bot_avoid")
	_body.set_meta(&"avoid_radius", 1.6)
	Fx.dust(get_parent(), at, 0.4, Color(0.55, 0.5, 0.44, 0.4), 6)
