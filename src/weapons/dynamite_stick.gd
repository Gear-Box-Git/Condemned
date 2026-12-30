class_name DynamiteStick
extends RigidBody3D
## A lit bundle. Blinks faster as the fuse runs down, then goes off and dents the road.

const FUSE := 2.0
const RADIUS := 6.5

var owner_player := -1
## A copy on a joining computer: it blinks, and the host says when it goes off.
var replica := false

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
	add_to_group(&"magnetic")
	add_to_group(NetProps.GROUP)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.5, 0.26, 0.75)
	shape.shape = box
	add_child(shape)
	add_child(WeaponArt.part(&"stick"))
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.35, 0.1)
	_light.omni_range = 5.0
	_light.position.y = 0.6
	add_child(_light)


func _physics_process(dt: float) -> void:
	_left -= dt
	_light.light_energy = 5.0 if fmod(_left * (3.0 + (FUSE - _left) * 4.0), 1.0) > 0.5 else 0.3
	if _left <= 0.0 and not replica:
		_burst()


func net_kind() -> StringName:
	return &"dynamite"


func net_args() -> Array:
	return [_left]


static func net_make(runner: MatchRunner, args: Array) -> Node3D:
	var stick := DynamiteStick.new()
	stick.replica = true
	stick._left = float(args[0])
	runner.world.add_child(stick)
	NetProps.still(stick)
	return stick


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
		var at_car := car.global_position - to.normalized() * 1.5 + Vector3.UP * 0.4
		var spin := k * (1.5 if to.cross(car.forward()).y > 0.0 else -1.5)
		Blow.strike(car, at_car, dir, 0.15 + 0.45 * k, dir * (3.0 + 8.0 * k), spin, owner_player)
	Bus.explosion.emit(at, 1.0)
	Fx.explosion(get_parent(), at, 1.0)
	Fx.scorch(get_parent(), at, 2.6)
	RoadDent.blast(get_parent(), at)
	queue_free()
