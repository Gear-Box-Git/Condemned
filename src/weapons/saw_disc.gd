class_name SawDisc
extends Node3D
## A disc loose on the road. Moved by hand, like the wrecking ball, so it always bounces the
## same way.

const RADIUS := 0.46
const PACE := 19.0
const LEAST := 30.0
const SECONDS := 3.4
const BOUNCES := 3
const BITES := 2
const DAMAGE := 0.16
const GRAVITY := 16.7

var velocity := Vector3.ZERO
var owner_car: Car
var age := 0.0
## A copy on a joining computer: it spins, and the host moves it.
var replica := false

var _bounces := 0
var _bites := 0
var _cool := {}
var _disc: MeshInstance3D
var _sparked := 0.0


static func launch(world: Node3D, car: Car) -> SawDisc:
	var s := SawDisc.new()
	s.owner_car = car
	world.add_child(s)
	var fwd := car.forward()
	fwd = Vector3(fwd.x, 0, fwd.z).normalized()
	s.global_position = car.global_transform * Vector3(0, 0.6, -car.spec.half.z - 0.6)
	s.velocity = fwd * maxf(car.forward_speed + PACE, LEAST)
	s._cool[car] = 0.4
	s._face()
	s.reset_physics_interpolation()
	Bus.weapon_moment.emit(&"road_saw", &"launch", s.global_position, 0.8)
	return s


func _ready() -> void:
	_disc = WeaponArt.part(&"saw_disc")
	add_child(_disc)
	add_to_group(NetProps.GROUP)
	add_to_group(&"bot_avoid")
	set_meta(&"avoid_radius", 1.3)


func _physics_process(dt: float) -> void:
	_disc.rotate_object_local(Vector3.RIGHT, -dt * 34.0)
	if replica:
		return
	age += dt
	for key: Variant in _cool.keys():
		_cool[key] -= dt
		if _cool[key] <= 0.0:
			_cool.erase(key)
	_move(dt)
	for car: Car in get_tree().get_nodes_in_group(&"cars"):
		if not car.out and not _cool.has(car):
			_touch(car, dt)
	_sparked -= dt
	if _sparked <= 0.0:
		_sparked = 0.12
		Fx.sparks(get_parent(), global_position + Vector3.DOWN * (RADIUS - 0.05), 3)
	if age > SECONDS or _bounces > BOUNCES or _bites >= BITES:
		_shatter()


func _move(dt: float) -> void:
	var flat := Vector3(velocity.x, 0, velocity.z)
	var reach := flat * dt + flat.normalized() * RADIUS
	var q := PhysicsRayQueryParameters3D.create(global_position, global_position + reach, Car.LAYER_SCENERY)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and hit.normal.y < 0.6:
		var n := Vector3(hit.normal.x, 0, hit.normal.z).normalized()
		velocity = velocity.bounce(n)
		_bounces += 1
		_face()
		Chips.spawn(get_parent(), hit.position, hit.normal, 0.45)
		Bus.weapon_moment.emit(&"road_saw", &"bounce", hit.position, 0.8)
	velocity.y -= GRAVITY * dt
	global_position += velocity * dt
	var ground := GroundPatch.ground_hit(get_world_3d(), global_position)
	if not ground.is_empty() and global_position.y - RADIUS < ground.position.y + 0.05:
		global_position.y = ground.position.y + RADIUS
		velocity.y = maxf(velocity.y, 0.0)


func _touch(car: Car, dt: float) -> void:
	var rel := velocity - car.linear_velocity
	var at := global_position
	# At this pace it can be past the bodywork between two frames.
	if minf(Blow.gap(car, at), Blow.gap(car, at - rel * dt * 0.5)) > RADIUS * 0.8:
		return
	var near := Blow.nearest(car, at - rel * dt * 0.5)
	var way := Vector3(rel.x, 0, rel.z).normalized()
	var turn := clampf((near - car.global_position).cross(way).y * 0.7, -1.1, 1.1)
	_cool[car] = 0.6
	_bites += 1
	Blow.strike(car, near, way, DAMAGE, way * 2.4, turn, owner_car.player if is_instance_valid(owner_car) else -1)
	Fx.sparks(get_parent(), near, 22)
	Bus.weapon_moment.emit(&"road_saw", &"bite", near, 1.0)
	# Off the bodywork at an angle, slower.
	var out := at - near
	out = Vector3(out.x, 0, out.z).normalized() if Vector2(out.x, out.z).length() > 0.05 else -way
	if rel.dot(out) < 0.0:
		velocity = car.linear_velocity + rel.bounce(out) * 0.6
		velocity.y = 1.5
		_face()


func _face() -> void:
	var flat := Vector3(velocity.x, 0, velocity.z)
	if flat.length() > 0.1:
		global_basis = Basis.looking_at(flat.normalized())


func _shatter() -> void:
	Fx.sparks(get_parent(), global_position, 14)
	Fx.crumbs(get_parent(), global_position, Vector3.UP, 6, 0.08)
	Bus.weapon_moment.emit(&"road_saw", &"break", global_position, 0.6)
	queue_free()


func net_kind() -> StringName:
	return &"saw"


func net_args() -> Array:
	return []


static func net_make(runner: MatchRunner, _args: Array) -> Node3D:
	var s := SawDisc.new()
	s.replica = true
	runner.world.add_child(s)
	return s
