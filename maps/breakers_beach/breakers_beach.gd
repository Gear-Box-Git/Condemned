class_name BreakersBeach
extends GameMap
## Breaker's Beach: a long loop over hard sand, straight through a ship being cut up.
##
## The lap runs clockwise as seen from above: east through the hull, under the dockside
## crane, round the right bend and home along the wavy lower road beside the palms.
## The infield is on the right all the way.

## Also in tools/blender/beach_ground.py, which shapes the beach round this line.
const SCALE := 2.2
const HALF_ROAD := 5.6
const CROWN: Array[Vector2] = [
	Vector2(-6.9, -0.14),
	Vector2(-6.2, 0.03),
	Vector2(-5.6, 0.05),
	Vector2(-3.4, 0.0),
	Vector2(0, 0.06),
	Vector2(3.4, 0.0),
	Vector2(5.6, 0.05),
	Vector2(6.2, 0.03),
	Vector2(6.9, -0.14)
]

var ship: ShipHull
var bridge: ShipsBridge
var hull_wall: HullWall
var crane: DockCrane


func build() -> void:
	title = "Breaker's Beach"
	var line := TrackLine.from_plan(GameMap.plan(id), SCALE)
	routes = RouteMap.new(line, HALF_ROAD)
	start_s = 8.0
	line_pace = 18.0
	lost_beyond = 9.0
	camera_near = 18.0
	# The way through the ship swings far out from the road.
	camera_far = 88.0
	_build_ground()
	var glass := SeeThrough.new()
	glass.map = self
	add_child(glass)
	ship = ShipHull.new()
	add_child(ship)
	ship.build(glass)
	bridge = ShipsBridge.new()
	add_child(bridge)
	bridge.setup(self, glass)
	hull_wall = HullWall.new()
	add_child(hull_wall)
	hull_wall.setup(self)
	crane = DockCrane.new()
	add_child(crane)
	crane.setup(self, glass)
	pieces = [bridge, hull_wall, crane]
	# Rows of three across the road, so everyone in the pack can reach one.
	for spot: float in [50.0, 168.0, 292.0, 436.0]:
		for lateral: float in [-3.4, 0.0, 3.4]:
			pickups.append(Vector2(line.wrap_s(spot), lateral))
	_add_drops()
	var dressing := BeachDressing.new()
	add_child(dressing)
	dressing.build(self)
	for p in pieces:
		p.reset_piece()


func _build_ground() -> void:
	var line := routes.main
	var road := MatLib.get_material(&"sand_road")
	(road as ShaderMaterial).set_shader_parameter(&"lap", line.length)
	RoadBuilder.add(self, RoadBuilder.sweep(line, PackedVector2Array(CROWN)), road)
	var near := BeachPiece.art("ground", "near")
	TownKit.place(self, near, Transform3D.IDENTITY)
	TownKit.place(self, BeachPiece.art("ground", "far"), Transform3D.IDENTITY)
	var body := TownKit.body(self, Car.LAYER_GROUND)
	body.set_meta(&"rough", true)
	TownKit.add_shape(body, TownKit.trimesh(near))
	# Nothing falls out of the world past the edge of the modelled beach.
	TownKit.add_shape(body, TownKit.box(Vector3(700, 2, 700)), Transform3D(Basis(), Vector3.DOWN * 4.2))


func _add_drops() -> void:
	var models := "res://maps/breakers_beach/models/drops.glb"
	# [node, label, distance, side of the road, lane it ends in]
	for d: Array in [
		["sign_flame", "Cutting gas sign", 180.0, -1.0, -2.6],
		["sign_anchor", "Anchor sign", 318.0, -1.0, -2.4],
		["sign_fish", "Fish sign", 452.0, -1.0, -2.6]
	]:
		var board := ShopSign.new()
		board.model = models
		add_child(board)
		board.setup(self, d[0], d[1], d[2], d[3], d[4])
		small_drops.append(board)
	for d: Array in [
		["Oil drum, lower road", 298.0, -1.0, 3.0],
		["Oil drum, left bend", 412.0, -1.0, -3.0],
		["Oil drum, right bend", 212.0, -1.0, -3.0]
	]:
		var drum := OilDrum.new()
		drum.model = models
		add_child(drum)
		drum.setup(self, d[0], d[1], d[2], d[3])
		small_drops.append(drum)
