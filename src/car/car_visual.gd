class_name CarVisual
extends Node3D
## What a car looks like. The simulation only ever calls these methods, so models can be
## swapped freely. This base draws a grey-box car; CarModel replaces it with real art.
##
## Space: origin on the ground between the wheels, forward -Z, metres.

var spec: CarSpec
var colour := Color.WHITE
var wheels: Array[Node3D] = []


static func create(car_spec: CarSpec, car_colour: Color) -> CarVisual:
	var v: CarVisual
	var script := "res://src/car/car_model.gd"
	if ResourceLoader.exists("res://assets/cars/%s.glb" % car_spec.id) and ResourceLoader.exists(script):
		v = (load(script) as GDScript).new()
	else:
		v = CarVisual.new()
	v.spec = car_spec
	v.colour = car_colour
	v._build()
	return v


func _build() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colour
	_box(spec.half * 2.0, Vector3(0, spec.box_height, 0), mat)
	_box(Vector3(1.5, 0.5, 1.8), Vector3(0, spec.box_height + spec.half.y + 0.25, 0.2), mat)
	var tyre := StandardMaterial3D.new()
	tyre.albedo_color = Color(0.05, 0.05, 0.05)
	for i in 4:
		var w := Node3D.new()
		w.position = spec.wheel_position(i)
		add_child(w)
		var m := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = spec.wheel_radius
		c.bottom_radius = spec.wheel_radius
		c.height = 0.28
		m.mesh = c
		m.material_override = tyre
		m.rotation.z = PI / 2
		w.add_child(m)
		wheels.append(w)


func _box(size: Vector3, at: Vector3, mat: Material) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.position = at
	m.material_override = mat
	add_child(m)


## Called every physics tick. `hub_y` holds each hub's height above rest; `spin` is the
## wheel angle in radians; `_lean` is body pitch (x) and roll (y) in radians, cosmetic.
func pose(steer_angle: float, spin: float, hub_y: PackedFloat32Array, _lean: Vector2) -> void:
	for i in wheels.size():
		wheels[i].position.y = spec.wheel_radius + hub_y[i]
		wheels[i].rotation = Vector3(-spin, steer_angle if i < 2 else 0.0, 0)


## Push the bodywork in. `at` and `dir` are in car space, `strength` 0 to 1.
func dent(_at: Vector3, _dir: Vector3, _strength: float) -> void:
	pass


## Zone wear 0..1 in CarDamage.Zone order and overall damage 0..1: paint loss, smoke, fire.
func set_damage(_zones: PackedFloat32Array, _total: float) -> void:
	pass


## A panel came off: hide it on the car and return a loose copy (not yet in the tree) in
## car space for the match to throw, or null if this zone has none.
func detach_panel(_zone: int) -> Node3D:
	return null


func set_brake_lights(_on: bool) -> void:
	pass


## Burnt-out shell left on the track after a knockout.
func set_wreck(_on: bool) -> void:
	pass


## Good as new, for the next round.
func repair() -> void:
	pass


## Where a held weapon is drawn and fires from.
func weapon_mount() -> Vector3:
	return Vector3(0, spec.box_height + spec.half.y + 0.6, -0.3)
