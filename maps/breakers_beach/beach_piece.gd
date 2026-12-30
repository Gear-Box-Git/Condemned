class_name BeachPiece
extends FairPiece
## What the beach's three falls share: motion read off a short table of keys, scrap that
## flies and rolls, and sand thrown up into banks that steer strays past the wreck.

const BEACH := "res://maps/breakers_beach/models/%s.glb"

## Freshly dug sand: darker than the beach, not shiny like the shore.
static var _dug: ShaderMaterial


static func art(file: String, name: String) -> Mesh:
	return TownKit.mesh(BEACH % file, name)


static func dug_sand() -> ShaderMaterial:
	if _dug == null:
		_dug = MatLib.get_material(&"sand").duplicate() as ShaderMaterial
		_dug.set_shader_parameter(&"soak", 0.42)
	return _dug


## Smooth value at t from rows of [time, a, b, c, ...]; column 1 is `a`.
static func keyed(keys: Array, column: int, t: float) -> float:
	var n := keys.size()
	if t <= keys[0][0]:
		return keys[0][column]
	if t >= keys[n - 1][0]:
		return keys[n - 1][column]
	var i := 0
	while t > keys[i + 1][0]:
		i += 1
	var span: float = keys[i + 1][0] - keys[i][0]
	var u: float = (t - keys[i][0]) / span
	var a := _slope(keys, column, i) * span
	var b := _slope(keys, column, i + 1) * span
	var p: float = keys[i][column]
	var q: float = keys[i + 1][column]
	var u2 := u * u
	var u3 := u2 * u
	return p * (2 * u3 - 3 * u2 + 1) + a * (u3 - 2 * u2 + u) + q * (3 * u2 - 2 * u3) + b * (u3 - u2)


## Flat where the value turns round, so nothing overshoots its keys.
static func _slope(keys: Array, column: int, i: int) -> float:
	if i == 0 or i == keys.size() - 1:
		return 0.0
	var before: float = (keys[i][column] - keys[i - 1][column]) / (keys[i][0] - keys[i - 1][0])
	var after: float = (keys[i + 1][column] - keys[i][column]) / (keys[i + 1][0] - keys[i][0])
	if before * after <= 0.0:
		return 0.0
	return 2.0 * before * after / (before + after)


## Scrap thrown from `from` (a box) to `spots`, drawn by the tumbling shader.
func _throw_scrap(spots: PackedVector3Array, from: AABB, start: Vector2, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	_tumble = TownKit.tumbling("rust_metal", Vector3(1.05, 0.85, 0.75))
	_bits = Node3D.new()
	add_child(_bits)
	var lists := {"chip": [], "plate_d": []}
	for i in spots.size():
		var at := from.position + from.size * Vector3(rng.randf(), rng.randf(), rng.randf())
		TownKit.add_bit(
			lists["plate_d" if i % 6 == 0 else "chip"],
			rng,
			spots[i],
			at,
			rng.randf_range(start.x, start.y),
			rng.randf_range(0.7, 1.3),
			0.8
		)
	for id: String in lists:
		TownKit.scatter(art("scrap", id), lists[id], _bits, _tumble)


func _puff(at: Vector3, size: float, amount: int) -> void:
	Fx.dust(get_parent(), at, size, Color(0.80, 0.70, 0.54, 0.42), amount)


## A box of a wreck, as a solid.
static func block(to: CollisionObject3D, frame: Transform3D, from: Vector3, till: Vector3) -> void:
	TownKit.add_shape(to, TownKit.box(till - from), frame.translated_local((from + till) * 0.5))
