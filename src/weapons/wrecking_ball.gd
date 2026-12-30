class_name WreckingBall
extends Node3D
## A heavy ball on a chain. Moved by hand and not by the physics engine, so the chain never
## tugs its car about, stretches or tangles.

const RADIUS := 0.55
const CHAIN := 4.4
const LINKS := 18
const GRAVITY := 16.7
const DRAG := 3.0
## Slower than this against a car it only leans on it.
const BITE := 4.5
## Share of its speed kept when it glances off its own car.
const GLANCE := 0.95
const ROLL_SECONDS := 5.0

var owner_car: Car
var velocity := Vector3.ZERO
var held := true

var _hitch := Vector3.ZERO
var _cool := {}
var _clang := 0.0
var _left := ROLL_SECONDS
var _ball: MeshInstance3D
var _links: MultiMeshInstance3D


func _ready() -> void:
	_ball = WeaponArt.part(&"ball")
	add_child(_ball)
	add_to_group(&"bot_avoid")
	add_to_group(NetProps.GROUP)
	set_meta(&"avoid_radius", 1.8)
	_links = MultiMeshInstance3D.new()
	_links.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_links.top_level = true
	_links.multimesh = MultiMesh.new()
	_links.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_links.multimesh.mesh = WeaponArt.mesh(&"link")
	_links.multimesh.instance_count = LINKS
	add_child(_links)


## Start just off the tail, moving with the car.
func hang() -> void:
	_hitch = Vector3(0, owner_car.spec.box_height - 0.13, owner_car.spec.half.z + 0.22)
	global_position = owner_car.global_transform * (_hitch + Vector3(0, 0.1, 1.0))
	velocity = owner_car.linear_velocity
	reset_physics_interpolation()


func let_go() -> void:
	if not held:
		return
	held = false
	_links.hide()
	Bus.weapon_moment.emit(&"ball_and_chain", &"release", global_position, clampf(velocity.length() / 30.0, 0.2, 1.0))


func hitch() -> Vector3:
	return owner_car.global_transform * _hitch


func _physics_process(dt: float) -> void:
	if not is_instance_valid(owner_car):
		queue_free()
		return
	for key: Car in _cool.keys():
		_cool[key] -= dt
		if _cool[key] <= 0.0:
			_cool.erase(key)
	_clang -= dt
	if held and owner_car.out:
		let_go()
	if not held:
		_left -= dt
		if _left <= 0.0:
			queue_free()
			return
	var from := global_position
	velocity.y -= GRAVITY * dt
	var on_ground := _move(dt)
	if on_ground:
		var flat := Vector3(velocity.x, 0, velocity.z)
		flat = flat.move_toward(Vector3.ZERO, DRAG * dt)
		velocity = Vector3(flat.x, velocity.y, flat.z)
	if held:
		_pull(dt)
	for car: Car in get_tree().get_nodes_in_group(&"cars"):
		if not car.out:
			_touch(car, dt)
	_roll(from)


func _move(dt: float) -> bool:
	var space := get_world_3d().direct_space_state
	var step := velocity * dt
	var flat := Vector3(step.x, 0, step.z)
	if flat.length() > 0.001:
		var reach := flat + flat.normalized() * RADIUS
		var q := PhysicsRayQueryParameters3D.create(global_position, global_position + reach, Car.LAYER_SCENERY)
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and hit.normal.y < 0.6:
			_bounce(hit.position, hit.normal)
			step = velocity * dt
	global_position += step
	var floor_at := GroundPatch.ground_hit(get_world_3d(), global_position)
	if floor_at.is_empty() or global_position.y - RADIUS > floor_at.position.y + 0.02:
		return false
	global_position.y = floor_at.position.y + RADIUS
	velocity.y = maxf(velocity.y, minf(-velocity.y * 0.25, 2.0))
	return true


func _bounce(at: Vector3, normal: Vector3) -> void:
	var into := -velocity.dot(normal)
	if into <= 0.0:
		return
	velocity += normal * into * 1.35
	if into > 5.0 and _clang <= 0.0:
		_clang = 0.25
		var force := clampf(into / 22.0, 0.2, 1.0)
		Chips.spawn(get_parent(), at, normal, force)
		Bus.weapon_moment.emit(&"ball_and_chain", &"clang", at, force)


## The chain only pulls. What the car gives the ball it does not feel itself.
func _pull(dt: float) -> void:
	# The car has yet to move this frame; the chain is measured from where it will be.
	var arm := hitch() - owner_car.global_position
	var end_speed := owner_car.linear_velocity + owner_car.angular_velocity.cross(arm)
	var from := hitch() + end_speed * dt
	var out := global_position - from
	var length := out.length()
	if length <= CHAIN:
		return
	var way := out / length
	global_position = from + way * CHAIN
	var away := (velocity - end_speed).dot(way)
	if away > 0.0:
		velocity -= way * away


func _touch(car: Car, dt: float) -> void:
	var ahead := car.linear_velocity * dt
	var near := Blow.nearest(car, global_position - ahead) + ahead
	var off := global_position - near
	if off.length() >= RADIUS:
		return
	off.y = 0.0
	if off.length() < 0.02:
		# Inside the bodywork: leave by the nearer flank.
		var side := car.global_basis.x
		off = side * (1.0 if (global_position - ahead - car.global_position).dot(side) > 0.0 else -1.0)
	var way := off.normalized()
	var closing := -(velocity - car.linear_velocity).dot(way)
	global_position += way * (RADIUS - minf(off.length(), RADIUS))
	if closing <= 0.0:
		return
	velocity += way * closing * (1.0 if car == owner_car else 1.25)
	if car == owner_car and way.dot(car.global_basis.z) > 0.7:
		# Braking runs it into the tail. It glances off to one side and keeps most of its speed.
		var lean := (global_position - ahead - car.global_position).dot(car.global_basis.x) - car.input.steer * 0.3
		velocity += car.global_basis.x * (1.0 if lean >= 0.0 else -1.0) * closing * GLANCE
	if (car == owner_car and held) or closing < BITE or _cool.has(car):
		return
	_cool[car] = 0.6
	# A ball lying in the road is a bump in the night, not a second blow.
	var own := clampf(Vector2(velocity.x, velocity.z).length() / 8.0, 0.35, 1.0) if not held else 1.0
	var damage := clampf((closing - BITE + 2.0) * 0.022, 0.05, 0.30) * own
	var turn := way.cross(near - car.global_position).y * -0.5 * minf(closing * 0.1, 0.9)
	Blow.strike(car, near, -way, damage, -way * minf(closing * 0.45, 6.5) + Vector3.UP * 0.8, turn, owner_car.player)
	Bus.weapon_moment.emit(&"ball_and_chain", &"hit", near, clampf(closing / 18.0, 0.2, 1.0))
	Fx.sparks(get_parent(), near, 14)


func _roll(from: Vector3) -> void:
	if held:
		# The lug faces the chain.
		var to := (hitch() - global_position).normalized()
		_ball.basis = _ball.basis.slerp(Basis(Quaternion(Vector3.UP, to)), 0.35).orthonormalized()
		return
	var step := global_position - from
	var axis := Vector3.UP.cross(step)
	if axis.length() > 0.0005:
		_ball.basis = (Basis(axis.normalized(), axis.length() / RADIUS) * _ball.basis).orthonormalized()


func _process(_dt: float) -> void:
	if not held or not is_instance_valid(owner_car):
		return
	var a := owner_car.get_global_transform_interpolated() * _hitch
	var ball := get_global_transform_interpolated().origin
	var b := ball + (a - ball).normalized() * (RADIUS + 0.2)
	var slack := maxf(CHAIN - RADIUS - a.distance_to(b), 0.0)
	var low := minf(a.y, ball.y) - 0.42
	var last := a
	for i in LINKS:
		var f := (i + 1.0) / LINKS
		var p := a.lerp(b, f)
		p.y = maxf(p.y - slack * 0.9 * 4.0 * f * (1.0 - f) * 0.5, low)
		var way := p - last
		if way.length() < 0.001:
			way = Vector3.BACK * 0.001
		var turned := Basis.looking_at(way.normalized(), Vector3(0.1, 1, 0.1))
		# Links stand crosswise to their neighbours.
		var size := clampf(way.length() / 0.26, 0.7, 1.1)
		_links.multimesh.set_instance_transform(
			i, Transform3D((turned * Basis(Vector3.BACK, PI / 2 * (i % 2))).scaled_local(Vector3(1, 1, size)), (p + last) * 0.5)
		)
		last = p


func net_kind() -> StringName:
	return &"ball"


func net_args() -> Array:
	return [owner_car.player]


func net_anchor() -> int:
	return owner_car.player if held else -1


func net_state() -> Array:
	return [held]


func apply_net_state(state: Array) -> void:
	held = state[0]
	_links.visible = held


## Only drawn: the chain hangs from the car to wherever the host puts the ball.
static func net_make(runner: MatchRunner, args: Array) -> Node3D:
	var ball := WreckingBall.new()
	ball.owner_car = runner.cars[int(args[0])]
	runner.world.add_child(ball)
	ball.hang()
	ball.set_physics_process(false)
	for rig: WeaponRig in ball.owner_car.find_children("*", "WeaponRig", false, false):
		if rig.parts.has(&"ball"):
			rig.parts[&"ball"].hide()
	return ball
