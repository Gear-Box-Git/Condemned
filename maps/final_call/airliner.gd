class_name Airliner
extends AirPiece
## Piece B. The parked airliner blows apart. Its middle lands on the north-east road and
## becomes a tunnel for one car, a wing lands on the runway's infield edge and becomes a
## ramp, and what was inside lies all over the apron.

const FALL := 5.0
const BLAST := 0.8
## Where it stands: middle, and the way its nose points.
const HOME := Vector3(35, 0, 1)
const NOSE := Vector3(-0.966, 0, 0.259)
const AXIS := Vector3(0, 4.5, 0)
## The tunnel: middle of it along the lap, its lane across the road.
const TUNNEL_S := 303.0
const TUNNEL_LAT := 2.6
const TUNNEL_HALF := 9.5
const LANE := Vector2(0.5, 4.7)
## Past it on the apron, through the litter.
const APRON_LAT := -10.0
## The wing: its tip lies here, and it rises toward its torn root.
const RAMP_S := 129.5
const RAMP_LAT := -8.9
const RAMP := 14.6
const RISE := 1.75
const ENGINE_S := 153.0
const ENGINE_LAT := 11.0
const ENGINE_R := 1.32
const LANDS := {"tunnel": 2.5, "wing": 2.9, "nose": 2.5, "tail": 2.8, "wing_r": 1.9, "engine": 4.7}

var frame := Transform3D.IDENTITY

var _whole: Array[MeshInstance3D] = []
var _nose: MeshInstance3D
var _mid: MeshInstance3D
var _tail: MeshInstance3D
var _wing_l: MeshInstance3D
var _wing_r: MeshInstance3D
var _gear: Array[MeshInstance3D] = []
var _engines: Array[MeshInstance3D] = []
var _planes: Array[MeshInstance3D] = []
var _tunnel: MeshInstance3D
var _ramp: MeshInstance3D
var _wreck: Node3D
var _torn: Node3D
var _fire: Node3D
var _standing_body: StaticBody3D
var _down_body: StaticBody3D
var _rest := {}


func setup(map: GameMap) -> void:
	_start(map, 1, "Airliner", FALL)
	frame = Transform3D(Basis.looking_at(NOSE.normalized()), HOME)
	badge_standing = frame * Vector3(0, 9.5, 0)
	badge_down = _at(TUNNEL_S, TUNNEL_LAT, 7.0)
	landing_zone = _outline(
		[
			Vector2(290, 6.4),
			Vector2(316, 6.4),
			Vector2(316, -1.4),
			Vector2(312, -6.8),
			Vector2(290, -6.8),
			Vector2(287, -1.4)
		]
	)
	more_zones = [
		_outline(
			[Vector2(RAMP_S - 1, -11), Vector2(RAMP_S - 1, -7), Vector2(RAMP_S + 16, -4.8), Vector2(RAMP_S + 16, -13)]
		),
		_outline(
			[
				Vector2(ENGINE_S - 14, -8),
				Vector2(ENGINE_S - 11, -8),
				Vector2(ENGINE_S + 2.5, 12.5),
				Vector2(ENGINE_S - 2.5, 12.5)
			]
		)
	]
	_add_routes(map)
	_build_plane()
	_build_wreck()
	_build_bodies()


func _add_routes(map: GameMap) -> void:
	var lane := map.routes.add_stretch(TUNNEL_S - 24.0, TUNNEL_S + 18.0, 2)
	lane.lat_min = LANE.x
	lane.lat_max = LANE.y
	map.routes.add_stretch(RAMP_S - 2.0, RAMP_S + 16.0, 2).lat_min = -4.4
	var path := PackedVector3Array()
	for p: Vector2 in [
		Vector2(268, -3.5),
		Vector2(275, -6.6),
		Vector2(282, -9.2),
		Vector2(290, APRON_LAT),
		Vector2(314, APRON_LAT),
		Vector2(322, -8.6),
		Vector2(330, -6.0),
		Vector2(338, -3.0)
	]:
		path.append(_at(p.x, p.y))
	var apron := map.routes.add_branch(&"apron", path, 2.8, 2)
	apron.appeal = 1.1
	path = PackedVector3Array()
	for p: Vector2 in [
		Vector2(110, -4.0),
		Vector2(116, -6.8),
		Vector2(123, -8.7),
		Vector2(RAMP_S, RAMP_LAT),
		Vector2(RAMP_S + 16, RAMP_LAT),
		Vector2(162, -8.0),
		Vector2(170, -5.6),
		Vector2(178, -3.0)
	]:
		path.append(_at(p.x, p.y))
	var up := map.routes.add_branch(&"wing", path, 1.8, 2)
	up.appeal = 0.7


static func _mesh(id: String) -> Mesh:
	return part("liner", id)


func _build_plane() -> void:
	_nose = TownKit.place(self, _mesh("nose"), frame)
	_mid = TownKit.place(self, _mesh("mid"), frame)
	_tail = TownKit.place(self, _mesh("tail"), frame)
	_wing_l = TownKit.place(self, _mesh("wing_l"), frame)
	_wing_r = TownKit.place(self, _mesh("wing_r"), frame)
	for s: float in [-1.0, 1.0]:
		_engines.append(TownKit.place(self, _mesh("engine"), frame * _engine_home(s)))
		_planes.append(TownKit.place(self, _mesh("plane_l" if s < 0.0 else "plane_r"), frame * _plane_home(s)))
	for s: float in [-1.0, 1.0]:
		_gear.append(TownKit.place(self, _mesh("pylon"), frame * Transform3D(Basis(), Vector3(7.0 * s, 2.75, -4.2))))
	for id: String in ["gear_nose", "gear_main"]:
		_gear.append(TownKit.place(self, _mesh(id), frame))
	# First charge: skin blown off the side and a scorched hole. Second: a small fire inside.
	_torn = Node3D.new()
	add_child(_torn)
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	for i in 16:
		var p := frame * Vector3(rng.randf_range(-7, -3.4) * (1.0 if i % 3 else -1.0), 0.02, rng.randf_range(-12, 12))
		TownKit.place(_torn, _mesh("skin_%d" % (i % 4)), Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p))
	for k: Vector2 in [Vector2(-8.0, 70.0), Vector2(11.0, -64.0), Vector2(-8.0, -80.0)]:
		var d := Decal.new()
		d.size = Vector3(3.4, 2.2, 3.4)
		d.texture_albedo = Fx._soft_dot()
		d.modulate = Color(0.02, 0.018, 0.016)
		_torn.add_child(d)
		var a := deg_to_rad(k.y)
		var out := Vector3(sin(a), cos(a), 0)
		d.transform = frame * Transform3D(Basis(Vector3.BACK, -a), AXIS + out * 2.7 + Vector3.BACK * k.x)
	_fire = Node3D.new()
	add_child(_fire)
	TownKit.flame(_fire, frame * Vector3(-1.2, 7.0, -7.6), Vector2(1.6, 1.9), 0.3)
	TownKit.flame(_fire, frame * Vector3(1.6, 6.9, 11.2), Vector2(1.2, 1.4), 0.7)


static func _engine_home(s: float) -> Transform3D:
	return Transform3D(Basis(), Vector3(7.0 * s, 1.62, -5.0))


static func _plane_home(s: float) -> Transform3D:
	return Transform3D(Basis(), Vector3(0.6 * s, 6.0, 19.0))


## Top of the fallen wing in its own frame. Keep in step with ramp_top() in air_liner.py.
static func ramp_top(x: float, z: float) -> float:
	var f := clampf(-z / RAMP, 0.0, 1.1)
	return 0.03 + RISE * pow(f, 1.15) + 0.14 * cos(clampf(x / 3.5, -1.0, 1.0) * PI / 2.0) * minf(f * 3.0, 1.0)


func _build_wreck() -> void:
	var road := _road_frame(TUNNEL_S, TUNNEL_LAT)
	_rest.tunnel = road * Transform3D(Basis(), Vector3(0, 0, -1.5))
	# The whole middle in the pose the tunnel takes over from.
	_rest.mid = _rest.tunnel * Transform3D(Basis(), Vector3(0, -2.6, 0))
	_rest.nose = _about(
		Basis(Vector3.UP, 0.55) * Basis.looking_at(NOSE) * Basis(Vector3.BACK, 1.15),
		Vector3(7, 2.55, 13),
		Vector3(0, 4.4, -15)
	)
	var back := _road_frame(TUNNEL_S, 9.4)
	_rest.tail = _about(
		back.basis * Basis(Vector3.UP, -0.07) * Basis(Vector3.BACK, -1.2) * Basis(Vector3.RIGHT, 0.05),
		back.origin + Vector3.UP * 2.35,
		Vector3(0, 4.9, 15)
	)
	var ramp := _road_frame(RAMP_S, RAMP_LAT)
	_rest.ramp = ramp
	_rest.wing = (
		ramp
		* _about(
			Basis(Vector3.RIGHT, -0.12) * Basis(Vector3.UP, PI * 0.5), Vector3(0, 0.75, -7.3), Vector3(-9.6, 3.5, 0)
		)
	)
	_rest.wing_r = _about(
		Basis(Vector3.UP, 0.75) * Basis.looking_at(NOSE) * Basis(Vector3.BACK, -0.07),
		Vector3(27, 0.55, 1),
		Vector3(9.6, 3.5, 0)
	)
	_rest.engine_l = _at(ENGINE_S, ENGINE_LAT, ENGINE_R)
	_rest.engine_r = Vector3(22.0, ENGINE_R - 0.15, -9.0)
	_tunnel = TownKit.place(self, _mesh("tunnel"), _rest.tunnel)
	_ramp = TownKit.place(self, _mesh("ramp"), ramp)
	_wreck = Node3D.new()
	add_child(_wreck)
	_build_heap()
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	_scatter(rng)


## Scrap banks that split the traffic: into the tunnel or round it on the apron.
func _banks() -> Array:
	return [
		PackedVector2Array([Vector2(281, -3.6), Vector2(287, -2.2), Vector2(293.5, -0.55)]),
		PackedVector2Array(
			[Vector2(281, -3.6), Vector2(286, -5.0), Vector2(292, -6.5), Vector2(312, -6.7), Vector2(319, -4.4)]
		),
		PackedVector2Array([Vector2(312.6, -0.6), Vector2(319, -4.4)]),
		PackedVector2Array([Vector2(278, 9.8), Vector2(286, 7.0), Vector2(293.5, 5.75)])
	]


func _build_heap() -> void:
	var rust := MatLib.get_material(&"rust_metal").duplicate() as ShaderMaterial
	rust.set_shader_parameter(&"tint", Color(0.42, 0.52, 0.60))
	for path: PackedVector2Array in _banks():
		TownKit.place(_wreck, TownKit.bank(_line, path, 0.95, 0.7), Transform3D.IDENTITY, rust)
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	var list := []
	# Floor beams, seat rows and sheets of skin between the banks.
	for i in 10:
		var s := lerpf(289.0, 314.0, i / 9.0)
		var room := smoothstep(281.0, 292.0, s) * (1.0 - smoothstep(312.0, 319.0, s))
		var lat := -3.6 + rng.randf_range(-1.5, 1.5) * room
		var b := Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3)))
		list.append([_mesh("floor"), Transform3D(b, _at(s, lat, rng.randf_range(0.2, 0.75)))])
	for i in 120:
		var on := i % 4
		var path: PackedVector2Array = _banks()[on]
		var k := rng.randf() * (path.size() - 1)
		var p := path[int(k)].lerp(path[mini(int(k) + 1, path.size() - 1)], k - int(k))
		var id: String = ["skin_0", "skin_1", "skin_2", "seats_2", "skin_2", "seats_3"][rng.randi_range(0, 5)]
		var tip := 1.4 if id.begins_with("seats") else 0.45
		var b := Basis.from_euler(
			Vector3(rng.randf_range(-tip, tip), rng.randf() * TAU, rng.randf_range(-tip, tip) * 0.6)
		)
		list.append(
			[
				_mesh(id),
				Transform3D(
					b.scaled(Vector3.ONE * rng.randf_range(0.7, 1.0)),
					_at(p.x, p.y + rng.randf_range(-0.4, 0.4), rng.randf_range(0.25, 0.7))
				)
			]
		)
	# Bigger pieces over the apron, clear of every lane.
	for i in 70:
		var at := Vector3(rng.randf_range(2, 62), 0.03, rng.randf_range(-14, 24))
		var on := _line.project(at)
		if on.y > -14.5:
			continue
		var id: String = [
			"skin_0", "skin_1", "skin_2", "seats_3", "seats_2", "skin_2", "case_a", "case_b", "case_c", "floor"
		][rng.randi_range(0, 9)]
		var b := Basis(Vector3.UP, rng.randf() * TAU)
		if id.begins_with("seats") and rng.randf() < 0.6:
			b = b * Basis(Vector3.RIGHT, -PI * 0.5)
			at.y = 0.35
		list.append([_mesh(id), Transform3D(b, at)])
	TownKit.place(_wreck, TownKit.merge(list), Transform3D.IDENTITY)
	var soot := Decal.new()
	soot.size = Vector3(26, 1.0, 22)
	soot.texture_albedo = Fx._soft_dot()
	soot.modulate = Color(0.03, 0.026, 0.022, 0.8)
	soot.cull_mask = 1
	_wreck.add_child(soot)
	soot.position = HOME


func _scatter(rng: RandomNumberGenerator) -> void:
	var skin := _scrap_material("painted_metal", Vector3(1.5, 1.45, 1.35))
	var blue := _scrap_material("painted_metal", Vector3(0.36, 0.72, 0.95))
	var bags := _scrap_material("cloth", Vector3(0.7, 0.42, 0.3))
	for g: Array in [["skin_3", skin, 520], ["skin_2", skin, 60], ["skin_4", blue, 240], ["case_a", bags, 46]]:
		var list := []
		for i in int(g[2]):
			var p := Vector3.ZERO
			if i % 5 < 2:  # along the road past the tunnel
				p = _at(rng.randf_range(284, 326), rng.randf_range(-13, 7))
			else:
				var a := rng.randf() * TAU
				p = HOME + Vector3(cos(a), 0, sin(a)) * absf(rng.randfn(0.0, 17.0)) + Vector3(2, 0, -2)
			var on := _line.project(p)
			var big: bool = g[0] in ["skin_2", "case_a"]
			# The lanes keep only scraps too thin to feel.
			if big and (absf(on.y) < 13.5):
				continue
			p.y = 0.03
			var from := frame * Vector3(rng.randf_range(-2, 2), rng.randf_range(2, 6), rng.randf_range(-9, 11))
			TownKit.add_bit(list, rng, p, from, BLAST + rng.randf() * 0.1, rng.randf_range(1.2, 2.9), 0.75)
		TownKit.scatter(_mesh(g[0]), list, _bits, g[1])


func _build_bodies() -> void:
	_standing_body = TownKit.body(self, Car.LAYER_SCENERY)
	for b: Array in [
		[Vector3(0, 4.5, 0), Vector3(5.6, 5.6, 44)],
		[Vector3(0, 3.4, -1), Vector3(28, 1.4, 7)],
		[Vector3(-7, 1.6, -5), Vector3(2.6, 2.6, 4.6)],
		[Vector3(7, 1.6, -5), Vector3(2.6, 2.6, 4.6)],
		[Vector3(0, 1.0, 0.2), Vector3(7.4, 2, 2.4)],
		[Vector3(0, 1.0, -17.5), Vector3(1.4, 2, 1.4)]
	]:
		TownKit.add_shape(_standing_body, TownKit.box(b[1]), frame * Transform3D(Basis(), b[0]))
	_down_body = TownKit.body(self, Car.LAYER_SCENERY)
	for path: PackedVector2Array in _banks():
		TownKit.bank_wall(_line, path, _down_body)
	# The tunnel's skin: two leaning walls and a roof, high enough for anything on wheels.
	var hull := TownKit.body(_down_body, Car.LAYER_SCENERY)
	hull.set_meta(&"fade", _tunnel)
	var mid := _road_frame(TUNNEL_S, TUNNEL_LAT)
	for a: float in [-104.0, -68.0, -34.0, 0.0, 34.0, 68.0, 104.0]:
		var out := deg_to_rad(a)
		var at := Vector3(sin(out) * 2.92, 1.75 + cos(out) * 2.9, 0)
		TownKit.add_shape(
			hull, TownKit.box(Vector3(1.9, 0.25, TUNNEL_HALF * 2.0)), mid * Transform3D(Basis(Vector3.BACK, -out), at)
		)
	var tail := _road_frame(TUNNEL_S, 9.4)
	TownKit.add_shape(
		_down_body, TownKit.box(Vector3(5.0, 5.0, 11.5)), tail * Transform3D(Basis(), Vector3(0.4, 2.5, 0))
	)
	TownKit.add_shape(
		_down_body, TownKit.box(Vector3(6.4, 1.6, 7.0)), tail * Transform3D(Basis(), Vector3(6.4, 0.8, -2.5))
	)
	# The heart of the heap, for cars that come at it from above.
	TownKit.add_shape(
		_down_body, TownKit.box(Vector3(4.6, 2.2, 19)), _road_frame(302.5, -3.6).translated(Vector3.UP * 1.1)
	)
	var nose: Transform3D = _rest.nose
	TownKit.add_shape(
		_down_body, TownKit.box(Vector3(5.4, 5.4, 14)), nose * Transform3D(Basis(), Vector3(0, 4.4, -15))
	)
	var wing: Transform3D = _rest.wing_r
	TownKit.add_shape(_down_body, TownKit.box(Vector3(14, 1.0, 5)), wing * Transform3D(Basis(), Vector3(9.6, 3.4, 0)))
	for at: Vector3 in [_rest.engine_l, _rest.engine_r]:
		TownKit.add_shape(_down_body, TownKit.box(Vector3(3.0, 2.6, 3.0)), Transform3D(Basis(), at))
	# The wing is ground: wheels climb it.
	var deck := TownKit.body(_down_body, Car.LAYER_GROUND)
	deck.set_meta(&"surface", &"plates")
	TownKit.add_shape(deck, TownKit.trimesh(_ramp_shape()), _rest.ramp)
	# Litter on the apron costs grip.
	var litter := TownKit.body(_down_body, Car.LAYER_GROUND)
	litter.set_meta(&"rough", true)
	litter.set_meta(&"surface", &"plates")
	TownKit.add_shape(
		litter, TownKit.box(Vector3(6.6, 0.3, 27)), _road_frame(302.5, -10.5).translated(Vector3.DOWN * 0.14)
	)


## The wing's top, with skirts down to the ground so nobody gets caught under its edges.
func _ramp_shape() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 16
	for i in rows + 1:
		var f := i / float(rows)
		var half := 1.35 + 2.15 * f
		for k in 7:
			var x := lerpf(-half, half, clampf((k - 1) / 4.0, 0.0, 1.0))
			var y := ramp_top(x, -RAMP * f)
			if k == 0 or k == 6:
				x += (0.25 + 0.5 * f) * (-1.0 if k == 0 else 1.0)
				y = -0.06
			st.add_vertex(Vector3(x, y, -RAMP * f + (0.5 if i == 0 else 0.0)))
	for i in rows:
		for k in 6:
			var a := i * 7 + k
			for j: int in [a, a + 7, a + 1, a + 1, a + 7, a + 8]:
				st.add_index(j)
	# The torn end drops straight down.
	for k in 7:
		var x := lerpf(-4.0, 4.0, k / 6.0)
		st.add_vertex(Vector3(x, -0.06, -RAMP + 0.05))
	var top := rows * 7
	for k in 6:
		var b := (rows + 1) * 7 + k
		for j: int in [top + k, b, top + k + 1, top + k + 1, b, b + 1]:
			st.add_index(j)
	st.generate_normals()
	return st.commit()


## 0 to 1 through a flight that begins with the blast.
static func _flight(t: float, lands: float, late := 0.0) -> float:
	return clampf((t - BLAST - late) / (lands - BLAST - late), 0.0, 1.0)


func _pose(t: float) -> void:
	_pose_scraps(t)
	# The nose leg goes with the second charge; the rest follows in the last second.
	var nod := 0.055 if _stage >= 2 or t > 0.0 else 0.0
	var sink := 0.0
	if t > 0.0:
		var k := clampf(t / BLAST, 0.0, 1.0)
		sink = -0.5 * k * k
		nod = lerpf(0.055, 0.02, k)
	var body := frame * _about(Basis(Vector3.RIGHT, -nod), Vector3(0, 2.4 + sink, 0.2), Vector3(0, 2.4, 0.2))
	var blown := t >= BLAST
	_torn.visible = _stage >= 1 or t > 0.0
	_fire.visible = (_stage >= 2 or t > 0.0) and not blown
	_wreck.visible = t >= float(LANDS.tunnel)
	for g in _gear:
		g.visible = not blown
	for i in _gear.size():
		_gear[i].transform = (
			(body if i < 2 else frame)
			* (Transform3D(Basis(), Vector3(7.0 * (i * 2 - 1), 2.75, -4.2)) if i < 2 else Transform3D.IDENTITY)
		)
	_gear[2].visible = _stage < 2 and t <= 0.0
	_pose_fuselage(t, body)
	_pose_wings(t, body)
	for i in 2:
		var s := i * 2.0 - 1.0
		var k := _flight(t, 2.2)
		var from := body * _plane_home(s)
		var lie := _road_frame(TUNNEL_S - 8.0 + i * 13.0, 15.5)
		lie.origin.y = 0.15
		_planes[i].transform = (
			_throw(
				from,
				lie * Transform3D(Basis(Vector3.UP, 0.6 + i * 2.2), Vector3.ZERO),
				k,
				1.4,
				12.0,
				Vector3(0.6, 0, 0.8),
				s
			)
			if blown
			else from
		)


func _pose_fuselage(t: float, body: Transform3D) -> void:
	var road := _line.tangent(TUNNEL_S)
	# Lands short, then slides on to rest.
	var k := _flight(t, LANDS.tunnel)
	var slide := clampf((t - float(LANDS.tunnel)) / 0.75, 0.0, 1.0)
	var short: Vector3 = -road * 5.0 * (1.0 - slide) * (1.0 - slide)
	var skew := Basis(Vector3.UP, 0.12 * (1.0 - slide) * (1.0 - slide))
	var landed := t >= float(LANDS.tunnel)
	_mid.visible = not landed
	_tunnel.visible = landed
	var turned := func(at: Transform3D) -> Transform3D: return Transform3D(skew * at.basis, at.origin + short)
	_mid.transform = _throw(body, turned.call(_rest.mid), k, 1.7, 13.0) if t >= BLAST else body
	_tunnel.transform = turned.call(_rest.tunnel)
	_nose.transform = _throw(body, _rest.nose, _flight(t, LANDS.nose), 1.7, 6.0)
	_tail.transform = _throw(body, _rest.tail, _flight(t, LANDS.tail), 2.0, 11.0)


func _pose_wings(t: float, body: Transform3D) -> void:
	var k := _flight(t, LANDS.wing)
	var landed := t >= float(LANDS.wing)
	_wing_l.visible = not landed
	_ramp.visible = landed
	_wing_l.transform = _throw(body, _rest.wing, k, 2.1, 15.0, _line.tangent(RAMP_S), 1.0) if t >= BLAST else body
	_wing_r.transform = _throw(body, _rest.wing_r, _flight(t, LANDS.wing_r), 1.1, 5.0)
	# One engine rolls clean across the runway, the other drops and stops.
	for i in 2:
		var home := body * _engine_home(i * 2.0 - 1.0)
		var to: Vector3 = _rest.engine_l if i == 0 else _rest.engine_r
		var u := _flight(t, LANDS.engine if i == 0 else 2.6)
		if t < BLAST:
			_engines[i].transform = home
			continue
		var on := 1.0 - (1.0 - u) * (1.0 - u)
		var way := to - home.origin
		way.y = 0.0
		var roll := Vector3.UP.cross(way.normalized())
		var lie := Basis(roll.cross(Vector3.UP), Vector3.UP, roll) * Basis(Vector3.UP, 0.0)
		var spin := Basis(roll, (on - 1.0) * way.length() / ENGINE_R)
		var level := Basis(
			home.basis.get_rotation_quaternion().slerp(lie.get_rotation_quaternion(), smoothstep(0.0, 0.2, u))
		)
		var p := home.origin.lerp(to, on)
		p.y = lerpf(home.origin.y, to.y, smoothstep(0.0, 0.15, u))
		_engines[i].transform = Transform3D(spin * level, p)


func _hazards(t: float) -> Array[Hazard]:
	var out: Array[Hazard] = []
	if absf(t - BLAST) < 0.12:
		out.append(Hazard.new(Transform3D(Basis(), HOME + Vector3.UP * 3.0), Vector3(7, 4, 7)))
	# The tunnel wrecks what it comes down on; once it only slides, cars inside are safe.
	if t > float(LANDS.tunnel) - 0.22 and t < float(LANDS.tunnel) + 0.06:
		var under := _road_frame(TUNNEL_S - 5.0, TUNNEL_LAT).translated(Vector3.UP * 1.4)
		out.append(Hazard.new(under, Vector3(3.2, 1.8, TUNNEL_HALF)))
		out.append(
			Hazard.new(_road_frame(TUNNEL_S - 2.0, -3.6).translated(Vector3.UP * 1.0), Vector3(2.6, 1.4, 10.0))
		)
	if t > float(LANDS.wing) - 0.22 and t < float(LANDS.wing) + 0.06:
		out.append(Hazard.new(_road_frame(RAMP_S + 7.3, RAMP_LAT).translated(Vector3.UP), Vector3(3.0, 1.6, 7.3)))
	if t > BLAST + 0.3 and t < 4.0:
		out.append(Hazard.new(Transform3D(Basis(), _engines[0].position), Vector3(1.3, 1.4, 1.3)))
	return out


func impacts() -> Array:
	return [
		[BLAST, HOME + Vector3.UP * 3.0, 1.0],
		[LANDS.tunnel, _at(TUNNEL_S, TUNNEL_LAT, 1.0), 1.0],
		[LANDS.wing, _at(RAMP_S + 7.0, RAMP_LAT, 0.5), 0.7]
	]


func _set_down(down: bool) -> void:
	super(down)
	TownKit.enable(_standing_body, not down)
	TownKit.enable(_down_body, down)


func _on_cracked(piece: int, to: int) -> void:
	if piece == index:
		_puff(frame * Vector3(0, 4.0, -8.0 if to == 1 else -16.0), 1.0 + 0.4 * to, 14, Color(0.3, 0.27, 0.25, 0.5))


func _on_impact(piece: int, at: Vector3, strength: float) -> void:
	if piece != index:
		return
	if at.distance_to(HOME) < 6.0:
		Fx.explosion(get_parent(), at, 2.4)
		Bus.explosion.emit(at, 1.0)
		for z: float in [-9.0, 10.0]:
			_puff(frame * Vector3(0, 2.0, z), 2.0, 12, Color(0.2, 0.18, 0.17, 0.5))
	elif strength > 0.9:
		for ds: float in [-9.0, -3.0, 3.0, 9.0]:
			_puff(_at(TUNNEL_S + ds, TUNNEL_LAT - 3.0, 0.3), 1.5, 11)
		Fx.sparks(get_parent(), _at(TUNNEL_S - 6.0, TUNNEL_LAT, 0.3), 30)
	else:
		for ds: float in [2.0, 8.0, 14.0]:
			_puff(_at(RAMP_S + ds, RAMP_LAT, 0.3), 1.1, 9)
		Fx.sparks(get_parent(), _at(RAMP_S + 8.0, RAMP_LAT, 0.3), 24)
