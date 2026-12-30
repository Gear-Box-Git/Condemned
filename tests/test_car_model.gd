extends TestSuite
## The car models against what the simulation expects of them.

const NODES: Array[StringName] = [
	&"body", &"bonnet", &"boot", &"side_l", &"side_r", &"wheel_fl", &"wheel_fr", &"wheel_rl", &"wheel_rr", &"engine"
]
const FRESH := [0.0, 0.0, 0.0, 0.0]


func _make(id: StringName) -> CarModel:
	var v := CarVisual.create(CarSpec.get_spec(id), Color.RED)
	add_child(v)
	return v as CarModel


func test_nodes_and_hubs() -> void:
	for id in CarSpec.ids():
		var m := _make(id)
		check(m != null, "%s uses CarModel" % id)
		for n in NODES:
			check(m.parts.has(n), "%s has %s" % [id, n])
		for i in 4:
			var wheel: MeshInstance3D = m.parts[CarModel.WHEELS[i]]
			var want := m.spec.wheel_position(i)
			check(wheel.position.distance_to(want) < 0.002, "%s hub %d at %s, want %s" % [id, i, wheel.position, want])
			var box := wheel.mesh.get_aabb()
			check(absf(box.size.y * 0.5 - m.spec.wheel_radius) < 0.02, "%s wheel %d radius" % [id, i])
			check(absf(box.get_center().y) < 0.01 and absf(box.get_center().z) < 0.01, "%s wheel %d centred" % [id, i])
		m.free()


func test_every_car_is_complete() -> void:
	for id in CarSpec.ids():
		check(CarModel.ENGINE_AT.has(id), "%s: smoke has a place" % id)
		check(CarModel.MOUNT_AT.has(id), "%s: a weapon has a place" % id)
		check(CarVoice.ENGINES.has(id), "%s has an engine sound" % id)
		check(PlayersScreen.NOTES.has(id), "%s is described" % id)
		for layer in SoundBank.LAYERS:
			check(ResourceLoader.exists(SoundBank.engine_file(id, layer)), "%s has the sound %s" % [id, layer])


func test_triangle_budget() -> void:
	for id in CarSpec.ids():
		var m := _make(id)
		var count := 0
		for part: MeshInstance3D in m.parts.values():
			for s in part.mesh.get_surface_count():
				count += part.mesh.surface_get_array_index_len(s) / 3
		check(count > 20000 and count <= 40000, "%s has %d triangles" % [id, count])
		m.free()


func test_every_material_is_known() -> void:
	for id in CarSpec.ids():
		var m := _make(id)
		for k: String in m.materials:
			check(k == "paint" or k == "glass" or CarModel.LOOKS.has(k), "%s: material %s has a look" % [id, k])
		m.free()


func test_damage_then_repair() -> void:
	for id in CarSpec.ids():
		var m := _make(id)
		var paint: ShaderMaterial = m.materials["paint"]
		var before := _state(m)
		for i in 20:
			m.dent(Vector3(sin(i * 1.7), 0.8, cos(i * 2.3) * 2.0), Vector3(-sin(i * 1.7), 0, 0.2), 0.05 * i)
		m.set_damage(PackedFloat32Array([0.9, 0.5, 0.4, 0.3]), 0.9)
		m.pose(0.2, 1.0, PackedFloat32Array([0.05, 0.0, -0.05, 0.2]), Vector2(0.03, 0.05))
		equal(paint.get_shader_parameter(&"dent_count"), CarModel.MAX_DENTS, "%s dents are capped" % id)
		for zone in 4:
			var loose := m.detach_panel(zone)
			check(loose != null, "%s zone %d gives a panel" % [id, zone])
			check(m.detach_panel(zone) == null, "%s zone %d only once" % [id, zone])
			check(not m.parts[CarModel.PANELS[zone]].visible, "%s zone %d hidden" % [id, zone])
			if loose:
				m.add_child(loose)
		check(m.parts[&"engine"].visible, "%s engine shows" % id)
		m.set_brake_lights(true)
		m.set_wreck(true)
		equal(m._fire.emitting, true, "%s burns" % id)
		m.repair()
		m.pose(0.0, 0.0, PackedFloat32Array(FRESH), Vector2.ZERO)
		var after := _state(m)
		for k: String in before:
			equal(after[k], before[k], "%s %s after repair" % [id, k])
		await get_tree().process_frame
		m.free()


## Everything a repair has to put back.
func _state(m: CarModel) -> Dictionary:
	var out := {"smoke": m._smoke.emitting, "fire": m._fire.emitting, "light": m._light.visible}
	for id: StringName in m.parts:
		out[String(id)] = [m.parts[id].visible, m.parts[id].position.snappedf(0.001), m.parts[id].rotation.snappedf(0.001)]
	for id: String in m.materials:
		for u: StringName in [&"dent_count", &"dent_at", &"dent_push", &"zones", &"total_wear", &"burnt", &"glow_energy"]:
			out["%s %s" % [id, u]] = m.materials[id].get_shader_parameter(u)
	return out
