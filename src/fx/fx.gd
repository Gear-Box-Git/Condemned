class_name Fx
extends RefCounted
## Short-lived effects. Everything is self-freeing and capped; smoke stays low, thin and
## off the driving line so it never hides the road.


## Set by the host of a networked match: called with (name, arguments) for every effect made
## under `tapped`, so the other computers can show it too.
static var tap := Callable()
static var tapped: Node
## Above 0 while one effect is making others that belong to it.
static var _within := 0


## Effects call this first with what they were asked for.
static func heard(parent: Node, what: StringName, args: Array) -> void:
	if parent == tapped and _within == 0 and tap.is_valid():
		tap.call(what, args)


## An effect elsewhere that makes these as parts of itself: 1 before, -1 after.
static func within(change: int) -> void:
	_within += change


## Show an effect that heard() reported on another computer.
static func replay(parent: Node3D, what: StringName, args: Array) -> void:
	match what:
		&"sparks":
			sparks(parent, args[0], args[1])
		&"explosion":
			explosion(parent, args[0], args[1])
		&"dust":
			dust(parent, args[0], args[1], args[2], args[3])
		&"scorch":
			scorch(parent, args[0], args[1])
		&"flash":
			flash(parent, args[0], args[1])
		&"crumbs":
			crumbs(parent, args[0], args[1], args[2], args[3])
		&"splash":
			splash(parent, args[0], args[1], args[2])
		&"chips":
			Chips.spawn(parent, args[0], args[1], args[2])
		&"tracer":
			Tracer.spawn(parent, args[0], args[1], args[2])


static func _burst(
	parent: Node, at: Vector3, amount: int, life: float, mat: ParticleProcessMaterial, mesh: Mesh
) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.95
	p.process_material = mat
	p.draw_pass_1 = mesh
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	p.global_position = at
	p.reset_physics_interpolation()
	p.emitting = true
	p.finished.connect(p.queue_free)
	return p


static func puff_mesh(size: float, colour: Color, energy := 0.0) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.albedo_texture = _soft_dot()
	m.albedo_color = colour
	m.vertex_color_use_as_albedo = true
	m.proximity_fade_enabled = true
	m.proximity_fade_distance = 0.6
	if energy > 0.0:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_color = Color(colour.r * energy, colour.g * energy, colour.b * energy, colour.a)
	q.material = m
	return q


static var _dot: Texture2D


static func _soft_dot() -> Texture2D:
	if _dot == null:
		var noise := FastNoiseLite.new()
		noise.frequency = 0.035
		noise.fractal_octaves = 4
		var img := Image.create(128, 128, true, Image.FORMAT_RGBA8)
		for y in 128:
			for x in 128:
				var d := Vector2(x - 63.5, y - 63.5).length() / 63.5
				var n := noise.get_noise_2d(x, y) * 0.5 + 0.5
				var a := clampf((1.0 - d) * 1.7 - (1.0 - n) * 0.75, 0.0, 1.0)
				img.set_pixel(x, y, Color(1, 1, 1, a * a * (3.0 - 2.0 * a)))
		img.generate_mipmaps()
		_dot = ImageTexture.create_from_image(img)
	return _dot


static func _fade(from: Color, to: Color) -> GradientTexture1D:
	var g := Gradient.new()
	g.set_color(0, from)
	g.set_color(1, to)
	var t := GradientTexture1D.new()
	t.gradient = g
	return t


static func sparks(parent: Node, at: Vector3, amount: int) -> void:
	heard(parent, &"sparks", [at, amount])
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3.UP
	m.spread = 75.0
	m.initial_velocity_min = 4.0
	m.initial_velocity_max = 11.0
	m.gravity = Vector3(0, -16, 0)
	m.scale_min = 0.5
	m.color = Color(3.5, 1.9, 0.6)
	var b := BoxMesh.new()
	b.size = Vector3(0.05, 0.05, 0.05)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	b.material = mat
	_burst(parent, at, amount, 0.45, m, b)


static func explosion(parent: Node, at: Vector3, size: float) -> void:
	heard(parent, &"explosion", [at, size])
	var fire := ParticleProcessMaterial.new()
	fire.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	fire.emission_sphere_radius = 0.7 * size
	fire.direction = Vector3.UP
	fire.spread = 80.0
	fire.initial_velocity_min = 2.0 * size
	fire.initial_velocity_max = 8.0 * size
	fire.damping_min = 6.0
	fire.damping_max = 9.0
	fire.gravity = Vector3(0, 3, 0)
	fire.angle_min = 0.0
	fire.angle_max = 360.0
	fire.color_ramp = _fade(Color(1, 0.75, 0.35, 1), Color(0.5, 0.05, 0.0, 0))
	_burst(parent, at + Vector3.UP * 0.6, 22, 0.55, fire, puff_mesh(2.6 * size, Color(1.0, 0.55, 0.2), 2.2))
	_within += 1
	dust(parent, at, size, Color(0.13, 0.12, 0.11, 0.55), 16)
	sparks(parent, at + Vector3.UP * 0.4, 26)
	_within -= 1
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.6, 0.25)
	light.light_energy = 14.0 * size
	light.omni_range = 16.0 * size
	parent.add_child(light)
	light.global_position = at + Vector3.UP * 1.6
	var t := light.create_tween()
	t.tween_property(light, "light_energy", 0.0, 0.35)
	t.tween_callback(light.queue_free)


static func dust(parent: Node, at: Vector3, size: float, colour: Color, amount := 20) -> void:
	heard(parent, &"dust", [at, size, colour, amount])
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = size
	m.direction = Vector3.UP
	m.spread = 85.0
	m.initial_velocity_min = 1.5 * size
	m.initial_velocity_max = 5.0 * size
	m.damping_min = 3.0
	m.damping_max = 6.0
	m.gravity = Vector3(0.6, 0.5, 0)
	m.angle_max = 360.0
	m.scale_min = 0.7
	m.scale_max = 1.5
	m.color_ramp = _fade(Color(1, 1, 1, 1), Color(1, 1, 1, 0))
	_burst(parent, at + Vector3.UP * 0.4, amount, 1.7, m, puff_mesh(2.2 * maxf(size, 0.6), colour))


static func scorch(parent: Node, at: Vector3, radius: float) -> void:
	heard(parent, &"scorch", [at, radius])
	var d := Decal.new()
	# Shallow, so it marks the road and not the cars that drive over it.
	d.size = Vector3(radius * 2.0, 0.5, radius * 2.0)
	d.texture_albedo = _soft_dot()
	d.modulate = Color(0.02, 0.018, 0.015)
	d.albedo_mix = 0.9
	d.add_to_group(&"keep")
	parent.add_child(d)
	d.global_position = at
	d.cull_mask = 1


## A muzzle flash: one bright puff and a light, gone in a blink.
static func flash(parent: Node, at: Vector3, size: float) -> void:
	heard(parent, &"flash", [at, size])
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.75, 0.4)
	light.light_energy = 5.0 * size
	light.omni_range = 7.0 * size
	parent.add_child(light)
	light.global_position = at
	light.reset_physics_interpolation()
	var glow := MeshInstance3D.new()
	glow.mesh = puff_mesh(0.9 * size, Color(1.0, 0.7, 0.3), 3.0)
	(glow.mesh.surface_get_material(0) as BaseMaterial3D).billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	light.add_child(glow)
	var t := light.create_tween()
	t.tween_interval(0.06)
	t.tween_callback(light.queue_free)


## Broken bits thrown off a surface, with a little dust.
static func crumbs(parent: Node, at: Vector3, normal: Vector3, amount: int, size: float) -> void:
	heard(parent, &"crumbs", [at, normal, amount, size])
	var m := ParticleProcessMaterial.new()
	m.direction = (normal + Vector3.UP * 0.5).normalized()
	m.spread = 40.0
	m.initial_velocity_min = 2.0
	m.initial_velocity_max = 7.0
	m.gravity = Vector3(0, -16, 0)
	m.angle_max = 360.0
	m.scale_min = 0.5
	m.scale_max = 1.5
	m.color = Color(0.42, 0.33, 0.27)
	var b := BoxMesh.new()
	b.size = Vector3(size, size * 0.7, size * 1.3)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	b.material = mat
	_burst(parent, at, amount, 0.7, m, b)
	_within += 1
	dust(parent, at, 0.25 + size * 2.0, Color(0.6, 0.53, 0.46, 0.35), 4)
	_within -= 1


## Wet drops flung up and out.
static func splash(parent: Node, at: Vector3, colour: Color, amount: int) -> void:
	heard(parent, &"splash", [at, colour, amount])
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = 0.6
	m.direction = Vector3.UP
	m.spread = 55.0
	m.initial_velocity_min = 2.0
	m.initial_velocity_max = 5.5
	m.gravity = Vector3(0, -15, 0)
	m.scale_min = 0.5
	m.scale_max = 1.6
	m.color = colour
	var s := SphereMesh.new()
	s.radius = 0.09
	s.height = 0.18
	s.radial_segments = 6
	s.rings = 3
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.35
	s.material = mat
	_burst(parent, at, amount, 0.6, m, s)
