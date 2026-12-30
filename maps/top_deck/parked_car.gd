class_name ParkedCar
extends RigidBody3D
## A car left on the roof with its handbrake on, for the solo job. It can be shoved about,
## and once it is over the edge it counts as gone and lands in the street.

signal gone

## Lower than this and it is not coming back.
const OVER := -1.6
## With its middle this close to a gap in the wall it tips out by itself, so none is left
## balanced on the edge where a shove would take the player along.
const TIPS := 1.5
const TIP_PUSH := 13.0
const HALF := Vector3(0.92, 0.72, 2.2)

var is_gone := false

var _landed := false
var _cool := 0.0


static func create(model: String, at: Transform3D) -> ParkedCar:
	var c := ParkedCar.new()
	c.name = "Parked"
	c.mass = 850.0
	c.gravity_scale = Car.GRAVITY_SCALE
	c.collision_layer = Car.LAYER_DEBRIS
	c.collision_mask = Car.LAYER_GROUND | Car.LAYER_SCENERY | Car.LAYER_CAR | Car.LAYER_DEBRIS
	c.continuous_cd = true
	c.contact_monitor = true
	c.max_contacts_reported = 4
	c.center_of_mass_mode = CENTER_OF_MASS_MODE_CUSTOM
	c.center_of_mass = Vector3(0, 0.45, 0)
	var grip := PhysicsMaterial.new()
	grip.friction = 0.5
	c.physics_material_override = grip
	TownKit.add_shape(c, _hull())
	TownKit.place(c, DeckKit.part("parked", model), Transform3D.IDENTITY)
	c.transform = at
	c.body_entered.connect(c._on_touch)
	return c


## Cut back along the bottom, so it slides over a kerb instead of catching on it.
static func _hull() -> ConvexPolygonShape3D:
	var p := PackedVector3Array()
	for x: float in [-HALF.x, HALF.x]:
		for z: float in [-HALF.z, HALF.z]:
			p.append(Vector3(x * 0.8, 0.0, z * 0.78))
			p.append(Vector3(x, 0.35, z))
			p.append(Vector3(x, HALF.y * 1.3, z))
			p.append(Vector3(x * 0.8, HALF.y * 2.0, z * 0.6))
	var hull := ConvexPolygonShape3D.new()
	hull.points = p
	return hull


func mark() -> Vector3:
	return global_position + Vector3.UP * 1.0


func _physics_process(dt: float) -> void:
	_cool -= dt
	if not is_gone:
		_tip()
	if not is_gone and global_position.y < OVER:
		is_gone = true
		collision_mask = 0
		collision_layer = 0
		# Nose or tail first, whichever it left by.
		angular_velocity += Vector3.UP.cross(linear_velocity.normalized()) * 1.2
		gone.emit()
	if is_gone and not _landed and global_position.y < TopDeck.STREET + 0.9:
		_land()


func _tip() -> void:
	var r := TopDeck.ROOF
	var p := global_position
	var out := Vector3.ZERO
	for side: Array in [
		[p.x - r.position.x, Vector3.LEFT],
		[r.end.x - p.x, Vector3.RIGHT],
		[p.z - r.position.y, Vector3.FORWARD],
		[r.end.y - p.z, Vector3.BACK]
	]:
		if side[0] < TIPS:
			out = side[1]
	if out == Vector3.ZERO:
		return
	var from := p + Vector3.UP * 0.8
	var q := PhysicsRayQueryParameters3D.create(from, from + out * 3.0, Car.LAYER_SCENERY)
	if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		apply_central_force(out * TIP_PUSH * mass)


func _land() -> void:
	_landed = true
	freeze = true
	var turn := global_basis.get_euler()
	global_transform = Transform3D(
		Basis.from_euler(Vector3(turn.x * 0.25, turn.y, turn.z * 0.25)),
		Vector3(global_position.x, TopDeck.STREET + 0.1, global_position.z)
	)
	Sfx.play(&"metal_heavy", global_position)
	Sfx.play(&"glass", global_position)
	Fx.dust(get_parent(), global_position + Vector3.UP * 0.5, 1.4, Color(0.55, 0.52, 0.48, 0.5), 14)
	Fx.sparks(get_parent(), global_position + Vector3.UP * 0.6, 16)


## The player's own car makes its own noise; this is for walls and other parked cars.
func _on_touch(what: Node) -> void:
	if _cool <= 0.0 and not what is Car and linear_velocity.length() > 3.0:
		_cool = 0.4
		Sfx.play(&"metal_medium", global_position, clampf(linear_velocity.length() / 14.0, 0.2, 1.0))
