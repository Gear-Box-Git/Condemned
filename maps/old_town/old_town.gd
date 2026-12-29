extends GameMap
## Old Town: one easy oval through condemned brick streets.
##
## Anticlockwise: main straight heads +X along the south side, round the east bend, back
## along the north side. The chimney (A) stands on the infield before the east bend.

const SCALE := 2.6
const HALF_ROAD := 5.6

## Where the ground is left open under the road for the crater: x, z, width, depth.
const PIT := Rect2(-45.8, 35.9, 10.4, 8.8)

var chimney: Chimney
var gas_main: GasMain


func build() -> void:
	title = "Old Town"
	var line := TrackLine.from_plan(GameMap.plan(id), SCALE)
	routes = RouteMap.new(line, HALF_ROAD)
	start_s = line.project(Vector3(26, 0, -31)).x
	line_pace = 18.0
	_build_ground()
	chimney = Chimney.new()
	add_child(chimney)
	chimney.setup(self, line.project(Vector3(29, 0, 29)).x)
	gas_main = GasMain.new()
	add_child(gas_main)
	gas_main.setup(self, PIT)
	pieces = [chimney, _stand_in(1, "Wrecking ball"), gas_main]
	# Rows of three across the road, so everyone in the pack can reach one.
	for along: float in [48.0, 122.0, 184.0, 312.0]:
		for lateral: float in [-3.4, 0.0, 3.4]:
			pickups.append(Vector2(line.wrap_s(start_s + along), lateral))
	_add_drops()
	var dressing := "res://maps/old_town/dressing.gd"
	if ResourceLoader.exists(dressing):
		var d: Node3D = (load(dressing) as GDScript).new()
		add_child(d)
		d.call(&"build", self)
	else:
		_grey_box()


func _build_ground() -> void:
	var line := routes.main
	var asphalt := MatLib.get_material(&"asphalt")
	var paving := MatLib.get_material(&"paving")
	var kerb := MatLib.get_material(&"kerb")
	# The gas main brings its own piece of road, from S_FROM to S_TO.
	var road := RoadBuilder.sweep(line, GasMain.CROWN, GasMain.S_TO, GasMain.S_FROM + line.length)
	RoadBuilder.add(self, road, asphalt)
	for side: float in [-1.0, 1.0]:
		var edge := PackedVector2Array(
			[Vector2(5.6 * side, 0.0), Vector2(5.72 * side, 0.12), Vector2(6.0 * side, 0.13)]
		)
		var walk := PackedVector2Array(
			[
				Vector2(6.0 * side, 0.13),
				Vector2(7.6 * side, 0.14),
				Vector2(9.2 * side, 0.12),
				Vector2(9.9 * side, -0.05)
			]
		)
		if side < 0.0:
			edge.reverse()
			walk.reverse()
		RoadBuilder.add(self, RoadBuilder.sweep(line, edge), kerb)
		RoadBuilder.add(self, RoadBuilder.sweep(line, walk), paving)
	# Waste ground in four sheets round the pit.
	var body := TownKit.body(self, Car.LAYER_GROUND)
	body.set_meta(&"rough", true)
	var all := Rect2(-350, -350, 700, 700)
	for r: Rect2 in [
		Rect2(all.position.x, all.position.y, all.size.x, PIT.position.y - all.position.y),
		Rect2(all.position.x, PIT.end.y, all.size.x, all.end.y - PIT.end.y),
		Rect2(all.position.x, PIT.position.y, PIT.position.x - all.position.x, PIT.size.y),
		Rect2(PIT.end.x, PIT.position.y, all.end.x - PIT.end.x, PIT.size.y)
	]:
		var mid := Vector3(r.get_center().x, 0.0, r.get_center().y)
		TownKit.add_shape(
			body, TownKit.box(Vector3(r.size.x, 2, r.size.y)), Transform3D(Basis(), mid + Vector3.DOWN * 1.04)
		)
		var plane := PlaneMesh.new()
		plane.size = r.size
		TownKit.place(self, plane, Transform3D(Basis(), mid + Vector3.DOWN * 0.04), MatLib.get_material(&"dirt"))


## B and C hold their place in the rules until their falls are built.
func _stand_in(i: int, piece_title: String) -> DemolitionPiece:
	var p := DemolitionPiece.new()
	p.index = i
	p.title = piece_title
	p.fall_seconds = 0.5
	var at := Vector3(62, 6, 26) if i == 1 else Vector3(-41, 1, 39)
	p.badge_standing = at
	p.badge_down = at
	for k in 10:
		var a := TAU * k / 10.0
		p.landing_zone.append(Vector2(at.x, at.z) + Vector2.from_angle(a) * 0.5)
	add_child(p)
	return p


func _add_drops() -> void:
	# [node, label, distance, side of the road, lane it ends in]
	for d: Array in [
		["sign_key", "Locksmith sign", 58.0, 1.0, 2.6],
		["sign_boot", "Cobbler sign", 236.0, 1.0, 2.4],
		["sign_cup", "Tea room sign", 304.0, -1.0, -2.6]
	]:
		var board := ShopSign.new()
		add_child(board)
		board.setup(self, d[0], d[1], d[2], d[3], d[4])
		small_drops.append(board)
	for d: Array in [
		["Drum, straight", 84.0, -1.0, -3.2],
		["Drum, east bend", 170.0, 1.0, 3.1],
		["Drum, west bend", 330.0, -1.0, -3.0]
	]:
		var drum := OilDrum.new()
		add_child(drum)
		drum.setup(self, d[0], d[1], d[2], d[3])
		small_drops.append(drum)


## Plain blocks, only used until the dressing exists.
func _grey_box() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.5, 0.36, 0.3)
	for at: Vector3 in [Vector3(-62, 0, 4), Vector3(-26, 0, 2), Vector3(8, 0, 0)]:
		add_block(at, Vector3(15, 11, 15), mat)
	var s := 0.0
	while s < routes.main.length:
		add_block(routes.main.point(s, 21.0), Vector3(15, 13, 15), mat, routes.main.tangent(s))
		s += 21.0
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 40, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_SKY
	env.environment.sky = Sky.new()
	env.environment.sky.sky_material = ProceduralSkyMaterial.new()
	env.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	add_child(env)


func add_block(at: Vector3, size: Vector3, mat: Material, facing := Vector3.FORWARD) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Car.LAYER_SCENERY
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.material_override = mat
	body.add_child(m)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.set_meta(&"fade", m)
	add_child(body)
	body.global_transform = Transform3D(Basis.looking_at(facing), at + Vector3.UP * size.y * 0.5)
