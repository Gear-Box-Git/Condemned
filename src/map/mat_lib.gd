class_name MatLib
extends RefCounted
## Shared surface materials by name. Models carry material names only; apply() swaps in
## the real ones, so every brick wall on every map uses the same scanned or baked set.

const FALLBACK := {
	"asphalt": Color(0.2, 0.2, 0.2), "paving": Color(0.5, 0.47, 0.42), "kerb": Color(0.55, 0.53, 0.5),
	"dirt": Color(0.42, 0.34, 0.25), "brick_red": Color(0.5, 0.24, 0.18), "rubble": Color(0.5, 0.33, 0.27)
}

static var _cache := {}


static func has(id: StringName) -> bool:
	return ResourceLoader.exists("res://assets/materials/%s.tres" % id)


static func get_material(id: StringName) -> Material:
	if _cache.has(id):
		return _cache[id]
	var m: Material
	if has(id):
		m = load("res://assets/materials/%s.tres" % id)
	else:
		var plain := StandardMaterial3D.new()
		plain.albedo_color = FALLBACK.get(String(id), Color(0.6, 0.6, 0.6))
		plain.roughness = 0.9
		m = plain
	_cache[id] = m
	return m


## Replace every surface whose material name is in the library.
static func apply(root: Node) -> void:
	if root is MeshInstance3D and root.mesh:
		var mesh_node := root as MeshInstance3D
		for i in mesh_node.mesh.get_surface_count():
			var m := mesh_node.mesh.surface_get_material(i)
			if m and has(StringName(m.resource_name)):
				mesh_node.set_surface_override_material(i, get_material(StringName(m.resource_name)))
	for child in root.get_children():
		apply(child)
