class_name Litter
extends RigidBody3D
## A loose scrap or lump a magnet has pulled up. Stays about for the round, to be grabbed
## again; light enough to drive through.

const MOST := 24

var look: StringName


## `bite` is the damage it does when thrown.
static func create(look_id: StringName, weight: float, bite: float) -> Litter:
	var l := Litter.new()
	l.look = look_id
	l.mass = weight
	l.collision_layer = Car.LAYER_DEBRIS
	l.collision_mask = Car.LAYER_GROUND | Car.LAYER_SCENERY | Car.LAYER_CAR
	l.angular_damp = 1.0
	l.linear_damp = 0.4
	l.set_meta(&"bite", bite)
	var m := WeaponArt.part(look_id)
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
	add_to_group(NetProps.GROUP)
	GroundPatch.keep_newest(get_tree(), &"litter", MOST)


func net_kind() -> StringName:
	return &"litter"


func net_args() -> Array:
	return [look]


static func net_make(runner: MatchRunner, args: Array) -> Node3D:
	var l := Litter.create(StringName(args[0]), 1.0, 0.0)
	runner.world.add_child(l)
	NetProps.still(l)
	return l
