class_name Shards
extends Node3D
## Many solid chunks drawn as one skinned mesh, so a whole house can come apart for the
## price of its materials. Bones are chunks; whoever owns this moves them by number.

var names := PackedStringArray()
## Where each chunk sits in the undamaged whole.
var homes: Array[Transform3D] = []
var node: MeshInstance3D

var _bones: Skeleton3D


## `chunks` holds [name, mesh, home].
func build(chunks: Array, bounds: AABB) -> void:
	_bones = Skeleton3D.new()
	add_child(_bones)
	var skin := Skin.new()
	var piles := {}
	for i in chunks.size():
		var home: Transform3D = chunks[i][2]
		names.append(chunks[i][0])
		homes.append(home)
		_bones.add_bone("%d" % i)
		skin.add_bind(i, home.affine_inverse())
		var mesh: Mesh = chunks[i][1]
		for k in mesh.get_surface_count():
			var mat := mesh.surface_get_material(k)
			if not piles.has(mat):
				piles[mat] = _Pile.new()
			(piles[mat] as _Pile).add(mesh.surface_get_arrays(k), home, i)
	var shape := ImporterMesh.new()
	for mat: Material in piles:
		shape.add_surface(Mesh.PRIMITIVE_TRIANGLES, (piles[mat] as _Pile).arrays(), [], {}, mat)
	shape.generate_lods(25.0, 60.0, [])
	node = MeshInstance3D.new()
	node.mesh = shape.get_mesh()
	node.skin = skin
	node.custom_aabb = bounds
	_bones.add_child(node)
	node.skeleton = NodePath("..")
	for i in homes.size():
		place(i, homes[i])


func place(i: int, at: Transform3D) -> void:
	_bones.set_bone_pose(i, at)


## Zero size would break the normals, so a missing chunk is buried instead.
func hide_chunk(i: int) -> void:
	_bones.set_bone_pose(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -4, 0)))


## One material's triangles from every chunk.
class _Pile:
	extends RefCounted
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var uvs := PackedVector2Array()
	var colours := PackedColorArray()
	var bones := PackedInt32Array()
	var indices := PackedInt32Array()

	func add(a: Array, home: Transform3D, bone: int) -> void:
		var first := points.size()
		var n := (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		points.append_array(home * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array))
		normals.append_array(Transform3D(home.basis) * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array))
		uvs.append_array(a[Mesh.ARRAY_TEX_UV])
		if a[Mesh.ARRAY_COLOR] == null:
			var plain := PackedColorArray()
			plain.resize(n)
			plain.fill(Color.WHITE)
			colours.append_array(plain)
		else:
			colours.append_array(a[Mesh.ARRAY_COLOR])
		var tang: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
		if not home.basis.is_equal_approx(Basis.IDENTITY):
			for i in range(0, tang.size(), 4):
				var t := home.basis * Vector3(tang[i], tang[i + 1], tang[i + 2])
				tang[i] = t.x
				tang[i + 1] = t.y
				tang[i + 2] = t.z
		tangents.append_array(tang)
		var ids := PackedInt32Array()
		ids.resize(n * 4)
		ids.fill(bone)
		bones.append_array(ids)
		for i in a[Mesh.ARRAY_INDEX] as PackedInt32Array:
			indices.append(first + i)

	func arrays() -> Array:
		var weights := PackedFloat32Array()
		weights.resize(bones.size())
		weights.fill(0.25)
		var out := []
		out.resize(Mesh.ARRAY_MAX)
		out[Mesh.ARRAY_VERTEX] = points
		out[Mesh.ARRAY_NORMAL] = normals
		out[Mesh.ARRAY_TANGENT] = tangents
		out[Mesh.ARRAY_TEX_UV] = uvs
		out[Mesh.ARRAY_COLOR] = colours
		out[Mesh.ARRAY_BONES] = bones
		out[Mesh.ARRAY_WEIGHTS] = weights
		out[Mesh.ARRAY_INDEX] = indices
		return out
