class_name FinalCall
extends GameMap
## Final Call: an abandoned airport at sunset, a wide fast triangle.
##
## East along the runway, back north-west past the apron, down the west side and round the
## last bend. The control tower (A) stands on the infield by the runway, the airliner (B)
## on the apron, the fuel tanks (C) inside the last bend.

const SCALE := 2.2
const HALF_ROAD := 7.2
const RUNWAY_Z := 39.6
const RUNWAY_HALF := 15.0
const RUNWAY_LONG := 230.0
## Concrete parking inside the triangle, east of the tanks.
const APRON := Rect2(-60, -27, 160, 51.8)
const CROWN: Array[Vector2] = [
	Vector2(-7.2, 0), Vector2(-3.6, 0.05), Vector2(0, 0.07), Vector2(3.6, 0.05), Vector2(7.2, 0)
]

var tower: ControlTower
var airliner: Airliner
var tanks: FuelTanks


func build() -> void:
	title = "Final Call"
	routes = RouteMap.new(TrackLine.from_plan(GameMap.plan(id), SCALE), HALF_ROAD)
	start_s = 47.0
	line_pace = 20.0
	lost_beyond = 11.0
	camera_near = 18.0
	_build_ground()
	tower = ControlTower.new()
	airliner = Airliner.new()
	tanks = FuelTanks.new()
	pieces = [tower, airliner, tanks]
	for p in pieces:
		add_child(p)
		p.call(&"setup", self)
	for s: float in [112.0, 262.0, 356.0, 462.0]:
		for lateral: float in [-4.2, 0.0, 4.2]:
			pickups.append(Vector2(s, lateral))
	_add_drops()
	var dressing := AirportDressing.new()
	add_child(dressing)
	dressing.build(self)
	for p in pieces:
		p.reset_piece()


func on_round_start() -> void:
	tanks.fire.put_out()


## Inside the fallen fuselage the road is under a roof, so look for it from below that.
func road_transform(s: float, lateral: float, lift := 0.35) -> Transform3D:
	var along := absf(routes.main.delta(Airliner.TUNNEL_S, s))
	var roofed := (
		airliner.state == DemolitionPiece.State.DOWN
		and along < Airliner.TUNNEL_HALF + 2.0
		and lateral > -1.0
		and lateral < 6.5
	)
	if not roofed:
		return super(s, lateral, lift)
	var line := routes.main
	return Transform3D(Basis.looking_at(line.tangent(s)), line.point(s, lateral) + Vector3.UP * (lift + 0.05))


static func on_runway(p: Vector3, margin := 0.0) -> bool:
	return absf(p.z - RUNWAY_Z) < RUNWAY_HALF + margin


static func on_apron(p: Vector3, margin := 0.0) -> bool:
	return APRON.grow(margin).has_point(Vector2(p.x, p.z))


func _tarmac(half: float, lap: float, edge: float, line_colour: Color) -> ShaderMaterial:
	var m := MatLib.get_material(&"asphalt").duplicate() as ShaderMaterial
	m.set_shader_parameter(&"lap", lap)
	m.set_shader_parameter(&"half_width", half)
	m.set_shader_parameter(&"edge_line", edge)
	m.set_shader_parameter(&"white_paint", line_colour)
	return m


static func shaded(shader: String, textures: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://maps/final_call/%s.gdshader" % shader)
	m.set_shader_parameter(&"grime_tex", load("res://assets/textures/grime.webp"))
	if textures != "":
		for map: Array in [["albedo_tex", "a"], ["normal_tex", "n"], ["orm_tex", "orm"]]:
			m.set_shader_parameter(map[0], load("res://assets/textures/%s_%s.webp" % [textures, map[1]]))
	return m


func _build_ground() -> void:
	var line := routes.main
	var amber := Color(0.80, 0.58, 0.20)
	RoadBuilder.add(
		self, RoadBuilder.sweep(line, PackedVector2Array(CROWN)), _tarmac(HALF_ROAD, line.length, 6.7, amber)
	)
	# A flush concrete shoulder everywhere but on the runway.
	for side: float in [-1.0, 1.0]:
		var edge := PackedVector2Array(
			[Vector2(7.15 * side, -0.004), Vector2(8.3 * side, -0.012), Vector2(8.4 * side, -0.12)]
		)
		if side < 0.0:
			edge.reverse()
		var from := -1.0
		for i in int(line.length) + 1:
			var off := not on_runway(line.point(i, 7.8 * side), 0.4) and i < int(line.length)
			if off and from < 0.0:
				from = i
			elif not off and from >= 0.0:
				var shoulder := RoadBuilder.sweep(line, edge, from, i, 1.5, from)
				RoadBuilder.add(self, shoulder, MatLib.get_material(&"kerb"), false)
				from = -1.0
	var hard := TownKit.body(self, Car.LAYER_GROUND)
	var strip := Vector3(RUNWAY_LONG * 2.0, 1.0, RUNWAY_HALF * 2.0)
	TownKit.add_shape(hard, TownKit.box(strip), Transform3D(Basis(), Vector3(0, -0.52, RUNWAY_Z)))
	var mid := Vector3(APRON.get_center().x, -0.525, APRON.get_center().y)
	TownKit.add_shape(hard, TownKit.box(Vector3(APRON.size.x, 1.0, APRON.size.y)), Transform3D(Basis(), mid))
	var body := TownKit.body(self, Car.LAYER_GROUND)
	body.set_meta(&"rough", true)
	TownKit.add_shape(body, TownKit.box(Vector3(900, 2, 900)), Transform3D(Basis(), Vector3.DOWN * 1.06))
	TownKit.place(self, _strip_mesh(), Transform3D.IDENTITY, _tarmac(RUNWAY_HALF, RUNWAY_LONG * 2.0, 99.0, amber))
	var apron := PlaneMesh.new()
	apron.size = APRON.size
	TownKit.place(self, apron, Transform3D(Basis(), Vector3(mid.x, -0.03, mid.z)), shaded("apron", "concrete"))
	var field := PlaneMesh.new()
	field.size = Vector2(900, 900)
	var grass := TownKit.place(self, field, Transform3D(Basis(), Vector3.DOWN * 0.06), shaded("field", "dirt"))
	grass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The runway as one long quad strip, U across it and V along it as the tarmac wants.
static func _strip_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 24
	for i in n + 1:
		var x := lerpf(-RUNWAY_LONG, RUNWAY_LONG, i / float(n))
		for side: float in [-1.0, 1.0]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(RUNWAY_HALF * side, x + RUNWAY_LONG))
			st.add_vertex(Vector3(x, -0.02, RUNWAY_Z + RUNWAY_HALF * side))
	for i in n:
		var a := i * 2
		for k: int in [a, a + 2, a + 1, a + 1, a + 2, a + 3]:
			st.add_index(k)
	st.generate_tangents()
	return st.commit()


func _add_drops() -> void:
	var models := AirPiece.MODELS % "drops"
	# [node, label, distance, side of the road, lane it ends in]
	for d: Array in [
		["sign_plane", "Departures sign", 246.0, 1.0, 3.4],
		["sign_case", "Baggage sign", 344.0, 1.0, 3.2],
		["sign_arrow", "Gate sign", 446.0, -1.0, -3.0]
	]:
		var board := ShopSign.new()
		board.model = models
		add_child(board)
		board.setup(self, d[0], d[1], d[2], d[3], d[4])
		small_drops.append(board)
	for d: Array in [
		["Baggage trolley, back straight", 366.0, -1.0, -2.6], ["Baggage trolley, runway", 176.0, -1.0, -3.4]
	]:
		var cart := BaggageTrolley.new()
		add_child(cart)
		cart.setup(self, d[0], d[1], d[2], d[3])
		small_drops.append(cart)
	for d: Array in [["Fuel drum, west side", 474.0, 1.0, 3.4], ["Fuel drum, top bend", 402.0, 1.0, 3.6]]:
		var drum := OilDrum.new()
		drum.model = models
		add_child(drum)
		drum.setup(self, d[0], d[1], d[2], d[3])
		small_drops.append(drum)
