class_name SmallDrop
extends Node3D
## Something small the second player out can drop: a sign, a barrel. Set `at`, `title` and
## override the hooks. It stays where it lands until the match ends.

const WARNING_SECONDS := 3.0

var title := "Barrel"
## Landing point in the world and the radius that hurts.
var at := Vector3.ZERO
var radius := 1.6
var fall_seconds := 0.8
var used := false

var _t := -1.0
var _landed := false
var _marker: LandingMarker


## Override: pose for t in 0..1, 0 hanging, 1 on the ground. t alone decides.
func _pose(_t: float) -> void:
	pass


## Override: called once on landing; make it solid or loose.
func _land() -> void:
	pass


func drop() -> void:
	used = true
	_t = 0.0
	_marker = LandingMarker.new()
	var spot := place()
	for i in 12:
		var a := TAU * i / 12.0
		_marker.outline.append(Vector2(spot.x, spot.z) + Vector2.from_angle(a) * radius)
	get_parent().add_child(_marker)
	Bus.small_drop_warning.emit(spot, WARNING_SECONDS)


## Skip ahead in the warning: a networked match heard of it this many seconds late.
func catch_up(seconds: float) -> void:
	if _t >= 0.0:
		_t += minf(seconds, WARNING_SECONDS)


## Override if a car can push it about once it has landed.
func loose_body() -> RigidBody3D:
	return null


## Where it lands in the world: a drop may stand on something that has itself come down.
func place() -> Vector3:
	return global_transform * at


func _physics_process(dt: float) -> void:
	if _t < 0.0 or _landed:
		return
	_t += dt
	var f := (_t - WARNING_SECONDS) / fall_seconds
	if f <= 0.0:
		return
	_pose(minf(f, 1.0))
	if f >= 1.0:
		_landed = true
		_marker.queue_free()
		var spot := place()
		for car: Car in get_tree().get_nodes_in_group(&"cars"):
			if not car.out and car.global_position.distance_to(spot) < radius + 1.0:
				car.take_hit(spot + Vector3.UP, Vector3.DOWN, 0.4, -1)
				car.apply_central_impulse(Vector3.UP * car.mass * 2.0)
		_land()
		Bus.small_drop_landed.emit(spot)
