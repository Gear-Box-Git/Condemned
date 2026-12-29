class_name ChaseCamera
extends Camera3D
## One camera for everyone: behind and above the pack, looking along the track.
## It rides the smoothed main line, never the cars' own headings, so it cannot swing
## side-on; it only pulls back until every live car fits.

const FRAME_X := 0.84
const FRAME_TOP := 0.72
const FRAME_BOTTOM := 0.8

var map: GameMap
var cars: Array[Car] = []
## Multiplies every shake; tests set 0.
var shake_scale := 1.0

## Race distance, like Car.race_s: measured from the start line.
var _s := 0.0
var _s_speed := 0.0
var _dist := 26.0
var _shake := 0.0
var _heading := Vector3.FORWARD
var _side := Vector3.ZERO
var _ready_to_follow := false
var _faded := {}
var _time := 0.0


func _ready() -> void:
	fov = 42.0
	far = 600.0
	near = 0.5
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Bus.camera_shake.connect(add_shake)
	Bus.explosion.connect(func(_at: Vector3, k: float) -> void: add_shake(k * 0.6))
	Bus.piece_impact.connect(func(_p: int, _at: Vector3, k: float) -> void: add_shake(k))
	Bus.car_hit.connect(func(_c: Car, _at: Vector3, k: float) -> void: add_shake(k * 0.18))


func add_shake(k: float) -> void:
	_shake = minf(_shake + k * 0.5, 1.0)


func snap() -> void:
	_ready_to_follow = false


func live() -> Array[Car]:
	return cars.filter(func(c: Car) -> bool: return not c.out)


func _process(dt: float) -> void:
	if map == null or cars.is_empty():
		return
	var pack := live()
	if pack.is_empty():
		return
	_time += dt
	var line := map.routes.main
	var lead := -INF
	var tail := INF
	var mean := 0.0
	var pace := 0.0
	for c in pack:
		lead = maxf(lead, c.race_s)
		tail = minf(tail, c.race_s)
		mean += c.race_s / pack.size()
		pace += c.linear_velocity.dot(c.spot.tangent) / pack.size()
	var want_s := lerpf((lead + tail) * 0.5, mean, 0.5)
	if not _ready_to_follow:
		_s = want_s
		_s_speed = 0.0
		_dist = map.camera_near + 6.0
		_heading = _want_heading(line, map.start_s + want_s)
		_side = Vector3.ZERO
	# Critically damped spring that also matches the pack's pace, so it never trails.
	var w := 5.0
	var acc := (want_s - _s) * w * w + (pace - _s_speed) * 2.0 * w
	_s_speed += acc * dt
	_s += _s_speed * dt
	_heading = _heading.slerp(_want_heading(line, map.start_s + _s), 1.0 - exp(-dt * 3.2)).normalized()

	# Cars on a branch pull the view sideways off the main line.
	var centre := Vector3.ZERO
	for c in pack:
		centre += c.get_global_transform_interpolated().origin / pack.size()
	var at := map.start_s + _s
	var focus := line.point(at)
	var off := centre - focus
	off -= _heading * off.dot(_heading)
	_side = _side.lerp(off * 0.8, 1.0 - exp(-dt * 3.0))
	focus += _side

	var need := _needed_distance(pack, focus)
	var rate := 6.0 if need > _dist else 0.9
	_dist = lerpf(_dist, need, 1.0 - exp(-dt * rate))
	if not _ready_to_follow:
		_dist = need
		_ready_to_follow = true
	global_transform = _pose_for(focus, _dist)
	_apply_shake(dt)
	_fade_blockers(pack, dt)


func _want_heading(line: TrackLine, s: float) -> Vector3:
	# Look ahead of the pack so the view is already turning when the bend arrives.
	var t := line.smooth_tangent(s + 9.0, 15.0)
	t.y *= 0.5
	return t.normalized()


func _pose_for(focus: Vector3, dist: float) -> Transform3D:
	var spread := clampf(inverse_lerp(map.camera_near, map.camera_far, dist), 0.0, 1.0)
	var pitch := deg_to_rad(lerpf(map.camera_pitch, map.camera_pitch + 11.0, spread))
	var flat := Vector3(_heading.x, 0.0, _heading.z).normalized()
	var look := (flat * cos(pitch) + Vector3.DOWN * sin(pitch)).normalized()
	# Aim ahead of the pack: more road in front than behind.
	var aim := focus + flat * dist * 0.16 + Vector3.UP * 0.8
	return Transform3D(Basis.looking_at(look), aim - look * dist)


func _needed_distance(pack: Array[Car], focus: Vector3) -> float:
	var lo := map.camera_near
	var hi := map.camera_far
	if _fits(pack, focus, lo):
		return lo
	for i in 7:
		var mid := (lo + hi) * 0.5
		if _fits(pack, focus, mid):
			hi = mid
		else:
			lo = mid
	return hi


func _fits(pack: Array[Car], focus: Vector3, dist: float) -> bool:
	var inv := _pose_for(focus, dist).affine_inverse()
	var ty := tan(deg_to_rad(fov) * 0.5)
	var size := get_viewport().get_visible_rect().size
	var tx := ty * size.x / maxf(size.y, 1.0)
	for c in pack:
		var p := inv * (c.get_global_transform_interpolated().origin + Vector3.UP * 0.8)
		if p.z > -2.0:
			return false
		var x := p.x / (-p.z * tx)
		var y := p.y / (-p.z * ty)
		if absf(x) > FRAME_X or y > FRAME_TOP or y < -FRAME_BOTTOM:
			return false
	return true


func _apply_shake(dt: float) -> void:
	_shake = maxf(_shake - dt * 1.7, 0.0)
	var k := _shake * _shake * shake_scale * float(Saves.setting("shake"))
	h_offset = sin(_time * 47.0) * k * 0.5
	v_offset = sin(_time * 39.0 + 1.3) * k * 0.5


## Anything standing between the lens and a car turns glassy instead of hiding it.
func _fade_blockers(pack: Array[Car], dt: float) -> void:
	var space := get_world_3d().direct_space_state
	var blocking := {}
	for c in pack:
		var to := c.get_global_transform_interpolated().origin + Vector3.UP * 0.9
		var skip: Array[RID] = []
		for i in 3:
			var q := PhysicsRayQueryParameters3D.create(global_position, to, Car.LAYER_SCENERY, skip)
			var hit := space.intersect_ray(q)
			if hit.is_empty():
				break
			skip.append(hit.rid)
			var node: Node = hit.collider
			if node.has_meta(&"fade"):
				blocking[node.get_meta(&"fade")] = true
	for path: Variant in blocking:
		if not _faded.has(path):
			_faded[path] = 0.0
	for target: Variant in _faded.keys():
		if not is_instance_valid(target):
			_faded.erase(target)
			continue
		var goal := 0.75 if blocking.has(target) else 0.0
		_faded[target] = move_toward(_faded[target], goal, dt * 4.0)
		_set_fade(target, _faded[target])
		if _faded[target] == 0.0 and goal == 0.0:
			_faded.erase(target)


func _set_fade(node: Node, amount: float) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).transparency = amount
	for child in node.get_children():
		_set_fade(child, amount)
