class_name ShipHull
extends Node3D
## The ship the road runs through: shell, decks and beams that always stand. The plates of
## piece B and the bridge of piece A are theirs to draw and move.

## World place of the model's origin. She lies along X, bow to the east.
const AT := Vector3(-2.0, 0.0, -17.6)
const HALF := 55.0
const DECK := 12.4
## The opening in her side, in world metres: from, to; and the height of its sill and head.
const GAP := Vector2(2.0, 24.0)
const SILL := 1.3
const HEAD := 11.0
## World z of the inside and outside of that side.
const SIDE_IN := -3.1
const SIDE_OUT := -2.6
## Cross walls cut open for the road, in model metres.
const BULKHEADS := [-44.0, -17.0, 33.0]
const CUT := 8.8


## Half width of the hull at model x. The same curve as tools/blender/beach_ship.py.
static func width(x: float) -> float:
	var aft := 11.4 + 3.6 * sin(clampf((x + 55.0) / 19.0, 0.0, 1.0) * PI * 0.5)
	var fore := 15.0 - 5.4 * pow(clampf((x - 30.0) / 25.0, 0.0, 1.0), 1.8)
	return minf(aft, fore)


func build(glass: SeeThrough) -> void:
	position = AT
	for id: String in ["port", "star_aft", "star_fore", "star_mid"]:
		TownKit.place(self, BeachPiece.art("ship", id), Transform3D.IDENTITY)
	var top := DECK - 1.6
	for deck: Array in [["deck_aft", -HALF, -17.0], ["deck_fore", 33.0, HALF], ["beams", -17.0, 33.0]]:
		var m := TownKit.place(self, BeachPiece.art("ship", deck[0]), Transform3D.IDENTITY)
		var boxes: Array[AABB] = [AABB(Vector3(deck[1], top, -15.0), Vector3(deck[2] - deck[1], 2.6, 30.0))]
		glass.watch(m, boxes)
	_solids()
	_drift()
	_lamps()


func _solids() -> void:
	var body := TownKit.body(self, Car.LAYER_SCENERY)
	for side: float in [-1.0, 1.0]:
		var x := -HALF
		while x < HALF - 0.1:
			var to := minf(x + 5.5, HALF)
			if side > 0.0:
				# The opening has its own two solids below.
				if x < GAP.x - AT.x and to > GAP.x - AT.x:
					to = GAP.x - AT.x
				elif is_equal_approx(x, GAP.x - AT.x):
					x = GAP.y - AT.x
					continue
			var a := Vector3(x, 0, side * (width(x) - 0.25))
			var b := Vector3(to, 0, side * (width(to) - 0.25))
			var mid := (a + b) * 0.5 + Vector3.UP * 5.6
			TownKit.add_shape(
				body,
				TownKit.box(Vector3(0.5, 13.2, a.distance_to(b) + 0.1)),
				Transform3D(Basis.looking_at(b - a), mid)
			)
			x = to
	var wide := GAP.y - GAP.x
	var centre := (GAP.x + GAP.y) * 0.5 - AT.x
	TownKit.add_shape(
		body,
		TownKit.box(Vector3(wide, SILL + 1.0, 0.5)),
		Transform3D(Basis(), Vector3(centre, SILL * 0.5 - 0.5, 14.75))
	)
	TownKit.add_shape(
		body,
		TownKit.box(Vector3(wide, DECK - HEAD, 0.5)),
		Transform3D(Basis(), Vector3(centre, (DECK + HEAD) * 0.5, 14.75))
	)
	for x: float in BULKHEADS:
		for side: float in [-1.0, 1.0]:
			var w := width(x)
			TownKit.add_shape(
				body,
				TownKit.box(Vector3(0.5, 11.0, w - CUT)),
				Transform3D(Basis(), Vector3(x, 5.0, side * (w + CUT) * 0.5))
			)
			_fender(body, x, side)


## A leaning strip of plate that turns a stray car back to the road before a cross wall.
func _fender(body: StaticBody3D, x: float, side: float) -> void:
	var from := maxf(x - 10.0, -HALF + 0.8)
	if side > 0.0 and x > 20.0:
		from = GAP.y - AT.x + 0.8
	var a := Vector3(from, 0, side * (width(from) - 0.9))
	var b := Vector3(x + 0.1, 0, side * (CUT - 0.1))
	var n := 3
	for i in n:
		var p := a.lerp(b, i / float(n))
		var q := a.lerp(b, (i + 1) / float(n))
		var size := Vector3(0.12, 1.9, p.distance_to(q) + 0.25)
		var at := Transform3D(Basis.looking_at(q - p), (p + q) * 0.5 + Vector3.UP * 0.55)
		TownKit.add_shape(body, TownKit.box(size + Vector3(0.3, 2.0, 0)), at)
		var slab := BoxMesh.new()
		slab.size = size
		var lean := Basis(Vector3.BACK, 0.16 * side + 0.05 * (i - 1))
		TownKit.place(
			self,
			slab,
			Transform3D(at.basis * lean, at.origin),
			MatLib.get_material(&"ship_red" if i % 2 else &"ship_rust")
		)


## Work lamps clamped to the ribs, where the decks keep the sun out.
func _lamps() -> void:
	var glass := StandardMaterial3D.new()
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.albedo_color = Color(2.6, 2.1, 1.4)
	var head := BoxMesh.new()
	head.size = Vector3(0.5, 0.34, 0.14)
	for spot: Array in [[-47.0, 1.0], [-34.0, -1.0], [-22.0, 1.0], [42.0, 1.0], [47.0, -1.0]]:
		var side: float = spot[1]
		var at := Vector3(spot[0], 6.4, side * (width(spot[0]) - 0.9))
		var lens := TownKit.place(self, head, Transform3D(Basis(Vector3.RIGHT, 0.4 * side), at), glass)
		lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(1.0, 0.80, 0.55)
		lamp.light_energy = 6.0
		lamp.omni_range = 21.0
		lamp.omni_attenuation = 1.0
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 90.0
		lamp.distance_fade_length = 25.0
		add_child(lamp)
		lamp.position = at - Vector3(0, 0, side * 1.2)


## Height of the sand that has drifted against her side, under the plates of piece B. It is
## what makes the opening a ramp: up to the sill inside, down the plates outside.
static func drift_height(x: float, z: float) -> float:
	var ends := smoothstep(GAP.x - 9.0, GAP.x + 1.5, x) * (1.0 - smoothstep(GAP.y - 0.5, GAP.y + 5.0, x))
	return (SILL + 0.04) * smoothstep(-11.4, SIDE_IN - 0.2, z) * ends - 0.05


func _drift() -> void:
	var mesh := surface(Rect2(GAP.x - 10.0, -11.8, GAP.y - GAP.x + 16.0, 11.8 + SIDE_OUT + 0.1), drift_height, 1.0)
	var m := TownKit.place(self, mesh, Transform3D(Basis(), -AT), BeachPiece.dug_sand())
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var body := TownKit.body(m, Car.LAYER_GROUND)
	body.set_meta(&"rough", true)
	TownKit.add_shape(body, TownKit.trimesh(mesh))


## A sheet of sand over a rectangle of the map, `height` giving its top.
static func surface(area: Rect2, height: Callable, damp: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := int(area.size.x / 0.9)
	var nz := int(area.size.y / 0.6)
	for j in nz + 1:
		for i in nx + 1:
			var x := area.position.x + area.size.x * i / nx
			var z := area.position.y + area.size.y * j / nz
			var y: float = height.call(x, z)
			st.set_color(Color(damp, 1, 0) if y > 0.05 else Color(0, 1, 0))
			st.set_uv(Vector2(x, z))
			st.add_vertex(Vector3(x, y, z))
	for j in nz:
		for i in nx:
			var a := j * (nx + 1) + i
			for k: int in [a, a + 1, a + nx + 1, a + 1, a + nx + 2, a + nx + 1]:
				st.add_index(k)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()
