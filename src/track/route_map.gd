class_name RouteMap
extends RefCounted
## Everything drivable on a map, for any combination of fallen pieces.
##
## `mask` has bit i set once piece i (A=0, B=1, C=2) is down. The main line is always
## the progress ruler: branches map their own length onto it, so red line, camera,
## ranking and bots share a single number.


class Branch:
	extends RefCounted
	var id: StringName
	var line: TrackLine
	var half_width := 3.0
	## Main-line distance where it leaves and rejoins.
	var s_from := 0.0
	var s_to := 0.0
	## Open only if all these pieces are down / still up.
	var needs_down := 0
	var needs_up := 0
	## Bot hints: speed limit, how tempting it is (1 = same as main), buggy bonus.
	var speed := 99.0
	var appeal := 1.0

	func is_open(mask: int) -> bool:
		return (mask & needs_down) == needs_down and (mask & needs_up) == 0


## A stretch of the main line that changes when pieces fall: a gap to aim for, a ramp to
## hit fast, a crater to squeeze past.
class Stretch:
	extends RefCounted
	var s_from := 0.0
	var s_to := 0.0
	var lat_min := -INF
	var lat_max := INF
	var needs_down := 0
	var needs_up := 0
	## Bots never enter faster than speed_max nor slower than speed_min (jumps).
	var speed_max := 99.0
	var speed_min := 0.0
	## True where the main line cannot be driven at all and only a branch leads on.
	var closed := false

	func is_active(mask: int) -> bool:
		return (mask & needs_down) == needs_down and (mask & needs_up) == 0


## Where a car is, in race terms.
class Spot:
	extends RefCounted
	var s := 0.0
	var lateral := 0.0
	## Index into branches, or -1 on the main line.
	var branch := -1
	## Metres outside the drivable width; 0 on the road.
	var off_road := 0.0
	var tangent := Vector3.FORWARD


var main: TrackLine
var half_width := 6.5
## Share of its usual grip a car has on this road: less than 1 on snow. Bots slow down for it.
var grip := 1.0
var branches: Array[Branch] = []
var stretches: Array[Stretch] = []


func _init(line: TrackLine, half_w: float) -> void:
	main = line
	half_width = half_w


func add_branch(
	id: StringName, points: PackedVector3Array, half_w: float, needs_down: int, needs_up := 0
) -> Branch:
	var b := Branch.new()
	b.id = id
	b.line = TrackLine.new(points, false, 2)
	b.half_width = half_w
	b.needs_down = needs_down
	b.needs_up = needs_up
	b.s_from = main.project(points[0]).x
	b.s_to = main.project(points[points.size() - 1]).x
	branches.append(b)
	return b


func add_stretch(s_from: float, s_to: float, needs_down: int, needs_up := 0) -> Stretch:
	var st := Stretch.new()
	st.s_from = main.wrap_s(s_from)
	st.s_to = main.wrap_s(s_to)
	st.needs_down = needs_down
	st.needs_up = needs_up
	stretches.append(st)
	return st


func locate(pos: Vector3, hint_s: float, mask: int) -> Spot:
	var spot := Spot.new()
	var on_main := main.project(pos, hint_s)
	spot.s = on_main.x
	spot.lateral = on_main.y
	spot.off_road = maxf(absf(on_main.y) - half_width, 0.0)
	spot.tangent = main.tangent(spot.s)
	if spot.off_road <= 0.0:
		return spot
	for i in branches.size():
		var b := branches[i]
		if not b.is_open(mask):
			continue
		var p := b.line.project(pos)
		var off := maxf(absf(p.y) - b.half_width, 0.0)
		if b.line.point(p.x).distance_to(pos) > b.half_width + spot.off_road + 4.0:
			continue
		if off < spot.off_road:
			spot.off_road = off
			spot.branch = i
			spot.lateral = p.y
			spot.tangent = b.line.tangent(p.x)
			spot.s = main_s(b, p.x)
	return spot


## Main-line distance matching a distance along a branch.
func main_s(b: Branch, branch_s: float) -> float:
	var span := fposmod(b.s_to - b.s_from, main.length)
	return main.wrap_s(b.s_from + span * branch_s / b.line.length)


func branch_s(b: Branch, s: float) -> float:
	var span := fposmod(b.s_to - b.s_from, main.length)
	var along := fposmod(s - b.s_from, main.length)
	return clampf(along / span, 0.0, 1.0) * b.line.length


func in_range(s: float, s_from: float, s_to: float) -> bool:
	return fposmod(s - s_from, main.length) <= fposmod(s_to - s_from, main.length)


## Allowed lateral range at s, as Vector2(min, max), already inset by `margin`.
func lane(s: float, mask: int, margin := 1.2) -> Vector2:
	var lo := -half_width
	var hi := half_width
	for st in stretches:
		if st.is_active(mask) and in_range(s, st.s_from, st.s_to):
			lo = maxf(lo, st.lat_min)
			hi = minf(hi, st.lat_max)
	lo += margin
	hi -= margin
	if lo > hi:
		lo = (lo + hi) * 0.5
		hi = lo
	return Vector2(lo, hi)


func speed_range(s: float, mask: int) -> Vector2:
	var r := Vector2(0.0, 99.0)
	for st in stretches:
		if st.is_active(mask) and in_range(s, st.s_from, st.s_to):
			r.x = maxf(r.x, st.speed_min)
			r.y = minf(r.y, st.speed_max)
	return r


func main_closed_at(s: float, mask: int) -> bool:
	for st in stretches:
		if st.closed and st.is_active(mask) and in_range(s, st.s_from, st.s_to):
			return true
	return false


## Static check used by tests: every closed stretch is bypassed by an open branch and
## the rest of the main line leaves room for a car.
func problems(mask: int, car_width := 2.2) -> PackedStringArray:
	var out := PackedStringArray()
	var s := 0.0
	while s < main.length:
		if main_closed_at(s, mask):
			var ok := branches.any(
				func(b: Branch) -> bool: return b.is_open(mask) and in_range(s, b.s_from, b.s_to)
			)
			if not ok:
				out.append("no way past s=%.0f with mask %d" % [s, mask])
		else:
			var l := lane(s, mask, 0.0)
			if l.y - l.x < car_width:
				out.append("only %.1f m wide at s=%.0f with mask %d" % [l.y - l.x, s, mask])
		s += 2.0
	return out
