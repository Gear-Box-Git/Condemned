class_name LandingMarker
extends Node3D
## Red hazard area on the ground showing where something is about to land.

const RINGS := 6

var outline := PackedVector2Array()
var lift := 0.12


func _ready() -> void:
	# Drawn in world terms, whatever its parent has been through.
	top_level = true
	global_transform = Transform3D.IDENTITY
	var m := MeshInstance3D.new()
	m.mesh = _sheet()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://src/map/landing_marker.gdshader")
	var tint := Palette.warning().srgb_to_linear()
	mat.set_shader_parameter(&"tint", Vector3(tint.r, maxf(tint.g, 0.05), maxf(tint.b, 0.02)))
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)


## Rings toward the middle let the shader draw a hard edge, and let the sheet follow slopes.
## Corners are shared, because each one looks for the ground and that takes time.
func _sheet() -> Mesh:
	var mid := Vector2.ZERO
	for p in outline:
		mid += p / outline.size()
	var rim := PackedVector2Array()
	for i in outline.size():
		var b := outline[(i + 1) % outline.size()]
		var steps := maxi(int(outline[i].distance_to(b) / 2.0), 1)
		for k in steps:
			rim.append(outline[i].lerp(b, k / float(steps)))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var middle := _ground(mid) + lift
	for p in rim:
		for r in RINGS + 1:
			var v := p.lerp(mid, r / float(RINGS))
			st.set_uv(Vector2(r / float(RINGS), v.distance_to(mid)))
			st.add_vertex(Vector3(v.x, middle if r == RINGS else _ground(v) + lift, v.y))
	for i in rim.size():
		var a := i * (RINGS + 1)
		var b := (i + 1) % rim.size() * (RINGS + 1)
		for r in RINGS:
			for k: int in [a + r, b + r, b + r + 1, a + r, b + r + 1, a + r + 1]:
				st.add_index(k)
	return st.commit()


func _ground(v: Vector2) -> float:
	var q := PhysicsRayQueryParameters3D.create(
		Vector3(v.x, 30, v.y), Vector3(v.x, -20, v.y), Car.LAYER_GROUND
	)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return 0.0 if hit.is_empty() else hit.position.y
