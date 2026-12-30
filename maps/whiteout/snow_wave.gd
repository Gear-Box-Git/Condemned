class_name SnowWave
extends Node3D
## The solo job's avalanche: a wall of snow blocks that rolls down the road between the
## banks. Everything is placed from how far the front has come, so it can never lag behind
## what the job says.

## Metres of snow behind the front, and across it.
const TAIL := 46.0
const HALF := 8.2
const TALL := 6.4
const BLOCKS := 210
## No powder this near the camera, metres.
const CLEAR := 24.0
const RINGS := 24
const ACROSS := 8

var _map: Whiteout
var _line: TrackLine
var _s := 0.0
var _speed := 0.0
## 1 while it runs, down to 0 as the last of it settles.
var _depth := 0.0
var _puff := 0.0
var _blocks: Array[MultiMeshInstance3D] = []
## Per block: [how far behind, across, height, size, spin axis, turn rate]
var _seeds: Array = []
var _bed: MeshInstance3D
var _bed_mesh := ArrayMesh.new()
var _index := PackedInt32Array()


func setup(map: Whiteout) -> void:
	_map = map
	_line = map.routes.main
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	for id: String in ["clod_a", "clod_b"]:
		var mesh := SnowDressing.part("snow", id)
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = mesh
		many.instance_count = BLOCKS / 2
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		node.material_override = MatLib.get_material(&"snow")
		node.custom_aabb = AABB(Vector3(-150, -5, -150), Vector3(300, 40, 300))
		add_child(node)
		_blocks.append(node)
		# So a size of 1 is a block one metre across.
		var unit := 1.0 / maxf(mesh.get_aabb().get_longest_axis_size(), 0.01)
		for i in BLOCKS / 2:
			var back := TAIL * pow(rng.randf(), 2.2)
			var axis := Vector3(1.0, rng.randf_range(-0.4, 0.4), rng.randf_range(-0.4, 0.4)).normalized()
			var size := rng.randf_range(0.9, 3.0)
			var turn := rng.randf_range(0.3, 0.6)
			_seeds.append([back, rng.randf_range(-HALF, HALF), rng.randf_range(-0.3, 0.5), size * unit, axis, turn])
	for i in RINGS:
		for k in ACROSS:
			var a := i * (ACROSS + 1) + k
			_index.append_array([a, a + 1, a + ACROSS + 1, a + 1, a + ACROSS + 2, a + ACROSS + 1])
	_bed = TownKit.place(self, _bed_mesh, Transform3D.IDENTITY, MatLib.get_material(&"snow"))
	_bed.custom_aabb = AABB(Vector3(-150, -5, -150), Vector3(300, 40, 300))
	visible = false


func wake() -> void:
	_depth = 1.0
	visible = true
	Sfx.play(&"snow_collapse", _line.point(_s), 0.9)
	Bus.camera_shake.emit(0.35)


## Puts the front at a race distance.
func roll(race_s: float, dt: float) -> void:
	var s := _line.wrap_s(_map.start_s + race_s)
	_speed = _line.delta(_s, s) / dt if dt > 0.0 else 0.0
	_s = s
	_place(dt)


## After the pond it runs on a little, thins out and is gone.
func settle(dt: float) -> void:
	if not visible:
		return
	_depth = move_toward(_depth, 0.0, dt / 2.6)
	_speed = lerpf(_speed, 0.0, 1.0 - exp(-dt * 1.6))
	_s = _line.wrap_s(_s + _speed * dt)
	_place(dt)
	if _depth <= 0.0:
		visible = false
		Sfx.loop_on(_bed, &"slide", 0.0, 0.7)


## Depth of snow at a distance behind the front.
func _height(back: float) -> float:
	var nose := smoothstep(-0.5, 5.0, back)
	return TALL * nose * (1.0 - smoothstep(9.0, TAIL, back)) * _depth


func _place(dt: float) -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	for i in RINGS + 1:
		var back := TAIL * pow(i / float(RINGS), 1.5)
		var deep := _height(back)
		var s := _s - back
		var ahead := (_height(back + 0.5) - _height(back - 0.5))
		var tangent := _line.tangent(s)
		for k in ACROSS + 1:
			var f := k / float(ACROSS) * 2.0 - 1.0
			# Fixed to the ground, so the snow seems to run through its own shape.
			var lump := 0.45 * sin(s * 0.8 + f * 5.0) + 0.3 * sin(s * 1.7 - f * 9.0)
			var p := _line.point(s, f * HALF)
			p.y += (deep + lump * minf(deep, 1.0)) * (1.0 - 0.55 * f * f) - 0.25
			points.append(p)
			normals.append((Vector3.UP + tangent * ahead + _line.right(s) * f * 0.3).normalized())
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = points
	a[Mesh.ARRAY_NORMAL] = normals
	a[Mesh.ARRAY_INDEX] = _index
	_bed_mesh.clear_surfaces()
	_bed_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	for i in _seeds.size():
		var b: Array = _seeds[i]
		var back: float = b[0]
		var s := _s - back
		var f: float = b[1] / HALF
		var deep := _height(back + 1.5) * (1.0 - 0.55 * f * f)
		# Blocks tumble over the nose and bob about further back.
		var hop: float = 0.7 * absf(sin(_s * 0.22 + i)) * (1.0 - smoothstep(4.0, 20.0, back)) * _depth
		var p: Vector3 = _line.point(s, b[1]) + Vector3.UP * (deep + float(b[2]) + hop - 0.5)
		var basis := Basis.looking_at(_line.tangent(s)) * Basis(b[4], -_s * float(b[5]))
		var size: float = b[3] * lerpf(0.2, 1.0, _depth)
		var many := _blocks[i * 2 / BLOCKS].multimesh
		many.set_instance_transform(i % (BLOCKS / 2), Transform3D(basis.scaled(Vector3.ONE * size), p))
	_powder(dt)
	Sfx.loop_on(_bed, &"slide", _depth * clampf(_speed / 16.0, 0.0, 1.0), 0.7)


## Powder smokes off the back of the front, and never where the view would have to look
## through it: the camera rides over the snow when the front is close.
func _powder(dt: float) -> void:
	_puff -= dt
	if _puff > 0.0 or _depth < 0.4:
		return
	_puff = 0.11
	var eye := get_viewport().get_camera_3d()
	for side: float in [-0.7, 0.1, 0.8]:
		var at := _line.point(_s - 9.0, side * HALF) + Vector3.UP * TALL * 0.9
		if eye == null or eye.global_position.distance_to(at) > CLEAR:
			Fx.dust(get_parent(), at, 2.6, Color(0.88, 0.92, 0.97, 0.45), 6)
