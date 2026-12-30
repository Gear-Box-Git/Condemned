class_name WeaponArt
extends RefCounted
## Hands out the weapon models from assets/weapons/weapons.glb, one mesh at a time.
## Built by tools/blender/build_weapons.py.

const FILE := "res://assets/weapons/weapons.glb"
## What stands on a pick-up, and how large.
const DISPLAY := {
	&"rivet_gun": [["rivet_gun"], 1.25], &"ball_and_chain": [["ball"], 0.8], &"wet_cement": [["mixer"], 1.0],
	&"dynamite": [["stick"], 1.35], &"magnet": [["magnet"], 0.9], &"breaker": [["breaker_frame", "breaker_ram"], 0.85],
	&"road_saw": [["saw_disc"], 1.25], &"tow_hook": [["hook"], 1.7], &"thumper": [["thumper"], 1.1],
	&"tipper": [["block"], 1.7], &"crash_cage": [["cage_hoop"], 0.62], &"girder": [["girder"], 0.72]
}

static var _meshes := {}
static var _materials := {}


static func ids() -> Array:
	_load()
	return _meshes.keys()


static func mesh(id: StringName) -> Mesh:
	_load()
	return _meshes[id]


static func _load() -> void:
	if _meshes.is_empty():
		var root := (load(FILE) as PackedScene).instantiate()
		for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			for i in m.mesh.get_surface_count():
				var name := StringName(m.mesh.surface_get_material(i).resource_name)
				m.mesh.surface_set_material(i, moving(name))
			_meshes[StringName(m.name)] = m.mesh
		root.free()


## The shared material, with its weathering fixed to the thing and not to the place it is at.
static func moving(id: StringName) -> Material:
	if not _materials.has(id):
		var m := MatLib.get_material(id).duplicate() as Material
		if m is ShaderMaterial:
			m.set_shader_parameter(&"anchored", false)
		_materials[id] = m
	return _materials[id]


static func part(id: StringName) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = id
	m.mesh = mesh(id)
	return m


## The whole weapon for a pick-up or a menu, centred on its middle.
static func display(weapon: StringName) -> Node3D:
	var root := Node3D.new()
	var look: Array = DISPLAY[weapon]
	var box := AABB()
	for id: String in look[0]:
		var m := part(id)
		root.add_child(m)
		box = m.mesh.get_aabb() if box.size == Vector3.ZERO else box.merge(m.mesh.get_aabb())
	for m: Node3D in root.get_children():
		m.position = -box.get_center() * look[1]
		m.scale = Vector3.ONE * look[1]
	return root
