class_name LoosePanel
extends RigidBody3D
## A bonnet or boot blown off a car. Light enough to drive through; the magnet grabs these.

var player := 0
var zone := 0


func launch(car: Car, panel: Node3D, from_zone: int) -> void:
	player = car.player
	zone = from_zone
	mass = 25.0
	collision_layer = Car.LAYER_DEBRIS
	collision_mask = Car.LAYER_GROUND | Car.LAYER_SCENERY | Car.LAYER_CAR
	add_to_group(&"magnetic")
	add_to_group(NetProps.GROUP)
	global_transform = car.global_transform * panel.transform
	panel.transform = Transform3D.IDENTITY
	add_child(panel)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.4, 0.1, 1.1)
	shape.shape = box
	add_child(shape)
	add_collision_exception_with(car)
	linear_velocity = car.linear_velocity * 0.8 + Vector3.UP * 7.0
	angular_velocity = car.global_basis.x * 6.0 + Vector3(0, 2.0, 1.0)


func net_kind() -> StringName:
	return &"panel"


func net_args() -> Array:
	return [player, zone]


static func net_make(runner: MatchRunner, args: Array) -> Node3D:
	var panel := runner.cars[int(args[0])].visual.detach_panel(int(args[1]))
	if panel == null:
		return null
	var body := LoosePanel.new()
	body.add_to_group(NetProps.GROUP)
	runner.world.add_child(body)
	NetProps.still(body)
	panel.transform = Transform3D.IDENTITY
	body.add_child(panel)
	return body
