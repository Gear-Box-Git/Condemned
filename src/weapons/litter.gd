class_name Litter
extends RigidBody3D
## A loose scrap or lump a magnet has pulled up. Stays about for the round, to be grabbed
## again; light enough to drive through.

const MOST := 32


## `bite` is the damage it does when thrown.
static func create(look: StringName, weight: float, bite: float) -> Litter:
	var l := Litter.new()
	l.mass = weight
	l.collision_layer = Car.LAYER_DEBRIS
	l.collision_mask = Car.LAYER_GROUND | Car.LAYER_SCENERY | Car.LAYER_CAR
	l.angular_damp = 1.0
	l.linear_damp = 0.4
	l.set_meta(&"bite", bite)
	var m := WeaponArt.part(look)
	l.add_child(m)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = m.mesh.get_aabb().size.max(Vector3.ONE * 0.08)
	shape.shape = box
	shape.position = m.mesh.get_aabb().get_center()
	l.add_child(shape)
	return l


func _ready() -> void:
	add_to_group(&"magnetic")
	add_to_group(&"litter")
	GroundPatch.keep_newest(get_tree(), &"litter", MOST)
