class_name CondemnedHouse
extends Node3D
## A marked house for Old Town's solo job. Ram the front and it cracks, sags, then comes
## down on its own footprint. Same house as the one the wrecking ball takes, so it breaks
## along the same lines. Like every fall here, the collapse depends on time alone.

signal flattened

const HALF := Vector2(6.25, 6.5)
## Metres from the centre line to the front wall.
const FRONT := 13.3
const FALL := 2.4
const SETTLE := 2.0
## Slower than this only scrapes the paint. A square hit at FULL_BLOW nearly does it alone.
const LIGHT_BLOW := 4.0
const FULL_BLOW := 17.0
const MORTAR := [&"brick_cream", &"brick_red", &"plaster_flaking", &"brick_dark", &"plaster_ochre"]
const GONE := [
	[], ["shop_front_0_0", "wall_front_1_0", "wall_front_0_1"],
	["shop_front_0_0", "wall_front_1_0", "wall_front_0_1", "wall_front_2_0", "wall_front_1_1", "wall_front_2_2"]
]
## After heavy damage these hang: [name, shift, turn].
const SAGGING := [
	["wall_front_0_2", Vector3(-0.1, -0.35, 0.25), Vector3(0.08, 0.0, 0.07)],
	["wall_front_1_2", Vector3(0.0, -0.5, 0.2), Vector3(0.1, 0.0, 0.0)],
	["roof_1_1", Vector3(0.0, -0.6, 0.1), Vector3(0.12, 0.0, 0.05)],
	["upper_0_1", Vector3(0.0, -0.5, 0.2), Vector3(0.14, 0.0, -0.04)],
	["escape_front_1_1", Vector3(0.1, -0.4, 0.3), Vector3(0.05, 0.0, 0.12)]
]

var damage := 0.0
var is_down := false

var _block := Transform3D.IDENTITY
var _house: Shards
var _boards: Node3D
var _rubble: MeshInstance3D
var _bits: Node3D
var _tumble: ShaderMaterial
var _body: StaticBody3D
var _rest: Array[Transform3D] = []
var _when: Array[Vector2] = []
var _t := -1.0
var _wait := 0.0


## `side` is 1 outside the loop, -1 inside; `which` varies the walls.
func setup(map: GameMap, s: float, side: float, which: int) -> void:
	var line := map.routes.main
	var out := line.right(s) * side
	out.y = 0.0
	var at := line.point(s, (FRONT + HALF.y) * side)
	at.y = 0.0
	_block = Transform3D(Basis.looking_at(out.normalized()), at)
	_house = Shards.new()
	add_child(_house)
	_house.transform = _block
	var chunks := []
	var parts := TownKit.parts("block_b")
	for id: String in parts:
		if id == "tank_roof_0_0" and which % 2 == 1:
			continue
		chunks.append([id, parts[id]["mesh"], Transform3D(Basis(), parts[id]["at"])])
	_house.build(chunks, AABB(Vector3(-10, -1, -10), Vector3(20, 18, 20)))
	_house.node.lod_bias = 0.5
	var bricks := MatLib.get_material(&"brick_red")
	for i in _house.node.mesh.get_surface_count():
		if _house.node.mesh.surface_get_material(i) == bricks:
			_house.node.set_surface_override_material(i, MatLib.get_material(MORTAR[which % MORTAR.size()]))
	var rng := RandomNumberGenerator.new()
	rng.seed = 100 + which
	_plan_fall(chunks, rng)
	_build_boards()
	_build_rubble(line, s, side, rng)
	_body = TownKit.body(self, Car.LAYER_SCENERY)
	var size := Vector3(HALF.x * 2.0, 10.6, HALF.y * 2.0)
	TownKit.add_shape(_body, TownKit.box(size), _block.translated_local(Vector3.UP * size.y * 0.5))
	_body.set_meta(&"fade", _house.node)
	_pose(0.0)


## Two red planks nailed across the front: this one is to go.
func _build_boards() -> void:
	_boards = Node3D.new()
	add_child(_boards)
	_boards.transform = _block.translated_local(Vector3(0, 6.9, HALF.y + 0.16))
	var red := StandardMaterial3D.new()
	red.albedo_color = Color("8f1208")
	red.roughness = 0.9
	for turn: float in [0.72, -0.72]:
		var plank := BoxMesh.new()
		plank.size = Vector3(7.4, 0.62, 0.07)
		TownKit.place(_boards, plank, Transform3D(Basis(Vector3.BACK, turn), Vector3(0, 0, turn * 0.06)), red)


func _build_rubble(line: TrackLine, s: float, side: float, rng: RandomNumberGenerator) -> void:
	var path := PackedVector2Array([
		Vector2(s - HALF.x - 1.0, (FRONT + HALF.y) * side), Vector2(s + HALF.x + 1.0, (FRONT + HALF.y) * side)
	])
	_rubble = TownKit.place(
		self, TownKit.bank(line, path, HALF.y, 1.9), Transform3D.IDENTITY, MatLib.get_material(&"rubble")
	)
	_tumble = TownKit.tumbling()
	_bits = Node3D.new()
	add_child(_bits)
	var lists := {"brick": [], "half": [], "lump_1": []}
	for i in 420:
		var to := Vector3(rng.randfn(0.0, 4.2), 0.03, rng.randfn(1.5, 4.2))
		to.z = minf(to.z, HALF.y + 3.2)
		if absf(to.x) < HALF.x and absf(to.z) < HALF.y:
			to.y = maxf(1.75 * (1.0 - pow(to.z / HALF.y, 2.0)), 0.05)
		var from := Vector3(
			clampf(to.x, -HALF.x, HALF.x), rng.randf_range(1.0, 10.0), clampf(to.z, -HALF.y, HALF.y)
		)
		var t0 := rng.randf_range(0.1, 0.9)
		var kind: String = ["brick", "half", "half", "lump_1"][rng.randi() % 4]
		TownKit.add_bit(lists[kind], rng, _block * to, _block * from, t0, 0.5 + from.y * 0.08)
	for id: String in lists:
		TownKit.scatter(TownKit.mesh("chimney_bits", id), lists[id], _bits, _tumble)


## Street-level walls at the sides and back stay up as stubs. Everything else drops into
## the heap, the lowest storey first.
func _plan_fall(chunks: Array, rng: RandomNumberGenerator) -> void:
	for chunk: Array in chunks:
		var id: String = chunk[0]
		var home: Vector3 = (chunk[2] as Transform3D).origin
		if id.begins_with("wall") and id.ends_with("_0") and not id.begins_with("wall_front"):
			var lean := Basis.from_euler(Vector3(rng.randf_range(-0.05, 0.05), 0, -signf(home.x) * 0.04))
			_rest.append(Transform3D(lean, home + Vector3.DOWN * 0.1))
			_when.append(Vector2(0.4, 0.5))
			continue
		var flat := id.begins_with("floor") or id.begins_with("roof") or id.begins_with("upper")
		var p := Vector3(home.x * 0.8 + rng.randf_range(-0.6, 0.6), 0.0, home.z * 0.7 + rng.randf_range(-0.8, 0.4))
		p.y = 0.5 + 1.1 * (1.0 - pow(p.z / HALF.y, 2.0)) + home.y * 0.06
		var turn := Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.5, 0.5), rng.randf_range(-0.3, 0.3))
		if not flat:  # walls end up on their faces
			var is_side := id.begins_with("wall_left") or id.begins_with("wall_right")
			turn += Vector3(0, 0, 1.35 * signf(home.x)) if is_side else Vector3(-1.35, 0, 0)
		_rest.append(Transform3D(Basis.from_euler(turn), p))
		var start := 0.12 + home.y * 0.035 + rng.randf() * 0.12
		_when.append(Vector2(start, 0.35 + sqrt(maxf(home.y - p.y, 0.3) * 2.0 / 14.0)))


## The middle of the front, at bumper height.
func front() -> Vector3:
	return _block * Vector3(0, 0.8, HALF.y)


## Where the HUD should point.
func mark() -> Vector3:
	return _block * Vector3(0, 6.9, HALF.y)


## True if a world point lies on the front wall.
func is_front(at: Vector3) -> bool:
	var p := _block.affine_inverse() * at
	return absf(p.x) < HALF.x + 1.2 and absf(p.z - HALF.y) < 1.5


## `speed` is how fast the blow closed, in m/s.
func ram(at: Vector3, speed: float) -> void:
	if speed >= LIGHT_BLOW and _wait <= 0.0:
		_wait = 0.4
		_hurt((speed - LIGHT_BLOW) / (FULL_BLOW - LIGHT_BLOW) * 0.9 + 0.1, at)


func blast(at: Vector3, strength: float) -> void:
	if front().distance_to(at) < HALF.x + 4.0:
		_hurt(strength * 0.5, front())


func _hurt(amount: float, at: Vector3) -> void:
	if is_down:
		return
	damage += amount
	Fx.dust(get_parent(), at, 1.2, Color(0.62, 0.55, 0.47, 0.5), 14)
	if damage < 1.0:
		_pose(0.0)
		Sfx.play(&"masonry_crack", at)
		return
	is_down = true
	_t = 0.0
	TownKit.enable(_body, false)
	_boards.hide()
	Sfx.play(&"collapse", front())
	Bus.camera_shake.emit(0.6)
	for x: float in [-4.0, 0.0, 4.0]:
		Fx.dust(get_parent(), _block * Vector3(x, 1.0, 3.0), 1.8, Color(0.62, 0.55, 0.47, 0.5), 14)
	flattened.emit()


func _physics_process(dt: float) -> void:
	_wait -= dt
	if _t < 0.0 or _t > FALL + SETTLE:
		return
	_t += dt
	_pose(_t)


func _pose(t: float) -> void:
	_tumble.set_shader_parameter(&"clock", t)
	_bits.visible = t > 0.0
	var rise := smoothstep(0.5, 1.5, t)
	_rubble.visible = rise > 0.0
	_rubble.transform = Transform3D(Basis.from_scale(Vector3(1, maxf(rise, 0.01), 1)), Vector3.ZERO)
	if t > FALL:
		return
	var stage := 2 if damage >= 0.66 else (1 if damage >= 0.3 else 0)
	for i in _rest.size():
		var id := _house.names[i]
		if (GONE[stage] as Array).has(id):
			_house.hide_chunk(i)
			continue
		var home := _house.homes[i]
		if stage == 2:
			for sag: Array in SAGGING:
				if sag[0] == id:
					home = Transform3D(Basis.from_euler(sag[2]), home.origin + (sag[1] as Vector3))
		var k := clampf((t - _when[i].x) / _when[i].y, 0.0, 1.0)
		var turn := home.basis.get_rotation_quaternion().slerp(
			_rest[i].basis.get_rotation_quaternion(), smoothstep(0.05, 1.0, k)
		)
		var p := home.origin.lerp(_rest[i].origin, k)
		p.y = lerpf(home.origin.y, _rest[i].origin.y, k * k)
		_house.place(i, Transform3D(Basis(turn), p))
