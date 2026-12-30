class_name Car
extends RigidBody3D
## Arcade car on four sprung rays. Tyre forces act at the centre of mass and the yaw rate
## is steered directly, so it answers at once and never flips from cornering.

const GRAVITY_SCALE := 1.7
const SPRING := 190.0
const DAMPER := 17.0
const DRIFT_GRIP := 0.52
## A blow against scenery this fast, in m/s, counts as strength 1 in Bus.car_hit.
const SCRAPE_SPEED := 22.0
const LAYER_GROUND := 1
const LAYER_SCENERY := 2
const LAYER_CAR := 4
const LAYER_DEBRIS := 8

## The bodywork was hit: place and direction in car space, strength 0 to 1.
signal dented(at: Vector3, dir: Vector3, strength: float)

var player := 0
var spec: CarSpec
var damage := CarDamage.new()
var visual: CarVisual
var input := CarInput.new()
var weapon: Weapon

## Race state, written by the match.
var spot := RouteMap.Spot.new()
## Distance raced, never wrapped; negative on the grid.
var race_s := 0.0
var out := false
## Pack aid for pace and grip, 1.0 to 1.18. Same rule for humans and bots.
var boost := 1.0
var controls_locked := true
var shield := 0.0
## Share of every blow that counts. Solo jobs lower it; matches leave it at 1 for everyone.
var softness := 1.0
## Set by sticky patches each tick, eased back here.
var drag_factor := 0.0

var forward_speed := 0.0
var side_speed := 0.0
var drifting := false
var grounded := 0
var on_rough := false
## Share of its grip the ground takes away: meta `slick` on a pool or a sheet of ice.
var slick := 0.0
var last_velocity := Vector3.ZERO
var last_attacker := -1
## Counts every time it was set down somewhere, so other computers do not slide it there.
var jumps := 0
## On a computer that joined a networked match: this car only predicts the host's. It takes
## no damage and its weapon never fires here.
var replica := false

var _hub_y := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _spin := 0.0
var _steer := 0.0
var _slip := 0.0
var _normal := Vector3.UP
var _accel_smooth := Vector3.ZERO
var _hit_cool := {}
var _air_time := 0.0


static func create(spec_id: StringName, player_index: int, colour: Color) -> Car:
	var car := Car.new()
	car.player = player_index
	car.spec = CarSpec.get_spec(spec_id)
	car.name = "Car%d" % (player_index + 1)
	car._setup(colour)
	return car


func _setup(colour: Color) -> void:
	mass = spec.mass
	gravity_scale = GRAVITY_SCALE
	can_sleep = false
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 8
	collision_layer = LAYER_CAR
	collision_mask = LAYER_GROUND | LAYER_SCENERY | LAYER_CAR | LAYER_DEBRIS
	center_of_mass_mode = CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, spec.wheel_radius + 0.1, 0)
	var h := spec.half
	inertia = Vector3(h.z * h.z, h.z * h.z, h.z * h.z * 0.6) * mass * 0.45
	var pm := PhysicsMaterial.new()
	pm.friction = 0.12
	pm.bounce = 0.15
	physics_material_override = pm
	var shape := CollisionShape3D.new()
	shape.shape = _hull()
	add_child(shape)
	visual = CarVisual.create(spec, colour)
	add_child(visual)


## A box with its lower nose, tail and sides cut back, so kerbs and rubble slide under.
func _hull() -> ConvexPolygonShape3D:
	var h := spec.half
	var c := spec.box_height
	var p := PackedVector3Array()
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			p.append(Vector3(sx * h.x * 0.9, c - h.y, sz * h.z * 0.74))
			p.append(Vector3(sx * h.x, c - h.y * 0.1, sz * h.z))
			p.append(Vector3(sx * h.x * 0.95, c + h.y, sz * h.z * 0.95))
	var shape := ConvexPolygonShape3D.new()
	shape.points = p
	return shape


func forward() -> Vector3:
	return -global_basis.z


func _physics_process(dt: float) -> void:
	last_velocity = linear_velocity
	for key: int in _hit_cool.keys():
		_hit_cool[key] -= dt
		if _hit_cool[key] <= 0.0:
			_hit_cool.erase(key)
	shield = maxf(shield - dt, 0.0)
	if freeze:
		return
	_suspend()
	_drive(dt)
	drag_factor = maxf(drag_factor - dt * 2.0, 0.0)
	_pose_visual(dt)
	if weapon and not out and not controls_locked and not replica:
		weapon.tick(dt, input.fire)
		if weapon.is_empty():
			weapon = null


func _suspend() -> void:
	var space := get_world_3d().direct_space_state
	var up := global_basis.y
	grounded = 0
	on_rough = false
	slick = 0.0
	var normal := Vector3.ZERO
	var reach := spec.travel + spec.wheel_radius
	for i in 4:
		var hub := spec.wheel_position(i)
		var top := global_transform * (hub + Vector3(0, spec.travel, 0))
		var q := PhysicsRayQueryParameters3D.create(
			top, top - up * (reach + spec.travel * 0.6), LAYER_GROUND | LAYER_SCENERY, [get_rid()]
		)
		var hit := space.intersect_ray(q)
		if hit.is_empty() or hit.normal.dot(up) < 0.35:
			_hub_y[i] = move_toward(_hub_y[i], -spec.travel * 0.6, 0.04)
			continue
		var gap: float = top.distance_to(hit.position)
		# Rest sits where the spring holds the car's own weight.
		var squash := reach - gap
		_hub_y[i] = clampf(squash, -spec.travel * 0.6, spec.travel * 0.8)
		var sag := 9.8 * GRAVITY_SCALE / SPRING
		if squash > -sag:
			grounded += 1
			normal += hit.normal
			if hit.collider.has_meta(&"rough"):
				on_rough = true
			slick += float(hit.collider.get_meta(&"slick", 0.0)) * 0.25
			var arm: Vector3 = hit.position - global_position
			var vel := (linear_velocity + angular_velocity.cross(arm)).dot(up)
			var push := maxf((squash + sag) * SPRING - vel * DAMPER, 0.0)
			apply_force(up * minf(push, 90.0) * mass * 0.25, arm)
	_normal = normal.normalized() if grounded > 0 else Vector3.UP


func _drive(dt: float) -> void:
	var fwd := forward().slide(_normal).normalized()
	var side := fwd.cross(_normal).normalized()
	forward_speed = linear_velocity.dot(fwd)
	side_speed = linear_velocity.dot(side)
	var speed := linear_velocity.length()
	_slip = atan2(side_speed, absf(forward_speed) + 2.0)

	var throttle := input.throttle
	var brake := input.brake
	var steer := clampf(input.steer, -1.0, 1.0)
	if controls_locked or out:
		throttle = 0.0
		brake = 1.0 if out else 0.0
		steer = 0.0
	steer = clampf(steer + damage.steer_pull() * clampf(speed / 10.0, 0.0, 1.0), -1.0, 1.0)
	_steer = move_toward(_steer, steer, dt * (9.0 if absf(steer) >= absf(_steer) else 13.0))

	if grounded == 0:
		_air_time += dt
		_fly(dt)
		return
	_air_time = 0.0
	var hold := grounded / 4.0

	# Along the road
	var top := spec.top_speed * damage.speed_factor() * boost * (1.0 - 0.55 * drag_factor)
	var push := 0.0
	if throttle > 0.0:
		var x := clampf(forward_speed / top, -1.0, 2.0)
		push += throttle * spec.accel * boost * (1.0 - x * absf(x))
	if brake > 0.0:
		if forward_speed > 1.0:
			push -= brake * spec.brake
		elif not out:
			push -= brake * spec.accel * 0.8 * clampf(1.0 + forward_speed / 11.0, 0.0, 1.0)
	if throttle == 0.0 and brake == 0.0:
		push -= signf(forward_speed) * minf(absf(forward_speed) / dt * 0.2, 3.5)
	if out:
		push = clampf(-forward_speed / dt * 0.2, -14.0, 14.0)
	if drag_factor > 0.0:
		push -= forward_speed * 1.6 * drag_factor

	# Across it
	var grip := spec.grip * damage.grip_factor() * boost
	grip *= 1.0 - slick
	if on_rough:
		grip *= spec.rough_grip
		if spec.rough_grip < 0.9:
			push -= signf(forward_speed) * minf(absf(forward_speed) * 0.12, 2.5)
	var wants_drift := input.handbrake and forward_speed > 7.0 and not out
	if wants_drift:
		drifting = true
	elif drifting and (absf(_slip) < 0.1 or speed < 6.0):
		drifting = false
	if drifting:
		# A held slide near 25 degrees; past that the tyres bite again instead of spinning out.
		grip *= lerpf(DRIFT_GRIP, 1.05, smoothstep(0.4, 0.85, absf(_slip)))
		# Sliding would bleed all the speed away; hand most of it back while on the gas.
		push += throttle * minf(absf(side_speed) * 1.1, 9.0)
		if input.handbrake:
			push -= 3.0
	var pull := clampf(-side_speed / dt * 0.35, -grip, grip)
	apply_central_force((fwd * push + side * pull) * mass * hold)

	# Turn
	var low := clampf(absf(forward_speed) / 6.0, 0.0, 1.0)
	var rate := minf(spec.turn_rate, spec.grip * 1.12 / maxf(absf(forward_speed), 1.0))
	if drifting:
		rate = minf(spec.turn_rate, rate * 1.75)
	var want := -_steer * rate * low * signf(forward_speed)
	if drifting:
		# Turn the nose toward travel, so letting go of the stick straightens the car.
		want += -_slip * 1.6
		if absf(_slip) > 0.55 and signf(want) == signf(_slip):
			want *= 0.4
		if absf(_slip) > 0.9:
			want += -signf(_slip) * 1.2
	var yaw := angular_velocity.dot(_normal)
	apply_torque(_normal * (want - yaw) * inertia.y * (11.0 if not drifting else 8.0) * hold)
	var tumble := angular_velocity - _normal * yaw
	apply_torque(-tumble * inertia.x * 2.5)


func _fly(_dt: float) -> void:
	# Level out gently so jumps land on wheels.
	var tilt := global_basis.y.cross(Vector3.UP)
	apply_torque((tilt * 7.0 - angular_velocity * 2.2) * inertia.x)


func _pose_visual(dt: float) -> void:
	_spin = fposmod(_spin + forward_speed / spec.wheel_radius * dt, TAU)
	var acc := (linear_velocity - last_velocity) / dt
	_accel_smooth = _accel_smooth.lerp(global_basis.inverse() * acc, 0.12)
	var yaw_lat := -forward_speed * angular_velocity.y * 0.0022
	var lean := Vector2(clampf(-_accel_smooth.z * 0.003, -0.05, 0.06), clampf(yaw_lat, -0.09, 0.09))
	visual.pose(-_steer * 0.5, _spin, _hub_y, lean)
	visual.set_brake_lights(input.brake > 0.1 and forward_speed > 1.0)


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	for i in state.get_contact_count():
		var other := state.get_contact_collider_object(i)
		if other == null:
			continue
		var id := other.get_instance_id()
		var n := state.get_contact_local_normal(i)
		if other is Car and not out:
			# Leaning on each other must not lock two cars together: ease them apart.
			state.linear_velocity += Vector3(n.x, 0.0, n.z) * 9.0 * state.step
		if _hit_cool.has(id) or n.y > 0.75:
			continue
		var at := state.get_contact_local_position(i)
		var their_vel := Vector3.ZERO
		if other is Car:
			their_vel = other.last_velocity
		elif other is RigidBody3D:
			their_vel = other.linear_velocity
		var closing := -(last_velocity - their_vel).dot(n)
		if closing < 2.5:
			continue
		_hit_cool[id] = 0.3
		if other is Car:
			_shoved.call_deferred(other, at, n, closing)
		elif not (other is RigidBody3D and other.mass < 200.0):
			_scraped.call_deferred(at, n, closing)


## Car on car. Runs once on each side; `n` points at this car.
func _shoved(other: Car, at: Vector3, n: Vector3, closing: float) -> void:
	if out and freeze:
		return
	var share := other.spec.mass / (spec.mass + other.spec.mass)
	var flat := Vector3(n.x, 0.0, n.z).normalized()
	apply_central_impulse((flat * closing * 0.55 * share + Vector3.UP * minf(closing * 0.04, 0.6)) * mass)
	var theirs := maxf(-other.last_velocity.dot(-n), 0.0)
	var mine := maxf(-last_velocity.dot(n), 0.0)
	# The one doing the ramming takes far less.
	var blame := theirs / maxf(theirs + mine, 0.1)
	take_hit(at, -n, maxf(closing - 2.5, 0.0) * 0.032 * lerpf(0.35, 1.2, blame), other.player)
	Bus.car_hit.emit(self, at, clampf(closing / 18.0, 0.0, 1.0))


func _scraped(at: Vector3, n: Vector3, closing: float) -> void:
	take_hit(at, -n, maxf(closing - 6.0, 0.0) * 0.01, -1)
	Bus.car_hit.emit(self, at, clampf(closing / SCRAPE_SPEED, 0.0, 1.0))


## All damage comes through here. `dir` is the way the blow travels, in world space.
func take_hit(at: Vector3, dir: Vector3, amount: float, attacker: int) -> void:
	amount *= softness
	if replica or out or shield > 0.0 or amount <= 0.0:
		return
	if attacker >= 0:
		last_attacker = attacker
	var local := global_transform.affine_inverse() * at
	var zone := CarDamage.zone_of(local, spec.half)
	var way := global_basis.inverse() * dir
	var strength := clampf(amount * 7.0, 0.1, 1.0)
	visual.dent(local, way, strength)
	dented.emit(local, way, strength)
	if damage.hit(zone, amount):
		Bus.panel_lost.emit(self, zone)
	visual.set_damage(damage.zones, damage.total)


func place(xform: Transform3D, speed := 0.0) -> void:
	jumps += 1
	global_transform = xform
	linear_velocity = -xform.basis.z * speed
	angular_velocity = Vector3.ZERO
	last_velocity = linear_velocity
	drifting = false
	_steer = 0.0
	reset_physics_interpolation()


## Good as new, on the spot.
func mend() -> void:
	damage.reset()
	visual.repair()
	visual.set_damage(damage.zones, damage.total)


func start_fresh(xform: Transform3D) -> void:
	out = false
	freeze = false
	collision_layer = LAYER_CAR
	mend()
	visual.set_wreck(false)
	weapon = null
	shield = 0.0
	drag_factor = 0.0
	boost = 1.0
	last_attacker = -1
	controls_locked = true
	input.clear()
	place(xform)
	show()


func upside_down() -> bool:
	return global_basis.y.y < 0.3


func drift_amount() -> float:
	return clampf(absf(_slip) * 1.8, 0.0, 1.0) if grounded > 0 else 0.0


func air_time() -> float:
	return _air_time
