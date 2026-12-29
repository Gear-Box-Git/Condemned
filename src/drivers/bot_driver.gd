class_name BotDriver
extends RefCounted
## Drives through the same CarInput as a person. It knows the RouteMap, sees the other
## cars and hazards, and gets no extra speed, grip or knowledge of anyone's choices.

const SKILL_SPEED := [0.86, 0.94, 1.0]
const SKILL_NOISE := [1.5, 0.8, 0.35]
const SKILL_REACTION := [0.35, 0.2, 0.1]

var car: Car
var map: GameMap
var skill := 1
var rng := RandomNumberGenerator.new()

var _lateral := 0.0
var _branch := -1
var _decided_at := {}
var _think := 0.0
var _noise := 0.0
var _noise_goal := 0.0
var _stuck := 0.0
var _reverse := 0.0
var _fire_hold := 0.0


func _init(for_car: Car, on_map: GameMap, level: int, rng_seed: int) -> void:
	car = for_car
	map = on_map
	skill = clampi(level, 0, 2)
	rng.seed = rng_seed


func on_round_start() -> void:
	_branch = -1
	_decided_at.clear()
	_stuck = 0.0
	_reverse = 0.0
	_lateral = car.spot.lateral


func poll(into: CarInput, rivals: Array[Car], dt: float) -> void:
	into.clear()
	var mask := map.mask()
	var routes := map.routes
	var speed := maxf(car.forward_speed, 0.0)
	_think -= dt
	if _think <= 0.0:
		_think = SKILL_REACTION[skill]
		_noise_goal = rng.randf_range(-1.0, 1.0) * SKILL_NOISE[skill]
		_choose_branch(mask)
		_choose_lateral(mask, rivals, speed)
	_noise = lerpf(_noise, _noise_goal, dt * 1.5)

	var ahead := 5.0 + speed * 0.42
	var target: Vector3
	var want_speed := 99.0
	var min_speed := 0.0
	if _branch >= 0:
		var b := routes.branches[_branch]
		var near := b.line.project(car.global_position).x
		if car.spot.branch != _branch and routes.main.delta(car.spot.s, b.s_from) > 2.0:
			near = 0.0
		target = b.line.point(near + ahead)
		if near + ahead > b.line.length:
			target = routes.main.point(b.s_to + near + ahead - b.line.length)
		want_speed = minf(b.speed, _corner_speed(b.line, near, speed))
		if near > b.line.length - 2.0:
			_branch = -1
	else:
		var s := car.spot.s
		var lane := map.lane_for(car, s + ahead, mask, 1.5)
		target = routes.main.point(s + ahead, clampf(_lateral + _noise, lane.x, lane.y))
		want_speed = _corner_speed(routes.main, s, speed)
		var r := routes.speed_range(s + 4.0, mask)
		var r2 := routes.speed_range(s + speed * 0.7, mask)
		want_speed = minf(want_speed, minf(r.y, r2.y))
		min_speed = maxf(r.x, r2.x)
	want_speed = maxf(want_speed * SKILL_SPEED[skill], min_speed)

	var to := car.global_transform.affine_inverse() * target
	var angle := atan2(to.x, -to.z)
	into.steer = clampf(angle * 2.6 - car.angular_velocity.y * -0.12, -1.0, 1.0)
	if speed > want_speed + 1.0:
		into.brake = clampf((speed - want_speed) * 0.5, 0.2, 1.0)
		into.handbrake = absf(angle) > 0.42 and speed > 14.0 and skill > 0
	else:
		into.throttle = clampf((want_speed - speed) * 0.6 + 0.35, 0.0, 1.0)
	if absf(angle) > 1.2 and speed > 8.0:
		into.throttle = 0.3
	_unstick(into, angle, dt)
	_fight(into, rivals, dt)


func _corner_speed(line: TrackLine, s: float, speed: float) -> float:
	var best := 99.0
	var reach := 14.0 + speed * 1.1
	var d := 2.0
	while d < reach:
		var k := absf(line.curvature(s + d, 9.0))
		if k > 0.004:
			var v := sqrt(car.spec.grip * car.boost * map.routes.grip * 0.84 / k)
			# Room to brake before getting there.
			best = minf(best, sqrt(v * v + 2.0 * car.spec.brake * 0.45 * maxf(d - 9.0, 0.0)))
		d += 4.0
	return best


func _choose_branch(mask: int) -> void:
	if _branch >= 0:
		var on := map.routes.branches[_branch]
		var past := map.routes.main.delta(on.s_from, car.spot.s)
		# Closed again, or shoved past the turning: stay on the road.
		if not on.is_open(mask) or (car.spot.branch != _branch and past > 14.0):
			_branch = -1
		return
	for i in map.routes.branches.size():
		var b := map.routes.branches[i]
		var gap := map.routes.main.delta(car.spot.s, b.s_from)
		if gap < 0.0 or gap > 34.0 or not b.is_open(mask):
			if gap < -5.0 or gap > 60.0:
				_decided_at.erase(i)
			continue
		if _decided_at.has(i):
			continue
		_decided_at[i] = true
		var forced := map.routes.main_closed_at(b.s_from + 6.0, mask)
		var pull := b.appeal * (1.35 if car.spec.rough_grip > 0.9 else 1.0)
		if forced or rng.randf() < pull * 0.5:
			_branch = i


func _choose_lateral(mask: int, rivals: Array[Car], speed: float) -> void:
	var routes := map.routes
	var s := car.spot.s
	var look := 8.0 + speed * 0.75
	var bend := routes.main.curvature(s + look, 14.0)
	var best := INF
	var pick := _lateral
	for i in 9:
		var f := i / 8.0
		var cost := 0.0
		var at := 0.0
		# The lane may pinch further on, so check a few places ahead.
		var fits := true
		at = lerpf(-routes.half_width + 1.5, routes.half_width - 1.5, f)
		for d: float in [4.0, look * 0.5, look, look * 1.5]:
			var lane := map.lane_for(car, s + d, mask, 1.3)
			var out_by := maxf(lane.x - at, at - lane.y)
			if out_by > 0.0:
				cost += out_by * (9.0 if d <= look else 4.0)
				fits = fits and out_by < 0.4
		cost += absf(at - _lateral) * 0.35
		# Inside of the bend is shorter.
		cost -= at * signf(bend) * minf(absf(bend) * 28.0, 0.7)
		for r in rivals:
			var gap := r.race_s - car.race_s
			if gap > 0.0 and gap < look * 1.3 and r.spot.branch < 0:
				var side := absf(r.spot.lateral - at)
				if side < 2.6 and r.forward_speed < speed + 1.5:
					cost += (2.6 - side) * 2.2 * (1.0 - gap / (look * 1.3))
		cost += _tempting(at, s, look, rivals)
		cost += _hazard_cost(routes.main.point(s + look * 0.6, at))
		cost += _hazard_cost(routes.main.point(s + look, at))
		if cost < best:
			best = cost
			pick = at
	_lateral = pick


## Reasons to leave the racing line: a crate when unarmed, or a rival alongside to shove.
func _tempting(at: float, s: float, look: float, rivals: Array[Car]) -> float:
	var cost := 0.0
	if car.weapon == null:
		for p: WeaponPickup in map.get_tree().get_nodes_in_group(&"pickups"):
			if not p.is_ready():
				continue
			var there := map.routes.main.project(p.global_position)
			var gap := map.routes.main.delta(s, there.x)
			if gap > 2.0 and gap < look * 1.6:
				cost -= maxf(1.6 - absf(there.y - at), 0.0) * 0.9
	# Nobody sane shoves going into a bend.
	var bend := absf(map.routes.main.curvature(s + look, 20.0)) + absf(map.routes.main.curvature(s, 12.0))
	if skill > 0 and car.damage.total < 0.7 and bend < 0.03:
		for r in rivals:
			var gap := r.race_s - car.race_s
			var side := r.spot.lateral - car.spot.lateral
			if absf(gap) < 3.5 and absf(side) < 5.0:
				# Aim past them, so the shove carries through.
				cost += absf(r.spot.lateral + signf(side) * 1.0 - at) * 0.55
	return cost


func _hazard_cost(p: Vector3) -> float:
	var cost := 0.0
	for h: Node3D in map.get_tree().get_nodes_in_group(&"bot_avoid"):
		if h.get_meta(&"avoid_owner", -1) == car.player or h.get_meta(&"avoid_only", car.player) != car.player:
			continue
		var d := h.global_position.distance_to(p)
		var r: float = h.get_meta(&"avoid_radius", 2.5)
		if d < r + 1.2:
			cost += (r + 1.2 - d) * 4.0
	return cost


func _unstick(into: CarInput, angle: float, dt: float) -> void:
	if car.controls_locked:
		return
	_stuck = _stuck + dt if absf(car.forward_speed) < 1.5 else maxf(_stuck - dt * 2.0, 0.0)
	if _stuck > 0.9:
		_reverse = 0.8
		_stuck = 0.0
	if _reverse > 0.0:
		_reverse -= dt
		into.throttle = 0.0
		into.brake = 1.0
		into.steer = -signf(angle)
		into.handbrake = false


func _fight(into: CarInput, rivals: Array[Car], dt: float) -> void:
	_fire_hold -= dt
	if car.weapon == null:
		return
	if _fire_hold <= 0.0 and car.weapon.bot_wants_fire(rivals):
		into.fire = rng.randf() < [0.4, 0.75, 1.0][skill]
		if not into.fire:
			_fire_hold = 0.4


## Put back on the road: forget the manoeuvre that got it lost.
func on_reset() -> void:
	_branch = -1
	_reverse = 0.0
	_stuck = 0.0
	_lateral = car.spot.lateral


## Which big piece to charge. Weak bots pick anything; better ones push the most cracked
## piece when it helps their car, and finish one that will land on the leader.
func pick_piece(options: Array, charges: PackedInt32Array) -> int:
	if skill == 0:
		return options[rng.randi() % options.size()]
	var best := -INF
	var pick: int = options[0]
	for o: int in options:
		var score := charges[o] * 0.7 + rng.randf()
		if score > best:
			best = score
			pick = o
	return pick
