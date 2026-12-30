class_name MagnetField
extends Node3D
## One use of the magnet: gathers what is loose, holds it over the bonnet, throws it, and
## then watches what it threw for hits.

const REACH := 15.0
const MOST := 5
const PULL_SECONDS := 1.4
const THROW_SPEED := 27.0
## A panel this worn hangs loose enough to be torn off the car in front.
const LOOSE := 0.2
const RIP_REACH := 11.0

var car: Car
var pulling := true
var age := 0.0

## [body, where it was taken from, seconds held, its old collision layer and mask]
var _held: Array[Array] = []
## [body, damage, seconds left]
var _flying: Array[Array] = []


func begin() -> void:
	_rip_panel()
	_raise_rubble()
	_scrape_verge()


## At least two scraps are always about; litter and wreckage give more and heavier.
func _scrape_verge() -> void:
	var side := car.global_basis.x
	for i in 2:
		var at := car.global_position + side * (5.0 if i == 0 else -5.0) - car.forward() * (1.0 + i)
		var s := Litter.create([&"scrap_a", &"scrap_b"][i], 14.0, 0.055)
		get_parent().add_child(s)
		s.global_position = GroundPatch.ground_at(get_world_3d(), at) + Vector3.UP * 0.2
		s.reset_physics_interpolation()
		_grab(s)


## A fallen piece nearby gives real lumps.
func _raise_rubble() -> void:
	var map: GameMap = null
	if get_parent().get_parent():
		map = get_parent().get_parent().get(&"map") as GameMap
	if map == null:
		return
	var here := Vector2(car.global_position.x, car.global_position.z)
	for p in map.pieces:
		if p.state != DemolitionPiece.State.DOWN or p.landing_zone.size() < 3:
			continue
		var spots: Array = Array(p.landing_zone)
		spots.sort_custom(func(a: Vector2, b: Vector2) -> bool:
			return a.distance_squared_to(here) < b.distance_squared_to(here))
		var inside := Geometry2D.is_point_in_polygon(here, p.landing_zone)
		if not inside and spots[0].distance_to(here) > REACH:
			continue
		for i in 3:
			var spot: Vector2 = here.lerp(spots[i], minf(4.0 / maxf(here.distance_to(spots[i]), 0.1), 1.0))
			var c := Litter.create([&"chunk_a", &"chunk_b", &"chunk_c"][i], 60.0, 0.10)
			get_parent().add_child(c)
			c.global_position = GroundPatch.ground_at(
				get_world_3d(), Vector3(spot.x, car.global_position.y, spot.y)) + Vector3.UP * 0.4
			c.reset_physics_interpolation()
			_grab(c)
		return


func _rip_panel() -> void:
	for r in Blow.rivals(get_tree(), car):
		var to := r.global_position - car.global_position
		if to.length() > RIP_REACH or to.normalized().dot(car.forward()) < 0.6 or r.shield > 0.0:
			continue
		for zone in 4:
			if r.damage.zones[zone] >= LOOSE and not r.damage.panels_off[zone]:
				r.damage.panels_off[zone] = true
				Bus.panel_lost.emit(r, zone)
				return


func _physics_process(dt: float) -> void:
	age += dt
	if pulling:
		if car.out or car.weapon == null or car.weapon.get(&"field") != self:
			_drop_all()
		else:
			_look_for_more()
			_carry(dt)
			if age >= PULL_SECONDS:
				throw()
	_watch(dt)
	if not pulling and _flying.is_empty():
		queue_free()


func _look_for_more() -> void:
	for body: RigidBody3D in get_tree().get_nodes_in_group(&"magnetic"):
		if _held.size() >= MOST:
			return
		if body.global_position.distance_to(car.global_position) < REACH and not body.has_meta(&"taken"):
			_grab(body)


func _grab(body: RigidBody3D) -> void:
	if _held.size() >= MOST or body.is_queued_for_deletion():
		return
	body.set_meta(&"taken", true)
	body.set_meta(NetProps.CARRIER, car.player)
	_held.append([body, body.global_position, 0.0, body.collision_layer, body.collision_mask])
	body.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	body.freeze = true
	body.collision_layer = 0
	body.collision_mask = 0
	Bus.weapon_moment.emit(&"magnet", &"grab", body.global_position, clampf(body.mass / 60.0, 0.2, 1.0))


## Where item `i` hovers: a ring in front of the magnet's face.
func _slot(i: int) -> Vector3:
	var a := TAU * i / MOST + age * 2.5
	var mount := car.visual.weapon_mount()
	return car.global_transform * (mount + Vector3(cos(a) * 0.8, 0.75 + sin(a) * 0.55, -1.0))


func _carry(dt: float) -> void:
	_held = _held.filter(func(h: Array) -> bool: return is_instance_valid(h[0]))
	for i in _held.size():
		var h := _held[i]
		var body: RigidBody3D = h[0]
		h[2] += dt
		var f := smoothstep(0.0, 0.55, h[2])
		# Rides along with the car while it comes in, so speed never leaves it behind.
		h[1] += car.linear_velocity * dt * minf(f * 2.0, 1.0)
		var goal := _slot(i)
		var at: Vector3 = h[1].lerp(goal, f) + Vector3.UP * sin(f * PI) * 0.8
		body.global_transform = Transform3D(body.global_basis.rotated(Vector3(0.6, 0.8, 0).normalized(), dt * 4.0), at)


func throw() -> void:
	pulling = false
	var fwd := car.forward()
	for i in _held.size():
		var body: RigidBody3D = _held[i][0]
		_free_body(_held[i])
		body.global_position = car.global_transform * Vector3((i - 2) * 0.35, 1.25 + (i % 2) * 0.3, -car.spec.half.z - 0.6)
		body.reset_physics_interpolation()
		body.add_collision_exception_with(car)
		body.linear_velocity = car.linear_velocity + fwd * (THROW_SPEED - i * 1.5) + Vector3.UP * 1.2
		body.linear_velocity += car.global_basis.x * (i - 2) * 0.45
		body.angular_velocity = Vector3(9.0, 3.0 * (i - 2), 4.0)
		if body is DynamiteStick:
			body.owner_player = car.player
		else:
			_flying.append([body, body.get_meta(&"bite", 0.11), 1.3])
	if car.weapon:
		car.weapon.rig.recoil = 1.0
	Bus.weapon_moment.emit(&"magnet", &"throw", car.global_position, clampf(_held.size() / 5.0, 0.2, 1.0))
	_held.clear()


func _drop_all() -> void:
	pulling = false
	for h in _held:
		if is_instance_valid(h[0]):
			_free_body(h)
			h[0].linear_velocity = car.linear_velocity * 0.6
	_held.clear()


func _free_body(h: Array) -> void:
	var body: RigidBody3D = h[0]
	body.freeze = false
	body.collision_layer = h[3]
	body.collision_mask = h[4]
	body.remove_meta(&"taken")
	body.remove_meta(NetProps.CARRIER)


func _watch(dt: float) -> void:
	var others := Blow.rivals(get_tree(), car)
	for f: Array in _flying.duplicate():
		f[2] -= dt
		if not is_instance_valid(f[0]) or f[2] <= 0.0:
			_flying.erase(f)
			continue
		var body: RigidBody3D = f[0]
		for r in others:
			var rel := body.linear_velocity - r.linear_velocity
			# Look a step ahead: the bump itself would take the speed out of it first.
			var next := body.global_position + rel * dt
			if minf(Blow.gap(r, body.global_position), Blow.gap(r, next)) > 0.45 or rel.length() < 6.0:
				continue
			var way := rel.normalized()
			Blow.strike(r, Blow.nearest(r, body.global_position), way, f[1], way * 20.0 * f[1], 0.0, car.player)
			Bus.weapon_moment.emit(&"magnet", &"hit", body.global_position, clampf(f[1] * 8.0, 0.3, 1.0))
			Fx.sparks(get_parent(), body.global_position, 8)
			_flying.erase(f)
			break


func _exit_tree() -> void:
	for h in _held:
		if is_instance_valid(h[0]) and h[0].has_meta(&"taken"):
			h[0].remove_meta(&"taken")
			h[0].remove_meta(NetProps.CARRIER)
