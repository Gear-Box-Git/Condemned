class_name BlastPit
extends GameMap
## Blast Pit: a sandstone quarry with one high road and one low one.
##
## The lap runs clockwise from above: along the ledge under the rock face (A), down round
## the right bend, under the conveyor (B), through the kink past the dump truck (C), then up
## the steep climb. The infield is always on the right.

const SCALE := 2.1
## The road is drawn and driven this wide each side; dirt fades out beyond it.
const HALF_ROAD := 6.0
const TOP := 10.0
const MODELS := "res://maps/blast_pit/models/%s.glb"
const PROFILE: Array[Vector2] = [
	Vector2(-7.4, -0.03),
	Vector2(-6.6, 0.0),
	Vector2(-4.4, 0.03),
	Vector2(-2.2, 0.06),
	Vector2(0, 0.08),
	Vector2(2.2, 0.06),
	Vector2(4.4, 0.03),
	Vector2(6.6, 0.0),
	Vector2(7.4, -0.03)
]

var slide: Landslide
var conveyor: Conveyor
var truck: DumpTruck
## Where the landslide's boulders start and end, from tools/blender/pit_rocks.py.
var layout := {}
## The bank along the drop that the landslide carries away.
var loose_berm: MeshInstance3D


## Height of the road, the same as in tools/blender/pit_line.py: flat low road, a climb
## round the west bend, the ledge, and down again.
static func height(p: Vector3) -> float:
	if p.z > 0.0 and absf(p.x - 3.0) < 50.0:
		return 0.0
	return TOP * (1.0 - smoothstep(-30.0, 27.0, p.z))


func build() -> void:
	title = "Blast Pit"
	var line := TrackLine.from_plan(GameMap.plan(id), SCALE, height)
	routes = RouteMap.new(line, HALF_ROAD)
	start_s = 100.0
	line_pace = 16.5
	lost_beyond = 7.0
	camera_near = 18.0
	_build_ground()
	layout = JSON.parse_string(FileAccess.get_file_as_string("res://maps/blast_pit/layout.json"))
	slide = Landslide.new()
	add_child(slide)
	slide.setup(self)
	conveyor = Conveyor.new()
	add_child(conveyor)
	conveyor.setup(self)
	truck = DumpTruck.new()
	add_child(truck)
	truck.setup(self)
	pieces = [slide, conveyor, truck]
	for spot: float in [96.0, 168.0, 236.0, 338.0]:
		for lateral: float in [-3.4, 0.0, 3.4]:
			pickups.append(Vector2(spot, lateral))
	_add_drops()
	var dressing := PitDressing.new()
	add_child(dressing)
	dressing.build(self)
	for p in pieces:
		p.reset_piece()


## Every bend but the kink goes right. The front place is on the inside, so the player who trails on points,
## who starts there, gets the better line and not the worse one.
func grid_transform(slot: int) -> Transform3D:
	return road_transform(start_s - 3.0 - slot * 4.2, 2.6 if slot % 2 == 0 else -2.6)


func _build_ground() -> void:
	var line := routes.main
	var haul := MatLib.get_material(&"pit_road")
	(haul as ShaderMaterial).set_shader_parameter(&"lap", line.length)
	var road := RoadBuilder.add(self, RoadBuilder.sweep(line, PackedVector2Array(PROFILE)), haul)
	road.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var body := TownKit.body(self, Car.LAYER_GROUND)
	body.set_meta(&"rough", true)
	var parts := TownKit.parts(MODELS % "terrain")
	for part: String in parts:
		var mesh: Mesh = parts[part]["mesh"]
		if part == "wall":
			var wall := TownKit.body(self, Car.LAYER_SCENERY)
			TownKit.add_shape(wall, TownKit.trimesh(mesh))
			continue
		var node := TownKit.place(self, mesh, Transform3D.IDENTITY)
		if part in ["floor", "bench_0", "berm_a", "berm_b"]:
			TownKit.add_shape(body, TownKit.trimesh(mesh))
		if part == "berm_mid":
			loose_berm = node


func _add_drops() -> void:
	var models := MODELS % "drops"
	var line := routes.main
	# The signs and drums stand along the low road, which is flat; stones fall on the high one.
	# [node, label, distance, side of the road, lane it ends in]
	for d: Array in [["sign_blast", "Blasting sign", 222.0, -1.0, -2.4], ["sign_truck", "Truck sign", 290.0, 1.0, 2.6]]:
		var board := ShopSign.new()
		board.model = models
		add_child(board)
		board.setup(self, d[0], d[1], d[2], d[3], d[4])
		small_drops.append(board)
	for d: Array in [["Loose stone, high road", 114.0, 10.8, -2.4], ["Loose stone, ledge", 22.0, 10.8, -3.0]]:
		var stone := LooseStone.new()
		add_child(stone)
		stone.setup(self, d[0], d[1], -1.0, d[2], d[3])
		small_drops.append(stone)
	for d: Array in [["Red drum, kink", 246.0, -1.0, -3.0], ["Red drum, before the climb", 318.0, -1.0, 2.4]]:
		var drum := OilDrum.new()
		drum.model = models
		add_child(drum)
		drum.setup(self, d[0], d[1], d[2], d[3])
		# It waits on a crate at the roadside.
		var foot := line.point(d[1] - 1.5, OilDrum.START_LATERAL * d[2])
		TownKit.place(self, TownKit.mesh("street", "crate"), Transform3D(Basis.from_scale(Vector3(1.2, 0.74, 1.2)), foot))
		small_drops.append(drum)
	var board := ShopSign.new()
	board.model = models
	add_child(board)
	board.setup(self, "sign_rocks", "Falling rocks sign", 312.0, -1.0, -2.6)
	small_drops.append(board)
