class_name Spillway
extends GameMap
## Spillway: over the crest of a dam, down the valley side, past its outflow and back up.
##
## The lap runs clockwise from above, so the lake is on the left along the crest and the
## valley on the right. The low road and the ground beside it are kept apart from the rest,
## because the flood takes them.

const SCALE := 1.75
const HALF_ROAD := 5.6
## The same numbers as in tools/blender/dam_line.py.
const TOP := 12.0
const FLOOD := -0.45
const RIVER := -2.6
const LAKE := 10.4
## Distances along the lap: the bay that bursts with the crest that settles after it, the
## low road that is washed away, and the part of the lap that lies on the dam.
const MID := 56.0
const BAY := Vector2(47.0, 71.0)
const WASHED := Vector2(219.8, 293.2)
const CREST := Vector2(398.0, 115.0)

var gate: DamGate
var pylon: PowerPylon
var hall: TurbineHall


static func height(p: Vector3) -> float:
	if absf(p.x) < 45.0:
		return TOP if p.z < 0.0 else 0.0
	return TOP * (1.0 - smoothstep(22.0, 162.0, rad_to_deg(atan2(absf(p.x) - 45.0, 5.0 - p.z))))


func build() -> void:
	title = "Spillway"
	var line := TrackLine.from_plan(GameMap.plan(id), SCALE, height)
	routes = RouteMap.new(line, HALF_ROAD)
	start_s = 94.0
	line_pace = 17.5
	lost_beyond = 9.0
	kill_y = -3.9
	camera_near = 18.0
	gate = DamGate.new()
	add_child(gate)
	pylon = PowerPylon.new()
	add_child(pylon)
	hall = TurbineHall.new()
	add_child(hall)
	_build_ground()
	_build_road()
	gate.setup(self)
	pylon.setup(self)
	hall.setup(self)
	pieces = [gate, pylon, hall]
	for spot: float in [24.0, 180.0, 212.0, 310.0]:
		for lateral: float in [-3.4, 0.0, 3.4]:
			pickups.append(Vector2(spot, lateral))
	_add_drops()
	var dressing := SpillwayDressing.new()
	add_child(dressing)
	dressing.build(self)
	for p in pieces:
		p.reset_piece()


func _build_ground() -> void:
	var grass := DamKit.meadow()
	var parts := TownKit.parts(DamKit.MODELS % "terrain")
	for part: String in ["land", "meadow", "bank"]:
		var mesh: Mesh = parts[part]["mesh"]
		var node := TownKit.place(self, mesh, Transform3D.IDENTITY, grass)
		var body := TownKit.body(self, Car.LAYER_GROUND)
		body.set_meta(&"rough", true)
		TownKit.add_shape(body, TownKit.trimesh(mesh))
		if part != "land":
			gate.washes_away(body, node if part == "bank" else null)


func _build_road() -> void:
	var line := routes.main
	var lap := line.length
	var tar := DamKit.asphalt(lap)
	var crown := PackedVector2Array(DamKit.CROWN)
	for run: Vector2 in [Vector2(BAY.y, WASHED.x), Vector2(WASHED.y, lap + BAY.x)]:
		RoadBuilder.add(self, RoadBuilder.sweep(line, crown, run.x, run.y, 1.5, run.x), tar)
	var low := RoadBuilder.sweep(line, crown, WASHED.x, WASHED.y, 1.5, WASHED.x)
	_lost_with_the_low_road(low, tar)
	var kerb := MatLib.get_material(&"kerb")
	var grass := DamKit.meadow()
	for side: float in [-1.0, 1.0]:
		var stone := _profile([Vector2(5.6, 0), Vector2(5.68, 0.1), Vector2(5.95, 0.1), Vector2(6.0, -0.06)], side)
		for run: Vector2 in [Vector2(BAY.y, CREST.y), Vector2(CREST.x, lap + BAY.x)]:
			RoadBuilder.add(self, RoadBuilder.sweep(line, stone, run.x, run.y, 1.5, run.x), kerb)
		# Gravel from the tar down to the grass.
		var verge := _profile([Vector2(5.55, -0.01), Vector2(6.5, -0.07), Vector2(8.4, -0.34)], side)
		for run: Vector2 in [Vector2(CREST.y, WASHED.x), Vector2(WASHED.y, CREST.x)]:
			var strip := RoadBuilder.add(self, RoadBuilder.sweep(line, verge, run.x, run.y, 1.5, run.x), grass)
			strip.get_child(0).set_meta(&"rough", true)
		_lost_with_the_low_road(RoadBuilder.sweep(line, verge, WASHED.x, WASHED.y, 1.5, WASHED.x), grass)
	# The dam's deck either side of the bay.
	var deck := TownKit.body(self, Car.LAYER_GROUND)
	for x: Vector2 in [Vector2(-61, -DamGate.HALF_BAY), Vector2(DamGate.SETTLED, 61)]:
		TownKit.add_shape(
			deck,
			TownKit.box(Vector3(x.y - x.x, 2.0, 16.8)),
			Transform3D(Basis(), Vector3((x.x + x.y) * 0.5, TOP - 1.04, DamGate.AXIS))
		)


func _profile(points: Array[Vector2], side: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in points:
		out.append(Vector2(p.x * side, p.y))
	if side < 0.0:
		out.reverse()
	return out


func _lost_with_the_low_road(mesh: ArrayMesh, material: Material) -> void:
	var node := TownKit.place(self, mesh, Transform3D.IDENTITY, material)
	var body := TownKit.body(self, Car.LAYER_GROUND)
	TownKit.add_shape(body, TownKit.trimesh(mesh))
	gate.washes_away(body, node)


func _add_drops() -> void:
	var models := DamKit.MODELS % "drops"
	# Signs and drums need level road: the crest, and what the flood leaves of the low road.
	# [node, label, distance, side of the road, lane it ends in]
	for d: Array in [
		["sign_volts", "High voltage sign", 304.0, 1.0, 2.4],
		["sign_deep", "Deep water sign", 34.0, 1.0, 2.6],
		["sign_flood", "Flood sign", 212.0, -1.0, -2.6]
	]:
		var board := ShopSign.new()
		board.model = models
		_stand(board, d[2])
		board.setup(self, d[0], d[1], d[2], d[3], d[4])
		small_drops.append(board)
	for d: Array in [
		["Blue drum, end of the dam", 108.0, 1.0, 3.0],
		["Blue drum, before the bridge", 209.0, 1.0, 2.8],
		["Blue drum, start of the climb", 300.0, -1.0, -2.8]
	]:
		var drum := OilDrum.new()
		drum.model = models
		_stand(drum, d[1])
		drum.setup(self, d[0], d[1], d[2], d[3])
		small_drops.append(drum)


## Drops are built for a road at height 0; on the crest they are lifted whole.
func _stand(drop: SmallDrop, s: float) -> void:
	add_child(drop)
	drop.position.y = roundf(routes.main.point(s).y)
