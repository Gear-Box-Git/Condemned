class_name WeaponPickup
extends Area3D
## A crate on the road that hands over a weapon, then comes back a few seconds later.

const RESPAWN_SECONDS := 4.0

var _wait := 0.0
var _box: Node3D
var _count := 0


func _ready() -> void:
	collision_layer = 0
	collision_mask = Car.LAYER_CAR
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 1.7
	shape.shape = sphere
	shape.position.y = 0.8
	add_child(shape)
	add_to_group(&"pickups")
	_box = _build_crate()
	add_child(_box)


func _build_crate() -> Node3D:
	var root := Node3D.new()
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.9, 0.7, 0.9)
	m.mesh = b
	m.position.y = 0.75
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("d9a21b")
	mat.metallic = 0.3
	mat.roughness = 0.55
	mat.emission_enabled = true
	mat.emission = Color("ffb000")
	mat.emission_energy_multiplier = 0.35
	m.material_override = mat
	root.add_child(m)
	return root


func is_ready() -> bool:
	return _wait <= 0.0


func _physics_process(dt: float) -> void:
	_wait -= dt
	_box.visible = _wait <= 0.0
	_box.rotate_y(dt * 1.5)
	if _wait > 0.0:
		return
	for body in get_overlapping_bodies():
		var car := body as Car
		if car == null or car.out or car.weapon != null:
			continue
		var ids := Weapon.ids()
		# Alternates by crate use, so a replay with the same driving gives the same weapons.
		_count += 1
		var pick := ids[(_count + int(global_position.x)) % ids.size()]
		car.weapon = Weapon.create(pick, car, get_parent().get(&"world"))
		_wait = RESPAWN_SECONDS
		Bus.weapon_picked.emit(car, pick)
		return
