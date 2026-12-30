class_name BotDriver
extends RefCounted
## Drives through the same CarInput as a person. It knows the RouteMap, sees the other
## cars and hazards, and gets no extra speed, grip or knowledge of anyone's choices.

const SKILL_SPEED := [0.86, 0.94, 1.0]
const SKILL_NOISE := [1.5, 0.8, 0.35]
const SKILL_REACTION := [0.35, 0.2, 0.1]
## Seconds of road ahead in which each skill notices that the way narrows.
const SKILL_SIGHT := [1.5, 2.0, 2.4]
## Metres sideways per metre forward that a car can drift across the road without a fuss.
const SHIFT := 0.17
## The same when it has to swerve. What it cannot reach even so, it must brake for.
const SWERVE := 0.36
## Seconds that a slide sideways carries on before the tyres can turn it.
const DRIFT := 0.3
## Metres of road between obstacles that a pack needs to stay abreast, and the gap in a queue.
const TWO_ABREAST := 7.0
const ROOM := 5.5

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
## Lateral range that still leads through everything in sight, and when it was worked out.
var _way := Vector2(-99.0, 99.0)
var _way_age := 1.0
var _must := Vector2(-99.0, 99.0)
## Metres to the next place too narrow for two cars, INF if there is none in sight.
var _pinch := INF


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
	_way_age = 1.0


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
		_way_age += dt
		if _way_age > 0.05:
			_way_age = 0.0
			_way = _way_through(s, mask, speed, SHIFT, 1.4, 0.7)
			_pinch = _next_pinch(s, mask, speed)
			_must = _way_through(s, mask, speed, SWERVE, 1.2, 0.2)
		if _way.y - _way.x < 5.0:
			# Aiming far ahead cuts the bend; in a narrow place that means the wreckage.
			ahead *= 0.7
		target = routes.main.point(s + ahead, clampf(_lateral + _noise, _way.x, _way.y))
		want_speed = _corner_speed(routes.main, s, speed)
		# Too far over to make the gap at this pace: slow down until it can be made.
		# Running wide over the kerb is no reason to, only something in the way is.
		var kerb := routes.half_width - 1.5
		var across := routes.main.point(s, 1.0) - routes.main.point(s, 0.0)
		var soon := car.spot.lateral + car.linear_velocity.dot(across) * DRIFT
		var short := -1.0
		if _must.x > -kerb:
			short = _must.x - soon - 0.2
		if _must.y < kerb:
			short = maxf(short, soon - _must.y - 0.2)
		if short > 0.0 and speed > 11.0:
			want_speed = minf(want_speed, maxf(speed - 1.0 - short * 3.0, 11.0))
		want_speed = minf(want_speed, _queue_speed(rivals))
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


## Where across the road a car may be now and still get past everything it can see coming.
## A gap far off leaves time to move over; a near one does not. The nearest one decides.
func _way_through(s: float, mask: int, speed: float, shift: float, margin: float, extra: float) -> Vector2:
	var out := Vector2(-99.0, 99.0)
	var sight := 12.0 + speed * float(SKILL_SIGHT[skill])
	var d := 1.0
	while d < sight:
		var lane := map.lane_for(car, s + d, mask, margin)
		# Wreckage gets more room than the kerb does, where there is room to give.
		var spare := clampf((lane.y - lane.x - 2.0) * 0.25, 0.0, extra)
		if lane.x > 1.5 - map.routes.half_width:
			lane.x += spare
		if lane.y < map.routes.half_width - 1.5:
			lane.y -= spare
		var slack := maxf(d - 4.0, 0.0) * shift
		out.x = clampf(lane.x - slack, out.x, out.y)
		out.y = clampf(lane.y + slack, out.x, out.y)
		d += 3.0
	return out


func _next_pinch(s: float, mask: int, speed: float) -> float:
	var sight := 6.0 + speed * float(SKILL_SIGHT[skill])
	var d := 0.0
	while d < sight:
		var lane := map.lane_for(car, s + d, mask, 0.0)
		if lane.y - lane.x < TWO_ABREAST:
			return d
		d += 3.0
	return INF


## Two cars side by side do not fit through a gap for one. The one behind lets the other go.
func _queue_speed(rivals: Array[Car]) -> float:
	var want := 99.0
	if _pinch == INF:
		return want
	# Still on the side that is blocked: whoever is in the open side has the right of way.
	var over := car.spot.lateral < _way.x or car.spot.lateral > _way.y
	for r in rivals:
		var gap := r.race_s - car.race_s
		if gap <= 0.0 or gap > 9.0 or r.spot.branch >= 0:
			continue
		if (gap > ROOM or not over) and absf(r.spot.lateral - car.spot.lateral) > 2.4:
			continue
		want = minf(want, maxf(r.forward_speed - 1.5 + maxf(gap - ROOM, 0.0) * 1.5, 6.0))
	return want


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
		# From the far side of the road it is too late to turn off.
		var mouth := map.routes.main.project(b.line.point(0.0), b.s_from).y
		var reachable := absf(mouth - car.spot.lateral) < 1.5 + gap * 0.2
		if forced or (reachable and rng.randf() < pull * 0.5):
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
		cost += maxf(maxf(_way.x - at, at - _way.y), 0.0) * 9.0
		# Hugging the wreckage leaves nothing for running a little wide.
		if _way.x > 1.5 - routes.half_width:
			cost += maxf(_way.x + 1.0 - at, 0.0) * 1.5
		if _way.y < routes.half_width - 1.5:
			cost += maxf(at - _way.y + 1.0, 0.0) * 1.5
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


## Which big piece to charge. Easy bots pick anything. Better ones push on with a piece that
## is already cracked, the buggy most of all, since it gains from rubble. Hard ones also drop
## a piece when a rival is on course to be under it. All of it is plain to see on screen.
func pick_piece(options: Array, charges: PackedInt32Array) -> int:
	if skill == 0:
		return options[rng.randi() % options.size()]
	var keen := 0.9 if car.spec.rough_grip > 0.9 else 0.6
	var best := -INF
	var pick: int = options[0]
	for o: int in options:
		var score := charges[o] * keen + rng.randf()
		if skill > 1 and charges[o] == MatchRules.CHARGES_TO_FALL - 1 and _would_catch(map.pieces[o]):
			score += 1.5
		if score > best:
			best = score
			pick = o
	return pick


## True if some car still racing should be passing the landing zone as the piece comes down.
func _would_catch(piece: DemolitionPiece) -> bool:
	if piece.landing_zone.is_empty():
		return false
	var mid := Vector2.ZERO
	for p in piece.landing_zone:
		mid += p / piece.landing_zone.size()
	var main := map.routes.main
	var at := main.project(Vector3(mid.x, car.global_position.y, mid.y)).x
	var lands := DemolitionPiece.WARNING_SECONDS + piece.fall_seconds * 0.7
	for c: Car in map.get_tree().get_nodes_in_group(&"cars"):
		if c.out or c == car:
			continue
		var there := fposmod(at - c.spot.s, main.length) / maxf(c.forward_speed, 5.0)
		if absf(there - lands) < 1.0:
			return true
	return false
