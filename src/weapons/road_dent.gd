class_name RoadDent
extends GroundPatch
## What dynamite leaves: a shallow bowl of dark earth inside a lip of heaved asphalt.

const MOST := 14
const LIP := 0.085
const BROKEN := preload("res://assets/textures/rubble_a.webp")
const BROKEN_N := preload("res://assets/textures/rubble_n.webp")

static var _look: ShaderMaterial


static func blast(world: Node3D, at: Vector3) -> void:
	var hit := ground_hit(world.get_world_3d(), at)
	if hit.is_empty() or hit.normal.y < 0.85 or at.y - hit.position.y > 1.5:
		return
	for n: Node3D in world.get_tree().get_nodes_in_group(&"road_dent"):
		# One hole is enough in one place, and lips must not stack into a step.
		if n.global_position.distance_to(hit.position) < 2.6:
			return
	_open(world, hit.position)


static func _open(world: Node3D, at: Vector3) -> RoadDent:
	var d := RoadDent.new()
	world.add_child(d)
	d.global_position = at
	d.add_to_group(&"road_dent")
	d.add_to_group(NetProps.GROUP)
	d.radius = 1.7
	d.ragged = 0.16
	if _look == null:
		_look = ShaderMaterial.new()
		_look.shader = preload("res://src/weapons/ground_patch.gdshader")
		_look.set_shader_parameter(&"albedo_tex", BROKEN)
		_look.set_shader_parameter(&"normal_tex", BROKEN_N)
		_look.set_shader_parameter(&"grime_tex", GroundPatch.GRIME)
		_look.set_shader_parameter(&"plain", 0.75)
		_look.set_shader_parameter(&"bumps", 2.2)
	d._lay(Vector3.FORWARD, _look)
	d._make_solid()
	d._scatter()
	keep_newest(world.get_tree(), &"road_dent", MOST)
	return d


func net_kind() -> StringName:
	return &"dent"


func net_args() -> Array:
	return [global_position]


static func net_make(runner: MatchRunner, args: Array) -> Node3D:
	return _open(runner.world, args[0])


func _height(f: float, a: float) -> float:
	var lip := smoothstep(0.35, 0.68, f) * (1.0 - smoothstep(0.72, 1.0, f))
	return 0.012 + lip * LIP * (0.75 + 0.25 * sin(a * 7.0 + _phase))


func _colour(f: float, a: float) -> Color:
	var torn := smoothstep(0.42, 0.62, f + 0.06 * sin(a * 9.0 + _phase))
	return Color(0.16, 0.13, 0.11).lerp(Color(0.55, 0.55, 0.57), torn * (0.75 + 0.25 * sin(a * 11.0)))


## Lumps of road round the lip, lying too flat to feel.
func _scatter() -> void:
	var slabs := MultiMeshInstance3D.new()
	slabs.multimesh = MultiMesh.new()
	slabs.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	slabs.multimesh.mesh = WeaponArt.mesh(&"slab")
	slabs.multimesh.instance_count = 15
	for i in 15:
		var a := TAU * i / 15.0 + sin(i * 4.1 + _phase) * 0.25
		var f := 0.66 + 0.3 * absf(sin(i * 2.7 + _phase))
		var size := 0.45 + 0.55 * absf(sin(i * 1.9 + _phase * 2.0))
		var turn := Basis.from_euler(Vector3(sin(i * 3.0) * 0.35, i * 2.4, cos(i * 5.0) * 0.35))
		turn = turn.scaled_local(Vector3(size, size * 0.4, size))
		var out := edge(a) * f
		var at := Vector3(cos(a) * out, _height(f, a) + 0.02, sin(a) * out)
		slabs.multimesh.set_instance_transform(i, Transform3D(turn, at))
	add_child(slabs)
