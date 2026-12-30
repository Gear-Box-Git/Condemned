class_name ChaseCamera
extends Camera3D
## One camera for everyone: behind and above the pack, looking along the track.
## It rides the smoothed main line, never the cars' own headings, so it cannot swing
## side-on; it only pulls back until every live car fits.

const FRAME_X := 0.84
const FRAME_TOP := 0.72
const FRAME_BOTTOM := 0.88
## Degrees the view tips down as the pack spreads from closest to furthest.
const PITCH_RISE := 13.0
## Seconds ahead in which something about to hide a car starts to fade.
const FORESIGHT := 0.25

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
var _slide := Vector3.ZERO
var _ready_to_follow := false
var _faded := {}
var _drop_boxes := {}
var _was_at := Vector3.ZERO
var _can_fade := RenderingServer.get_current_rendering_method() != "gl_compatibility"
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
		_slide = Vector3.ZERO
	# Critically damped spring that also matches the pack's pace, so it never trails.
	var w := 5.0
	var acc := (want_s - _s) * w * w + (pace - _s_speed) * 2.0 * w
	_s_speed += acc * dt
	_s += _s_speed * dt
	_heading = _heading.slerp(_want_heading(line, map.start_s + _s), 1.0 - exp(-dt * 3.2)).normalized()

	# Cars on a branch pull the view off the main line, one on its own as much as three.
	var focus := line.point(map.start_s + _s)
	var right := _heading.cross(Vector3.UP).normalized()
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for c in pack:
		var from := c.get_global_transform_interpolated().origin - focus
		var seen := Vector3(from.dot(right), from.y, from.dot(_heading))
		lo = lo.min(seen)
		hi = hi.max(seen)
	var mid := (lo + hi) * 0.5
	var off := right * mid.x + Vector3.UP * mid.y + _heading * mid.z
	_side = _side.lerp(off * 0.8, 1.0 - exp(-dt * 3.0))
	focus += _side

	var need := _needed_distance(pack, focus)
	var rate := 6.0 if need > _dist else 0.9
	_dist = lerpf(_dist, need, 1.0 - exp(-dt * rate))
	if not _ready_to_follow:
		_dist = need
	var slide := _slide_for(pack, focus)
	_slide = _slide.lerp(slide, 1.0 - exp(-dt * 9.0)) if _ready_to_follow else slide
	_ready_to_follow = true
	global_transform = _pose_for(focus + _slide, _dist)
	_apply_shake(dt)
	_fade_blockers(pack, dt)


func _want_heading(line: TrackLine, s: float) -> Vector3:
	# Look ahead of the pack so the view is already turning when the bend arrives.
	var t := line.smooth_tangent(s + 9.0, 15.0)
	t.y *= 0.5
	return t.normalized()


func _pose_for(focus: Vector3, dist: float) -> Transform3D:
	var spread := clampf(inverse_lerp(map.camera_near, map.camera_far, dist), 0.0, 1.0)
	var pitch := deg_to_rad(lerpf(map.camera_pitch, map.camera_pitch + PITCH_RISE, spread))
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


## How far to move over when pulling back is not enough, or not done yet: whatever hangs out
## on one side is made up for by the room left on the other.
func _slide_for(pack: Array[Car], focus: Vector3) -> Vector3:
	var out := Vector3.ZERO
	var flat := Vector3(_heading.x, 0.0, _heading.z).normalized()
	var right := flat.cross(Vector3.UP)
	for i in 4:
		var box := _frame(pack, focus + out, _dist)
		if not box.is_finite():
			return out - flat * 6.0
		var over_x := _balance(box.position.x, box.end.x, -FRAME_X, FRAME_X)
		var over_y := _balance(box.position.y, box.end.y, -FRAME_BOTTOM, FRAME_TOP)
		if absf(over_x) + absf(over_y) < 0.01:
			break
		var half := _dist * tan(deg_to_rad(fov) * 0.5)
		# The ground is seen at a slant, so up the picture is a longer way.
		var slant := maxf(-_pose_for(focus, _dist).basis.z.dot(Vector3.DOWN), 0.4)
		out += right * over_x * half * 1.7 * 0.8 + flat * over_y * half / slant * 0.8
	return out


## Which way to move so that lo..hi sits between the limits, or evenly past both.
static func _balance(lo: float, hi: float, low: float, high: float) -> float:
	var under := low - lo
	var over := hi - high
	if under <= 0.0 and over <= 0.0:
		return 0.0
	if under > 0.0 and over > 0.0:
		return (over - under) * 0.5
	return minf(over, (over - under) * 0.5) if over > 0.0 else -minf(under, (under - over) * 0.5)


func _fits(pack: Array[Car], focus: Vector3, dist: float) -> bool:
	var box := _frame(pack, focus, dist)
	return (
		box.is_finite() and box.position.x >= -FRAME_X and box.end.x <= FRAME_X
		and box.position.y >= -FRAME_BOTTOM and box.end.y <= FRAME_TOP
	)


## The part of the picture the pack takes up, from -1 to 1 both ways with up positive.
## Not finite if a car is behind the lens.
func _frame(pack: Array[Car], focus: Vector3, dist: float) -> Rect2:
	var inv := _pose_for(focus, dist).affine_inverse()
	var ty := tan(deg_to_rad(fov) * 0.5)
	var size := get_viewport().get_visible_rect().size
	var tx := ty * size.x / maxf(size.y, 1.0)
	var lo := Vector2(INF, INF)
	var hi := -lo
	for c in pack:
		var middle := c.get_global_transform_interpolated().origin
		# Nose and tail, whichever way the car faces.
		for reach: float in [-c.spec.half.z, c.spec.half.z]:
			var p := inv * (middle + _heading * reach + Vector3.UP * 0.5)
			if p.z > -2.0:
				return Rect2(Vector2(-INF, -INF), Vector2(INF, INF))
			var at := Vector2(p.x / (-p.z * tx), p.y / (-p.z * ty))
			lo = lo.min(at)
			hi = hi.max(at)
	return Rect2(lo, hi - lo)


func _apply_shake(dt: float) -> void:
	_shake = maxf(_shake - dt * 1.7, 0.0)
	var k := _shake * _shake * shake_scale * float(Saves.setting("shake"))
	h_offset = sin(_time * 47.0) * k * 0.5
	v_offset = sin(_time * 39.0 + 1.3) * k * 0.5


## Anything standing between the lens and a car turns glassy instead of hiding it.
func _fade_blockers(pack: Array[Car], dt: float) -> void:
	var space := get_world_3d().direct_space_state
	var blocking := {}
	var drift := (global_position - _was_at) / maxf(dt, 0.001)
	if drift.length() > 60.0:
		drift = Vector3.ZERO
	_was_at = global_position
	for n in pack.size() * 2:
		var c := pack[n / 2]
		# Now, and a moment on, so that it has cleared before it gets in the way.
		var soon := FORESIGHT * (n % 2)
		var from := global_position + drift * soon
		var to := c.get_global_transform_interpolated().origin + c.linear_velocity * soon + Vector3.UP * 0.9
		var skip: Array[RID] = []
		for i in 3:
			var q := PhysicsRayQueryParameters3D.create(from, to, Car.LAYER_SCENERY, skip)
			var hit := space.intersect_ray(q)
			if hit.is_empty():
				break
			skip.append(hit.rid)
			var node: Node = hit.collider
			if node.has_meta(&"fade"):
				blocking[node.get_meta(&"fade")] = true
	_find_signs(pack, blocking)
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


## Signs and barrels waiting to be dropped have no body for a ray to find, only a picture.
func _find_signs(pack: Array[Car], blocking: Dictionary) -> void:
	for drop in map.small_drops:
		if not _drop_boxes.has(drop):
			_drop_boxes[drop] = _box_of(drop, Transform3D.IDENTITY)
		var box: AABB = _drop_boxes[drop]
		if drop.used or not box.has_volume():
			continue
		var inside := drop.global_transform.affine_inverse()
		for c in pack:
			var to := c.get_global_transform_interpolated().origin + Vector3.UP * 0.6
			if box.intersects_segment(inside * global_position, inside * to):
				blocking[drop] = true
				break


static func _box_of(node: Node3D, at: Transform3D) -> AABB:
	var box := AABB()
	if node is GeometryInstance3D:
		box = at * (node as GeometryInstance3D).get_aabb()
	for child in node.get_children():
		if child is Node3D:
			var more := _box_of(child, at * (child as Node3D).transform)
			if more.has_volume():
				box = box.merge(more) if box.has_volume() else more
	return box


func _set_fade(node: Node, amount: float) -> void:
	if node is GeometryInstance3D:
		var art := node as GeometryInstance3D
		if _can_fade:
			art.transparency = amount
		else:
			# The fallback renderer for old graphics cards cannot fade: leave only the shadow.
			if not art.has_meta(&"shadow"):
				art.set_meta(&"shadow", art.cast_shadow)
			var gone := amount > 0.35
			art.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if gone else art.get_meta(&"shadow")
	for child in node.get_children():
		_set_fade(child, amount)
