extends Node3D
## Makes the map select picture for a map. Usage: tools/make_preview.sh old_town [...]
## Looks from the south over the whole track. Options: --mask=N, --pitch=DEGREES, --fill=0.9


func _ready() -> void:
	var pitch := 42.0
	var fill := 1.0
	var mask := 0
	var ids: Array[StringName] = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mask="):
			mask = int(a.get_slice("=", 1))
		elif a.begins_with("--pitch="):
			pitch = float(a.get_slice("=", 1))
		elif a.begins_with("--fill="):
			fill = float(a.get_slice("=", 1))
		else:
			ids.append(StringName(a))
	for id in ids:
		RenderingServer.render_loop_enabled = false
		var map := GameMap.create(id)
		add_child(map)
		map.build()
		await get_tree().physics_frame
		map.set_mask(mask)
		await get_tree().physics_frame
		var line := map.routes.main
		var box := AABB(line.point(0.0, 0.0), Vector3.ZERO)
		var s := 0.0
		while s < line.length:
			box = box.expand(line.point(s, 0.0))
			s += 5.0
		var cam := Camera3D.new()
		cam.fov = 30.0
		cam.far = 2000.0
		cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(cam)
		var half := maxf(box.size.x / 1.7778, box.size.z * sin(deg_to_rad(pitch))) * 0.5
		var away := (half * 1.18 / tan(deg_to_rad(cam.fov * 0.5)) + box.size.z * 0.3) / fill
		var back := Vector3(0, sin(deg_to_rad(pitch)), cos(deg_to_rad(pitch))) * away
		cam.look_at_from_position(box.get_center() + back, box.get_center())
		cam.make_current()
		# From this far up the game's haze and short shadows would hide the map.
		for sun: DirectionalLight3D in map.find_children("*", "DirectionalLight3D", true, false):
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			sun.directional_shadow_max_distance = away * 2.0
		for env: WorldEnvironment in map.find_children("*", "WorldEnvironment", true, false):
			env.environment = env.environment.duplicate()
			env.environment.fog_density *= 0.15
			env.environment.volumetric_fog_enabled = false
		RenderingServer.render_loop_enabled = true
		for i in 2:
			await RenderingServer.frame_post_draw
		RenderingServer.render_loop_enabled = false
		var img := get_viewport().get_texture().get_image()
		img.resize(960, 540, Image.INTERPOLATE_LANCZOS)
		DirAccess.make_dir_recursive_absolute("res://assets/previews")
		img.save_webp("res://assets/previews/%s.webp" % id, true, 0.86)
		print("saved ", id)
		cam.queue_free()
		map.queue_free()
		await get_tree().process_frame
	# A normal quit can hang for minutes with software Vulkan. Everything is saved by now.
	OS.kill(OS.get_process_id())
