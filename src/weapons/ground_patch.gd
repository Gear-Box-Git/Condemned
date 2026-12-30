class_name GroundPatch
extends StaticBody3D
## Something that stays on the road until the match ends: a dynamite dent, set cement.
## Its mesh follows the ground it lands on. Low enough to drive over, always. If the ground
## under it goes (a gas main opens, a slab drops) it goes too.

const RINGS := 9
const SPOKES := 32
const GRIME := preload("res://assets/textures/grime.webp")

var radius := 2.0
## Sets how ragged the outline is, and makes each one different.
var ragged := 0.12
var stretch := 1.0

var _mesh: MeshInstance3D
var _faces := PackedVector3Array()
var _phase := 0.0


## Height above the ground at `f` (0 middle, 1 edge) and angle `a`.
func _height(_f: float, _a: float) -> float:
	return 0.0


func _colour(_f: float, _a: float) -> Color:
	return Color.WHITE


## Call once in the tree, with the place set. `heading` is the long axis.
func _lay(heading: Vector3, material: ShaderMaterial) -> void:
	collision_layer = 0
	collision_mask = 0
	add_to_group(&"keep")
	_phase = global_position.x * 1.7 + global_position.z * 2.3
	global_basis = Basis.looking_at(Vector3(heading.x, 0, heading.z).normalized())
	if is_inside_tree():
		reset_physics_interpolation()
	if _mesh == null:
		_mesh = MeshInstance3D.new()
		add_child(_mesh)
		Bus.piece_down.connect(_check_ground.unbind(1))
	_mesh.material_override = material
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in RINGS + 1:
		for k in SPOKES:
			var a := TAU * k / SPOKES
			var f := r / float(RINGS)
			var out := f * edge(a)
			var p := Vector3(cos(a) * out, 0, sin(a) * out * stretch)
			var at := global_transform * p
			p.y = clampf(ground_at(get_world_3d(), at).y - global_position.y, -0.5, 0.5)
			p.y += _height(f, a) if r < RINGS else -0.04
			st.set_uv(Vector2(at.x, at.z))
			st.set_color(_colour(f, a))
			st.add_vertex(p)
	for r in RINGS:
		for k in SPOKES:
			var a := r * SPOKES + k
			var b := r * SPOKES + (k + 1) % SPOKES
			for i: int in [a, a + SPOKES, b, b, a + SPOKES, b + SPOKES]:
				st.add_index(i)
	st.generate_normals()
	st.generate_tangents()
	_mesh.mesh = st.commit()
	_faces = _mesh.mesh.get_faces()


## Distance from the middle to the edge at angle `a`.
func edge(a: float) -> float:
	return radius * (1.0 + ragged * (sin(a * 3.0 + _phase) * 0.6 + sin(a * 5.0 + _phase * 2.1) * 0.4))


## True when a point on the ground lies on the patch.
func covers(at: Vector3) -> bool:
	var p := global_transform.affine_inverse() * at
	p.z /= stretch
	return absf(p.y) < 1.2 and Vector2(p.x, p.z).length() < edge(atan2(p.z, p.x))


func _make_solid() -> void:
	var shape := CollisionShape3D.new()
	var tri := ConcavePolygonShape3D.new()
	tri.set_faces(_faces)
	shape.shape = tri
	add_child(shape)
	collision_layer = Car.LAYER_GROUND


func _check_ground() -> void:
	if ground_at(get_world_3d(), global_position, [get_rid()]).y < global_position.y - 0.5:
		queue_free()


## The road below a point, or the point itself where there is none.
static func ground_at(world: World3D, at: Vector3, skip: Array[RID] = []) -> Vector3:
	var hit := ground_hit(world, at, skip)
	return hit.position if not hit.is_empty() else at


static func ground_hit(world: World3D, at: Vector3, skip: Array[RID] = []) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(
		at + Vector3.UP * 1.2, at + Vector3.DOWN * 3.0, Car.LAYER_GROUND | Car.LAYER_SCENERY, skip
	)
	return world.direct_space_state.intersect_ray(q)


## Drop the oldest of a kind once there are too many.
static func keep_newest(tree: SceneTree, group: StringName, most: int) -> void:
	var all := tree.get_nodes_in_group(group).filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())
	for i in maxi(all.size() - most, 0):
		all[i].queue_free()
