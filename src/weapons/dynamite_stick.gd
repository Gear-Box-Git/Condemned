class_name DynamiteStick
extends RigidBody3D

const FUSE := 2.0
const RADIUS := 6.5

var owner_player := -1

var _left := FUSE
var _light: OmniLight3D


func _ready() -> void:
	mass = 8.0
	linear_damp = 1.5
	angular_damp = 3.0
	collision_layer = Car.LAYER_DEBRIS
	collision_mask = Car.LAYER_GROUND | Car.LAYER_SCENERY
	add_to_group(&"bot_avoid")
	set_meta(&"avoid_radius", 4.0)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.5, 0.3, 0.6)
	shape.shape = box
	add_child(shape)
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.62, 0.06, 0.04)
	red.roughness = 0.6
	for i in 3:
		var m := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.1
		c.bottom_radius = 0.1
		c.height = 0.75
		m.mesh = c
		m.material_override = red
		m.rotation.x = PI / 2
		m.position = Vector3((i - 1) * 0.21, 0.05 if i != 1 else 0.17, 0)
		add_child(m)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.35, 0.1)
	_light.omni_range = 5.0
	_light.position.y = 0.6
	add_child(_light)


func _physics_process(dt: float) -> void:
	_left -= dt
	_light.light_energy = 5.0 if fmod(_left * (3.0 + (FUSE - _left) * 4.0), 1.0) > 0.5 else 0.3
	if _left <= 0.0:
		_burst()


func _burst() -> void:
	var at := global_position
	for car: Car in get_tree().get_nodes_in_group(&"cars"):
		if car.out:
			continue
		var to := car.global_position - at
		var d := to.length()
		if d > RADIUS:
			continue
		var k := 1.0 - d / RADIUS
		var dir := (to.normalized() + Vector3.UP * 0.7).normalized()
		car.take_hit(car.global_position - to.normalized() * 1.5 + Vector3.UP * 0.4, dir, 0.12 + 0.34 * k, owner_player)
		car.apply_central_impulse(dir * car.mass * (3.0 + 8.0 * k))
		car.apply_torque_impulse(Vector3.UP * car.inertia.y * k * (1.5 if to.cross(car.forward()).y > 0.0 else -1.5))
	Bus.explosion.emit(at, 1.0)
	Fx.explosion(get_parent(), at, 1.0)
	Fx.scorch(get_parent(), at, 2.2)
	queue_free()
