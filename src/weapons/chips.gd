class_name Chips
extends RefCounted
## Knocks bits off the scenery: a scar that stays until the match ends, dust, and crumbs.

const MOST := 48

static var _scar: Texture2D
static var _scars: Array[Node] = []


static func spawn(world: Node3D, at: Vector3, normal: Vector3, strength: float) -> void:
	Fx.heard(world, &"chips", [at, normal, strength])
	var size := lerpf(0.35, 1.5, strength)
	var d := Decal.new()
	d.size = Vector3(size, 0.35, size)
	d.texture_albedo = _texture()
	d.albedo_mix = 0.95
	d.add_to_group(&"keep")
	world.add_child(d)
	d.global_transform = Transform3D(_facing(normal, at), at)
	d.reset_physics_interpolation()
	_scars = _scars.filter(func(n: Variant) -> bool: return is_instance_valid(n))
	_scars.append(d)
	if _scars.size() > MOST:
		(_scars.pop_front() as Node).queue_free()
	Fx.within(1)
	Fx.crumbs(world, at + normal * 0.1, normal, 4 + int(strength * 14.0), 0.05 + 0.09 * strength)
	Fx.within(-1)


## +Y along the wall's normal, turned by where it is so no two look alike.
static func _facing(normal: Vector3, at: Vector3) -> Basis:
	var side := normal.cross(Vector3.UP if absf(normal.y) < 0.9 else Vector3.RIGHT).normalized()
	return Basis(side, normal, side.cross(normal)).rotated(normal, fposmod(at.x * 7.3 + at.y * 3.1 + at.z * 5.7, TAU))


static func _texture() -> Texture2D:
	if _scar == null:
		var noise := FastNoiseLite.new()
		noise.seed = 5
		noise.frequency = 0.045
		noise.fractal_octaves = 3
		var img := Image.create(64, 64, true, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				var r := Vector2(x - 31.5, y - 31.5).length() / 31.5 + noise.get_noise_2d(x, y) * 0.55
				var pale := smoothstep(0.35, 0.55, r)
				var c := Color(0.12, 0.10, 0.09).lerp(Color(0.62, 0.55, 0.48), pale)
				c.a = 1.0 - smoothstep(0.62, 0.72, r)
				img.set_pixel(x, y, c)
		img.generate_mipmaps()
		_scar = ImageTexture.create_from_image(img)
	return _scar
