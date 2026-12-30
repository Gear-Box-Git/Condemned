class_name Tracer
extends MeshInstance3D
## A rivet streak and its spark. Cosmetic.

var _life := 0.07


static func spawn(world: Node3D, from: Vector3, to: Vector3, spark: bool) -> void:
	Fx.heard(world, &"tracer", [from, to, spark])
	var t := Tracer.new()
	var m := BoxMesh.new()
	m.size = Vector3(0.05, 0.05, maxf(from.distance_to(to), 0.1))
	t.mesh = m
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(3.0, 2.0, 0.8)
	t.material_override = mat
	t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(t)
	if from.distance_squared_to(to) > 0.01:
		t.look_at_from_position((from + to) * 0.5, to, Vector3.UP)
	t.reset_physics_interpolation()
	if spark:
		Fx.within(1)
		Fx.sparks(world, to, 6)
		Fx.within(-1)


func _process(dt: float) -> void:
	_life -= dt
	if _life <= 0.0:
		queue_free()
