class_name TrackLine
extends RefCounted
## A smooth line through points, resampled evenly. `s` is metres along it, `lateral` is
## metres to the right of travel.

const STEP := 1.0

var closed := true
var length := 0.0
var pts := PackedVector3Array()
var tans := PackedVector3Array()
## Goes up whenever the line moves, so places worked out before can be told from new ones.
var revision := 0
var _step := STEP


static func from_plan(plan: Array, plan_scale: float, heights := Callable()) -> TrackLine:
	var raw := PackedVector3Array()
	for p: Array in plan:
		var v := Vector3(p[0] * plan_scale, 0.0, p[1] * plan_scale)
		if heights.is_valid():
			v.y = heights.call(v)
		raw.append(v)
	# Enough smoothing to take the kinks out of a hand-drawn plan, not its shape.
	return TrackLine.new(raw, true, 24)


func _init(raw: PackedVector3Array, is_closed: bool, smooth_passes := 3) -> void:
	closed = is_closed
	var dense := _catmull(raw)
	_resample(dense)
	for i in smooth_passes:
		_smooth()
	_resample(pts.duplicate())
	_build_tangents()


func _catmull(raw: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	var n := raw.size()
	var spans := n if closed else n - 1
	for i in spans:
		var a := raw[posmod(i - 1, n)] if closed else raw[maxi(i - 1, 0)]
		var d := raw[(i + 2) % n] if closed else raw[mini(i + 2, n - 1)]
		var b := raw[i]
		var c := raw[(i + 1) % n]
		for k in 16:
			out.append(b.cubic_interpolate(c, a, d, k / 16.0))
	if not closed:
		out.append(raw[n - 1])
	return out


func _resample(src: PackedVector3Array) -> void:
	var n := src.size()
	var spans := n if closed else n - 1
	var total := 0.0
	for i in spans:
		total += src[i].distance_to(src[(i + 1) % n])
	var count := maxi(int(round(total / STEP)), 4)
	_step = total / count
	length = total
	pts = PackedVector3Array()
	var walked := 0.0
	var want := 0.0
	for i in spans:
		var a := src[i]
		var b := src[(i + 1) % n]
		var seg := a.distance_to(b)
		while want <= walked + seg and pts.size() < count and seg > 0.0:
			pts.append(a.lerp(b, (want - walked) / seg))
			want += _step
		walked += seg
	if not closed:
		pts.append(src[n - 1])


func _smooth() -> void:
	var n := pts.size()
	var src := pts.duplicate()
	for i in n:
		if closed or (i > 0 and i < n - 1):
			pts[i] = (src[posmod(i - 1, n)] + src[i] * 2.0 + src[(i + 1) % n]) * 0.25


func _build_tangents() -> void:
	var n := pts.size()
	tans.resize(n)
	for i in n:
		var a := pts[posmod(i - 1, n)] if closed else pts[maxi(i - 1, 0)]
		var b := pts[(i + 1) % n] if closed else pts[mini(i + 1, n - 1)]
		tans[i] = (b - a).normalized()


## Let the line follow ground that has sunk. `height` takes a point and gives its new y.
## Distances stay as they were measured on the first day, so progress never jumps.
func follow(height: Callable) -> void:
	for i in pts.size():
		pts[i].y = height.call(pts[i])
	_build_tangents()
	revision += 1


func wrap_s(s: float) -> float:
	return fposmod(s, length) if closed else clampf(s, 0.0, length)


## Shortest signed distance along the line from a to b.
func delta(a: float, b: float) -> float:
	if not closed:
		return b - a
	return fposmod(b - a + length * 0.5, length) - length * 0.5


func _lookup(arr: PackedVector3Array, s: float) -> Vector3:
	var f := wrap_s(s) / _step
	var i := int(f)
	var n := arr.size()
	if closed:
		return arr[i % n].lerp(arr[(i + 1) % n], f - i)
	return arr[mini(i, n - 1)].lerp(arr[mini(i + 1, n - 1)], f - i)


func point(s: float, lateral := 0.0) -> Vector3:
	var p := _lookup(pts, s)
	return p if lateral == 0.0 else p + right(s) * lateral


func tangent(s: float) -> Vector3:
	return _lookup(tans, s).normalized()


func right(s: float) -> Vector3:
	return tangent(s).cross(Vector3.UP).normalized()


## Heading averaged over a window; the camera uses this to stay calm.
func smooth_tangent(s: float, window: float) -> Vector3:
	var sum := Vector3.ZERO
	for i in 7:
		sum += tangent(s + window * (i / 3.0 - 1.0))
	return sum.normalized()


## Signed turn rate in 1/m, positive to the right.
func curvature(s: float, span := 6.0) -> float:
	var a := tangent(s - span * 0.5)
	var b := tangent(s + span * 0.5)
	return -a.signed_angle_to(b, Vector3.UP) / span


## Nearest place on the line, as Vector2(s, lateral). Pass a hint to search only nearby,
## which also keeps crossings (figure of eight) from swapping strands.
func project(pos: Vector3, hint_s := -1.0, window := 25.0) -> Vector2:
	var n := pts.size()
	var best := -1
	var best_d := INF
	if hint_s < 0.0:
		for i in n:
			var d := _flat_d2(pts[i], pos)
			if d < best_d:
				best_d = d
				best = i
	else:
		var mid := int(wrap_s(hint_s) / _step)
		var reach := int(window / _step)
		for k in range(-reach, reach + 1):
			var i := posmod(mid + k, n) if closed else clampi(mid + k, 0, n - 1)
			var d := _flat_d2(pts[i], pos)
			if d < best_d:
				best_d = d
				best = i
	var rel := pos - pts[best]
	var along := clampf(rel.dot(tans[best]), -_step, _step)
	var s := wrap_s(best * _step + along)
	return Vector2(s, (pos - point(s)).dot(right(s)))


static func _flat_d2(a: Vector3, b: Vector3) -> float:
	# Height counts a little, so stacked roads stay apart.
	var d := a - b
	return d.x * d.x + d.z * d.z + d.y * d.y * 4.0
