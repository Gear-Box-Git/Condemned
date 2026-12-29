class_name LastRide
extends GameMap
## Last Ride: a closing-down funfair at dusk, on a figure of eight with a level crossing.
##
## From the crossing the road runs round the right loop anticlockwise as seen from above,
## back through the crossing, then round the left one. The big wheel (A) stands in the left
## loop, the carousel (C) in the right, the coaster (B) along the north side.

const SCALE := 1.9
const HALF_ROAD := 5.6
## Crowd barriers stand this far from the centre line.
const EDGE := 11.4
const CROWN: Array[Vector2] = [
	Vector2(-5.6, 0), Vector2(-2.8, 0.05), Vector2(0, 0.07), Vector2(2.8, 0.05), Vector2(5.6, 0)
]

var wheel: BigWheel
var coaster: Coaster
var carousel: Carousel
## Distance at which the road meets itself: the first pass is 0, the second is this.
var second_pass := 0.0


func build() -> void:
	title = "Last Ride"
	var line := TrackLine.from_plan(GameMap.plan(id), SCALE)
	routes = RouteMap.new(line, HALF_ROAD)
	second_pass = line.project(Vector3.ZERO, line.length * 0.5).x
	start_s = line.project(Vector3(-42, 0, -26)).x
	line_pace = 18.0
	lost_beyond = 9.0
	camera_near = 18.0
	_build_ground()
	wheel = BigWheel.new()
	add_child(wheel)
	wheel.setup(self)
	coaster = Coaster.new()
	add_child(coaster)
	coaster.setup(self)
	carousel = Carousel.new()
	add_child(carousel)
	carousel.setup(self)
	pieces = [wheel, coaster, carousel]
	for spot: float in [24.0, 122.0, 262.0, 336.0]:
		for lateral: float in [-3.4, 0.0, 3.4]:
			pickups.append(Vector2(line.wrap_s(spot), lateral))
	_add_drops()
	var dressing := FairDressing.new()
	add_child(dressing)
	dressing.build(self)
	for p in pieces:
		p.reset_piece()


## Which side of the road the infield is on at s: -1 round the right loop, 1 round the left.
func infield(s: float) -> float:
	return -1.0 if routes.main.wrap_s(s) < second_pass else 1.0


## Metres from the other pass of the road, near the crossing; large anywhere else.
func off_other_road(p: Vector3, s: float) -> float:
	var line := routes.main
	var near_first := absf(line.delta(s, 0.0)) < 40.0
	if not near_first and absf(line.delta(s, second_pass)) > 40.0:
		return INF
	var other := second_pass if near_first else 0.0
	return absf(line.project(p, other, 40.0).y)


## Parts of the lap where a strip at `lateral` is at least `clear` metres off the crossing
## road, as [from, to] pairs in order.
func open_runs(lateral: float, clear: float) -> Array[Vector2]:
	var line := routes.main
	var out: Array[Vector2] = []
	var from := -1.0
	var s := 0.0
	while s < line.length:
		var ok := off_other_road(line.point(s, lateral), s) >= clear
		if ok and from < 0.0:
			from = s
		elif not ok and from >= 0.0:
			out.append(Vector2(from, s))
			from = -1.0
		s += 0.1
	if from >= 0.0:
		out.append(Vector2(from, line.length))
	return out


func _build_ground() -> void:
	var line := routes.main
	var asphalt := MatLib.get_material(&"asphalt")
	(asphalt as ShaderMaterial).set_shader_parameter(&"lap", line.length)
	RoadBuilder.add(self, RoadBuilder.sweep(line, PackedVector2Array(CROWN)), asphalt)
	for side: float in [-1.0, 1.0]:
		var edge := PackedVector2Array(
			[
				Vector2(5.6 * side, 0.0),
				Vector2(5.7 * side, 0.09),
				Vector2(5.95 * side, 0.1),
				Vector2(6.05 * side, 0.06),
				Vector2(6.1 * side, -0.1)
			]
		)
		if side < 0.0:
			edge.reverse()
		for run in open_runs(5.7 * side, 5.62):
			var kerb := RoadBuilder.sweep(line, edge, run.x, run.y, 1.0, run.x)
			RoadBuilder.add(self, kerb, MatLib.get_material(&"kerb"))
	var body := TownKit.body(self, Car.LAYER_GROUND)
	body.set_meta(&"rough", true)
	TownKit.add_shape(body, TownKit.box(Vector3(700, 2, 700)), Transform3D(Basis(), Vector3.DOWN * 1.03))
	var plane := PlaneMesh.new()
	plane.size = Vector2(700, 700)
	TownKit.place(self, plane, Transform3D(Basis(), Vector3.DOWN * 0.03), MatLib.get_material(&"dirt"))


func _add_drops() -> void:
	var models := "res://maps/last_ride/models/drops.glb"
	# [node, label, distance, side of the road, lane it ends in]
	for d: Array in [
		["sign_star", "Star sign", 34.0, 1.0, 2.6],
		["sign_horse", "Carousel sign", 132.0, 1.0, 2.4],
		["sign_cone", "Ices sign", 286.0, -1.0, -2.6]
	]:
		var board := ShopSign.new()
		board.model = models
		add_child(board)
		board.setup(self, d[0], d[1], d[2], d[3], d[4])
		small_drops.append(board)
	for d: Array in [
		["Sweet barrel, right loop", 104.0, 1.0, 3.0],
		["Sweet barrel, back straight", 148.0, -1.0, -3.2],
		["Sweet barrel, left loop", 312.0, -1.0, -3.0]
	]:
		var drum := OilDrum.new()
		drum.model = models
		add_child(drum)
		drum.setup(self, d[0], d[1], d[2], d[3])
		small_drops.append(drum)
