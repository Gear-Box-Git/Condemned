class_name LandingMarker
extends Node3D
## Red hazard area on the ground showing where something is about to land.

var outline := PackedVector2Array()
var lift := 0.12


func _ready() -> void:
	# Drawn in world terms, whatever its parent has been through.
	top_level = true
	global_transform = Transform3D.IDENTITY
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mid := Vector2.ZERO
	for p in outline:
		mid += p / outline.size()
	# Rings toward the middle let the shader draw a hard edge, and let the sheet follow slopes.
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		var steps := maxi(int(a.distance_to(b) / 2.0), 1)
		for k in steps:
			var p := a.lerp(b, k / float(steps))
			var q := a.lerp(b, (k + 1.0) / steps)
			for r in 6:
				var f0 := r / 6.0
				var f1 := (r + 1) / 6.0
				var quad := [
					[p.lerp(mid, f0), f0], [q.lerp(mid, f0), f0],
					[q.lerp(mid, f1), f1], [p.lerp(mid, f1), f1]
				]
				for j: int in [0, 1, 2, 0, 2, 3]:
					var v: Vector2 = quad[j][0]
					st.set_uv(Vector2(quad[j][1], v.distance_to(mid)))
					st.add_vertex(Vector3(v.x, _ground(v) + lift, v.y))
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://src/map/landing_marker.gdshader")
	var tint := Palette.warning().srgb_to_linear()
	mat.set_shader_parameter(&"tint", Vector3(tint.r, maxf(tint.g, 0.05), maxf(tint.b, 0.02)))
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)


func _ground(v: Vector2) -> float:
	var q := PhysicsRayQueryParameters3D.create(
		Vector3(v.x, 30, v.y), Vector3(v.x, -20, v.y), Car.LAYER_GROUND
	)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return 0.0 if hit.is_empty() else hit.position.y
