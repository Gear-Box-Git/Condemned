class_name LoosePanel
extends RigidBody3D
## A bonnet or boot blown off a car. Light enough to drive through; the magnet grabs these.


func launch(car: Car, panel: Node3D) -> void:
	mass = 25.0
	collision_layer = Car.LAYER_DEBRIS
	collision_mask = Car.LAYER_GROUND | Car.LAYER_SCENERY | Car.LAYER_CAR
	add_to_group(&"magnetic")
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
