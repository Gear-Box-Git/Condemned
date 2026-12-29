class_name TopDeck
extends GameMap
## Top Deck: a tight loop on the roof of a car park, pinched in the middle.
##
## Anticlockwise: east along the south side, round the far bend, back along the north side.
## The roof is four slabs. The west one stays; the other three hang on its edge and tilt
## down one floor when piece A goes. Anything standing on them is a child of its slab.

const SCALE := 2.2
const HALF_ROAD := 5.6
const ROOF := Rect2(-85.0, -43.0, 166.0, 86.5)
const THICK := 0.7
## Top of the floor below, and the street.
const FLOOR := -6.3
const STREET := -12.6
## Bays already taken out of the roof's edge, north and south, where the road is far away.
const GAPS := {"north": Vector2(-10.0, 6.0), "south": Vector2(-14.0, 2.0)}

var slab: RoofSlab
var tank: WaterTank
var ramp: SpiralRamp
var west: Node3D
var dressing: DeckDressing


func build() -> void:
	title = "Top Deck"
	var line := TrackLine.from_plan(GameMap.plan(id), SCALE)
	routes = RouteMap.new(line, HALF_ROAD)
	start_s = 40.0
	line_pace = 17.0
	lost_beyond = 9.5
	kill_y = -8.6
	camera_near = 18.0
	west = Node3D.new()
	west.name = "West"
	add_child(west)
	slab = RoofSlab.new()
	add_child(slab)
	slab.setup(self)
	_build_roof()
	_build_road()
	tank = WaterTank.new()
	add_child(tank)
	tank.setup(self)
	ramp = SpiralRamp.new()
	add_child(ramp)
	ramp.setup(self)
	pieces = [slab, tank, ramp]
	# The first crates come at once, before the pack strings out, or whoever starts in front stays there.
	for along: float in [62.0, 134.0, 222.0, 304.0]:
		for lateral: float in [-3.4, 0.0, 3.4]:
			pickups.append(Vector2(along, lateral))
	_add_drops()
	dressing = DeckDressing.new()
	add_child(dressing)
	dressing.build(self)
	for p in pieces:
		p.reset_piece()


## The node to hang things on that stand on the roof at x.
func part_at(x: float) -> Node3D:
	return part(DeckKit.section(x))


func part(i: int) -> Node3D:
	return west if i == 0 else slab.panels[i - 1]


func _build_roof() -> void:
	var deck := ShaderMaterial.new()
	deck.shader = load("res://maps/top_deck/deck.gdshader")
	for map: Array in [
		["albedo_tex", "concrete_a"],
		["normal_tex", "concrete_n"],
		["orm_tex", "concrete_orm"],
		["grime_tex", "grime"]
	]:
		deck.set_shader_parameter(map[0], load("res://assets/textures/%s.webp" % map[1]))
	var concrete := MatLib.get_material(&"concrete")
	var from := ROOF.position.x
	for i in 4:
		var to: float = DeckKit.FOLDS[i]
		var r := Rect2(from, ROOF.position.y, to - from, ROOF.size.y)
		TownKit.place(part(i), DeckKit.sheet(r, 0.0), Transform3D.IDENTITY, deck)
		var mid := Vector3(r.get_center().x, -0.01 - THICK * 0.5, r.get_center().y)
		var beams := [[DeckKit.block(Vector3(r.size.x, THICK, r.size.y), mid), Transform3D.IDENTITY, concrete]]
		for z: float in [ROOF.position.y + 0.3, ROOF.end.y - 0.3]:
			var at := Vector3(mid.x, -0.55, z)
			beams.append([DeckKit.block(Vector3(r.size.x, 1.0, 0.7), at), Transform3D.IDENTITY, concrete])
		TownKit.place(part(i), TownKit.merge(beams), Transform3D.IDENTITY)
		var body := TownKit.body(part(i), Car.LAYER_GROUND)
		body.set_meta(&"rough", true)
		# The part that stays reaches a little under the next, so no wheel finds the gap.
		var lap := 0.5 if i < 3 else 0.0
		TownKit.add_shape(
			body,
			TownKit.box(Vector3(r.size.x + lap, 2.0, r.size.y)),
			Transform3D(Basis(), Vector3(mid.x + lap * 0.5, -1.0, mid.z))
		)
		from = to


func _build_road() -> void:
	var line := routes.main
	# This road has its own copy: the shader is told the length of the lap.
	var asphalt := MatLib.get_material(&"asphalt").duplicate() as ShaderMaterial
	asphalt.set_shader_parameter(&"lap", line.length)
	_lay(RoadBuilder.sweep(line, PackedVector2Array(DeckKit.CROWN)), asphalt)
	for side: float in [-1.0, 1.0]:
		var edge := PackedVector2Array(
			[
				Vector2(5.6 * side, 0.03),
				Vector2(5.68 * side, 0.1),
				Vector2(5.92 * side, 0.1),
				Vector2(6.0 * side, 0.0)
			]
		)
		if side < 0.0:
			edge.reverse()
		_lay(RoadBuilder.sweep(line, edge), MatLib.get_material(&"kerb"))


func _lay(mesh: ArrayMesh, material: Material) -> void:
	var cut := DeckKit.split(mesh)
	for i in 4:
		if cut[i]:
			RoadBuilder.add(part(i), cut[i], material)


func _add_drops() -> void:
	var models := DeckKit.MODELS % "drops"
	# [node, label, distance, side of the road, lane it ends in]
	for d: Array in [
		["sign_car", "Parking sign", 112.0, 1.0, 2.6],
		["sign_arrow", "Way out sign", 206.0, -1.0, -2.4],
		["sign_stop", "No entry sign", 344.0, -1.0, -2.6]
	]:
		var board := ShopSign.new()
		board.model = models
		_stand(board, d[2])
		board.setup(self, d[0], d[1], d[2], d[3], d[4])
		small_drops.append(board)
	for d: Array in [
		["Yellow drum, start", 28.0, -1.0, -3.0],
		["Yellow drum, far bend", 126.0, 1.0, 3.1],
		["Yellow drum, tank side", 316.0, 1.0, 3.1]
	]:
		var drum := OilDrum.new()
		drum.model = models
		_stand(drum, d[1])
		drum.setup(self, d[0], d[1], d[2], d[3])
		small_drops.append(drum)


func _stand(drop: SmallDrop, s: float) -> void:
	add_child(drop)
	var on := DeckKit.section(routes.main.point(s).x)
	if on > 0:
		slab.riders.append([drop, on - 1])
