class_name DamGate
extends FairPiece
## Piece A. The middle bay of the dam bursts. The crest road becomes a jump over the
## water, a wall of flood takes the low road, and the work rafts that lay on the grass
## float into its place and stay there on their chains.

const AXIS := -24.5
const HALF_BAY := 5.0
## Past the bay the crest has settled, as far as this x. It makes the landing.
const SETTLED := 15.0
const SILL := 8.2
const LETS_GO := 0.4
const FALL := 5.6
## The jump: how far the near edge has heaved up and the far one has sunk.
const HEAVE := 0.5
const SINK := 0.95
const NEAR := Vector2(47.0, 51.3)
const FAR := Vector2(60.7, 71.0)
## Rafts: distance along the lap, across it, and where each lay before.
const RAFT_LONG := 16.2
const RAFT_HALF := 4.7
const RAFTS := [
	[229.6, 1.2, Vector3(24.0, 0, 11.5), 0.35],
	[247.5, -1.1, Vector3(17.0, 0, 54.0), 0.12],
	[265.4, 1.1, Vector3(-19.0, 0, 13.0), -0.22],
	[283.3, -1.2, Vector3(-23.0, 0, 53.0), -0.1]
]

var _line: TrackLine
var _road_whole: Node3D
var _road_broken: Node3D
var _whole_body: StaticBody3D
var _broken_body: StaticBody3D
var _wall_body: StaticBody3D
var _washed_bodies: Array[StaticBody3D] = []
var _washed_art: Array[Node3D] = []
var _chunks: Array = []
var _slabs: Array = []
var _gates: Array[MeshInstance3D] = []
var _walls: Array = []
var _flood: ShaderMaterial
var _flood_node: MeshInstance3D
var _falls: Array[ShaderMaterial] = []
var _fall_nodes: Array[MeshInstance3D] = []
var _leaks: Array[MeshInstance3D] = []
var _mist: GPUParticles3D
var _rafts: Array[AnimatableBody3D] = []
var _raft_rest: Array[Transform3D] = []
var _raft_home: Array[Transform3D] = []
var _moorings: Node3D
var _afloat := 0.0
var _tilt: Array[Vector2] = []
var _wet := {}


## Ground, road or banks that go with the flood. Pass the body and what is drawn of it.
func washes_away(body: StaticBody3D, art: Node3D) -> void:
	_washed_bodies.append(body)
	if art:
		_washed_art.append(art)


## A piece of parapet beside the bay. It goes with the bay, or settles with the crest.
func claims_wall(node: MeshInstance3D, s: float) -> void:
	_walls.append([node, node.transform, s])


static func lift(s: float) -> float:
	if s <= NEAR.y + 1.0:
		var k := clampf(inverse_lerp(NEAR.x, NEAR.y, s), 0.0, 1.1)
		return HEAVE * k * k * (1.6 - 0.6 * k)
	return -SINK * pow(clampf(inverse_lerp(FAR.y, FAR.x, s), 0.0, 1.05), 1.35)


func setup(map: GameMap) -> void:
	index = 0
	title = "Dam gate"
	fall_seconds = FALL
	_line = map.routes.main
	badge_standing = Vector3(0, 11.2, AXIS + 10.5)
	badge_down = Vector3(0, 6.5, AXIS + 13.0)
	var from := Spillway.WASHED.x
	var to := Spillway.WASHED.y
	for q in 9:
		landing_zone.append(_flat(lerpf(from, to, q / 8.0), -6.4))
	for q in 9:
		landing_zone.append(_flat(lerpf(to, from, q / 8.0), 6.4))
	path_zone = PackedVector2Array([_flat(50, -7), _flat(62, -7), _flat(62, 7), _flat(50, 7)])
	var jump := map.routes.add_stretch(NEAR.x - 22.0, FAR.x + 3.0, 1)
	jump.speed_min = 24.0
	jump.lat_min = -4.6
	jump.lat_max = 4.6
	for r: Array in RAFTS:
		var on := map.routes.add_stretch(r[0] - RAFT_LONG * 0.5 - 1.0, r[0] + RAFT_LONG * 0.5 + 1.0, 1)
		on.lat_min = r[1] - RAFT_HALF + 0.35
		on.lat_max = r[1] + RAFT_HALF - 0.35
	_build_crest()
	_build_bay()
	_build_water()
	_build_rafts()
	Bus.piece_impact.connect(_on_impact)
	Bus.piece_falling.connect(_on_falling)
	Bus.piece_cracked.connect(_on_cracked)


func _flat(s: float, lat: float) -> Vector2:
	var p := _line.point(s, lat)
	return Vector2(p.x, p.z)


## When the flood gets to a place on the valley floor.
static func arrives(p: Vector3) -> float:
	return 1.15 + Vector2(p.x * 0.9, p.z + 13.0).length() / 26.0


func reaches(p: Vector3) -> float:
	return arrives(p) if p.y < 1.0 and p.z > -12.0 and p.z < 60.0 and absf(p.x) < 50.0 else INF


func _build_crest() -> void:
	var tar := DamKit.asphalt(_line.length)
	var concrete := MatLib.get_material(&"concrete")
	var level := func(_s: float) -> float: return 0.0
	_road_whole = Node3D.new()
	add_child(_road_whole)
	_road_broken = Node3D.new()
	add_child(_road_broken)
	_whole_body = TownKit.body(self, Car.LAYER_GROUND)
	_broken_body = TownKit.body(self, Car.LAYER_GROUND)
	var whole := DamKit.strip(_line, Spillway.BAY.x, Spillway.BAY.y, DamKit.HALF, level)
	TownKit.place(_road_whole, whole, Transform3D.IDENTITY, tar)
	TownKit.add_shape(_whole_body, TownKit.trimesh(whole))
	var deck := func(_s: float) -> float: return -0.05
	var settled := func(s: float) -> float: return lift(s) - 0.05
	TownKit.place(_road_whole, DamKit.strip(_line, 51.0, FAR.y, 8.1, deck, 0, false), Transform3D.IDENTITY, concrete)
	TownKit.add_shape(
		_whole_body,
		TownKit.box(Vector3(20.4, 1.0, 16.6)),
		Transform3D(Basis(), Vector3(5.0, Spillway.TOP - 0.56, AXIS))
	)
	for run: Array in [[NEAR.x, NEAR.y, 1], [FAR.x, FAR.y, -1]]:
		var road := DamKit.strip(_line, run[0], run[1], DamKit.HALF, lift, run[2])
		TownKit.place(_road_broken, road, Transform3D.IDENTITY, tar)
		TownKit.add_shape(_broken_body, TownKit.trimesh(road))
	var landing := DamKit.strip(_line, FAR.x, FAR.y, 7.8, settled, -1, false)
	TownKit.place(_road_broken, landing, Transform3D.IDENTITY, concrete)
	TownKit.add_shape(_broken_body, TownKit.trimesh(landing))
	TownKit.place(_road_broken, DamKit.part("gate", "torn_a"), Transform3D(Basis(), Vector3(-5.0, -0.1, AXIS)))
	TownKit.place(
		_road_broken, DamKit.part("gate", "torn_b"), Transform3D(Basis(Vector3.UP, PI), Vector3(5.0, -1.15, AXIS))
	)
	# Nobody drives off the side of the crest where the parapet still stands.
	_wall_body = TownKit.body(self, Car.LAYER_SCENERY)
	for side: float in [-1.0, 1.0]:
		var p := _line.point(56.0, side * 7.4)
		TownKit.add_shape(_wall_body, TownKit.box(Vector3(13.0, 3.2, 0.5)), Transform3D(Basis(), p + Vector3.UP * 1.6))


func _build_bay() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var parts := TownKit.parts(DamKit.MODELS % "gate")
	for i in 4:
		for j in 4:
			var id := "deck_%d_%d" % [i, j]
			var home := Transform3D(Basis(), parts[id]["at"])
			# Most of it ends up under water; a few blocks break the surface at the foot.
			var to := Vector3(home.origin.x * 1.5 + rng.randf_range(-2, 2), -2.4, rng.randf_range(-13.0, -4.0))
			if (i + j) % 5 == 1:
				to = Vector3(signf(home.origin.x) * rng.randf_range(5.5, 9.0), -0.75, rng.randf_range(-12.0, -6.5))
			var turn := Basis.from_euler(
				Vector3(rng.randf_range(-0.6, 0.6), rng.randf() * TAU, rng.randf_range(-0.6, 0.6))
			)
			var start := LETS_GO + 0.09 * absf(i - 1.5) + 0.13 * (3 - j) + rng.randf() * 0.12
			_chunks.append(
				[
					TownKit.place(self, parts[id]["mesh"], home),
					home,
					Transform3D(turn, to),
					start,
					rng.randf_range(1.35, 1.75)
				]
			)
	for k in 3:
		var at := Transform3D(Basis(), Vector3((k - 1) * 3.2, 9.75, AXIS + 8.35))
		_gates.append(TownKit.place(self, DamKit.part("gate", "gate"), at))
		var to := Vector3((k - 1) * 9.0 + 1.5, -1.0 - (k % 2), [-3.0, 4.0, -5.0][k])
		var turn := Basis.from_euler(Vector3([-1.2, 1.9, -1.4][k], [0.4, 2.0, -0.7][k], 0.2))
		_chunks.append([_gates[k], at, Transform3D(turn, to), LETS_GO - 0.12 + 0.07 * absf(k - 1), 1.5 + 0.2 * k])
	for x: float in [-1.6, 1.6]:
		var at := Transform3D(Basis(), Vector3(x, 9.7, AXIS + 5.4))
		var to := Transform3D(Basis(Vector3.RIGHT, 1.2), Vector3(x * 2.0, -2.0, -8.0))
		_chunks.append([TownKit.place(self, DamKit.part("gate", "pier"), at), at, to, LETS_GO, 1.4])
	var s := Spillway.WASHED.x + 2.0
	while s < Spillway.WASHED.y - 1.0:
		for lat: float in [-3.2, 2.6]:
			var p := _line.point(s + rng.randf_range(-1, 1), lat + rng.randf_range(-1, 1))
			var home := Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p)
			var to := p + Vector3(rng.randf_range(-4, 4), -3.6, rng.randf_range(7.0, 15.0))
			var turn := Basis.from_euler(Vector3(rng.randf_range(1.0, 3.0), rng.randf() * TAU, 0.6))
			var node := TownKit.place(self, DamKit.part("gate", "road_%d" % rng.randi_range(0, 1)), home)
			_slabs.append([node, home, Transform3D(turn, to), arrives(p) - 0.12, rng.randf_range(1.0, 1.5)])
		s += 5.4
	# The low road breaks off raggedly: slabs left hanging over the water at both ends.
	for end: Array in [[Spillway.WASHED.x, -1.0], [Spillway.WASHED.y, 1.0]]:
		for k in 9:
			var at := _line.point(end[0] - end[1] * rng.randf_range(0.2, 1.4), lerpf(-6.6, 6.6, k / 8.0))
			var tip := (
				Basis(_line.right(end[0]), end[1] * rng.randf_range(0.18, 0.4)) * Basis(Vector3.UP, rng.randf() * TAU)
			)
			at.y -= rng.randf_range(0.42, 0.6)
			TownKit.place(_road_broken, DamKit.part("gate", "road_%d" % rng.randi_range(1, 2)), Transform3D(tip, at))
	_tumble = TownKit.tumbling("concrete", Vector3(1.15, 1.2, 1.25))
	_bits = Node3D.new()
	add_child(_bits)
	var list := []
	for i in 150:
		var to := Vector3(rng.randfn(0.0, 6.0), -0.4, rng.randf_range(-14.0, -7.0))
		var from := Vector3(rng.randf_range(-5, 5), rng.randf_range(8.5, 12), AXIS + rng.randf_range(0, 8))
		if i % 3 == 0:
			to = _line.point(56.0 + (5.6 + rng.randf() * 7.0) * (1.0 if i % 2 else -1.0), rng.randf_range(-7, 7))
			to.y += lift(_line.project(to).x) + 0.08
		TownKit.add_bit(list, rng, to, from, LETS_GO + rng.randf() * 0.5, rng.randf_range(1.0, 1.5), 1.0)
	TownKit.scatter(DamKit.part("gate", "crumb"), list, _bits, _tumble)


## A sheet of water along a path of (y, z), widening as it drops.
func _cascade(path: Array[Vector2], half_top: float, half_foot: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols := 22
	var run := 0.0
	for r in path.size():
		if r:
			run += path[r].distance_to(path[r - 1])
		var half := lerpf(half_top, half_foot, smoothstep(0.4, 1.0, r / float(path.size() - 1)))
		for c in cols + 1:
			var u := c / float(cols)
			var x := lerpf(-half, half, u)
			var bulge := 0.35 * sin(u * PI) * smoothstep(0.35, 0.8, r / float(path.size()))
			st.set_uv(Vector2(x, run))
			st.set_uv2(Vector2(u, 0))
			st.add_vertex(Vector3(x, path[r].x, path[r].y + bulge))
	for r in path.size() - 1:
		for c in cols:
			var a := r * (cols + 1) + c
			for i: int in [a, a + 1, a + cols + 1, a + 1, a + cols + 2, a + cols + 1]:
				st.add_index(i)
	st.generate_normals()
	return st.commit()


static func _path(top: float, reach: float) -> Array[Vector2]:
	var out: Array[Vector2] = [Vector2(Spillway.LAKE - 0.02, -36.0), Vector2(Spillway.LAKE - 0.1, -33.0)]
	for k in 7:
		out.append(Vector2(lerpf(Spillway.LAKE - 0.35, top, sqrt(k / 6.0)), lerpf(-31.5, -16.4, k / 6.0)))
	for k in range(1, 17):
		var f := k / 16.0
		out.append(Vector2(lerpf(top, -1.2, f * f * 0.82 + f * 0.18), -16.4 + reach * f))
	return out


func _build_water() -> void:
	for k in 2:
		var mat := DamKit.shader("cascade")
		mat.set_shader_parameter(&"shift", k * 7.3)
		mat.set_shader_parameter(&"thin", float(k))
		mat.render_priority = k
		_falls.append(mat)
		var node := TownKit.place(
			self, _cascade(_path(8.95 + 0.12 * k, 4.4 + 0.9 * k), 5.0, 6.4 + 0.5 * k), Transform3D.IDENTITY, mat
		)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.extra_cull_margin = 2.0
		_fall_nodes.append(node)
	# Before it goes it leaks: thin sheets from under the gates.
	for k in 3:
		var mat := DamKit.shader("cascade")
		mat.set_shader_parameter(&"shift", 3.1 * k + 1.0)
		mat.set_shader_parameter(&"thin", 1.0)
		mat.set_shader_parameter(&"reach", 99.0)
		var path: Array[Vector2] = []
		for r in range(0, 17):
			var f := r / 16.0
			path.append(Vector2(lerpf(8.5, -1.5, f * f * 0.75 + f * 0.25), AXIS + 8.2 + 2.3 * f))
		var half: float = [0.5, 0.85, 0.6][k]
		var node := TownKit.place(
			self, _cascade(path, half, half * 1.5), Transform3D(Basis(), Vector3([0.4, 3.0, -3.3][k], 0, 0)), mat
		)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_leaks.append(node)
	_flood = DamKit.shader("flood")
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(230, 340)
	sheet.subdivide_width = 90
	sheet.subdivide_depth = 130
	_flood_node = TownKit.place(self, sheet, Transform3D(Basis(), Vector3(0, 0, 154.0)), _flood)
	_flood_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flood_node.extra_cull_margin = 6.0
	_mist = DamKit.smoke(self, Vector3(0, 0.3, -9.5), 3.4, Color(0.86, 0.9, 0.9, 0.16), 34, Vector3(0, -0.5, 0.6))
	(_mist.process_material as ParticleProcessMaterial).emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	(_mist.process_material as ParticleProcessMaterial).emission_box_extents = Vector3(6.0, 0.5, 1.5)
	_mist.lifetime = 2.6


func _build_rafts() -> void:
	_moorings = Node3D.new()
	add_child(_moorings)
	for i in RAFTS.size():
		var r: Array = RAFTS[i]
		var at := _line.point(r[0], r[1])
		var along := _line.tangent(r[0])
		var rest := Transform3D(Basis(along, Vector3.UP, along.cross(Vector3.UP)), Vector3(at.x, 0.03, at.z))
		_raft_rest.append(rest)
		var lay: Vector3 = r[2]
		lay.y = -0.38
		_raft_home.append(Transform3D(Basis(Vector3.UP, r[3]), lay))
		var body := AnimatableBody3D.new()
		body.sync_to_physics = false
		body.collision_layer = Car.LAYER_GROUND
		body.collision_mask = 0
		body.set_meta(&"surface", &"boards")
		add_child(body)
		TownKit.add_shape(
			body, TownKit.box(Vector3(RAFT_LONG, 0.9, RAFT_HALF * 2.0)), Transform3D(Basis(), Vector3.DOWN * 0.45)
		)
		TownKit.place(body, DamKit.part("raft", "raft_%d" % (i % 2)), Transform3D.IDENTITY)
		_rafts.append(body)
		_tilt.append(Vector2.ZERO)
		# Piles at the corners it is chained to.
		for end: float in [-1.0, 1.0]:
			for side: float in [-1.0, 1.0]:
				var foot := rest * Vector3(end * (RAFT_LONG * 0.5 - 0.4), 0, side * (RAFT_HALF + 1.7))
				TownKit.place(_moorings, DamKit.part("raft", "pile"), Transform3D(Basis(), foot - Vector3.UP * 0.35))
				var eye := rest * Vector3(end * (RAFT_LONG * 0.5 - 0.5), 0.1, side * (RAFT_HALF - 0.35))
				TownKit.place(_moorings, DamKit.part("raft", "chain"), TownKit.stretched(eye, foot + Vector3.UP * 0.65))


func _pose(t: float) -> void:
	_live = _live or (t > 0.0 and t < FALL)
	var cracked := t > 0.0 or _stage > 0
	_road_whole.visible = not cracked
	_road_broken.visible = t > LETS_GO
	for i in _chunks.size():
		var c: Array = _chunks[i]
		var node: MeshInstance3D = c[0]
		var home: Transform3D = c[1]
		if node in _gates:
			# The gates bulge before anything else moves.
			var push := 0.10 * _stage + (0.35 * smoothstep(0.0, LETS_GO, t) if t > 0.0 else 0.0)
			home = (
				home.translated(Vector3(0, -0.05 * _stage, push))
				* Transform3D(Basis(Vector3.RIGHT, -0.05 * _stage * (i % 3)), Vector3.ZERO)
			)
		else:
			node.visible = cracked
			var shiver := 0.03 * maxi(_stage - 1, 0) * float((i * 7) % 5 - 2) * 0.5
			home = home.translated(Vector3(0, shiver, 0))
		node.transform = _fling(home, c[2], c[3], c[4], t, 10.0)
	for s: Array in _slabs:
		var node: MeshInstance3D = s[0]
		node.visible = t > float(s[3])
		node.transform = _fling(s[1], s[2], s[3], s[4], t, 9.0)
	for w: Array in _walls:
		_pose_wall(w, t)
	for i in _falls.size():
		_fall_nodes[i].visible = t > LETS_GO
		_falls[i].set_shader_parameter(&"reach", 10.0 + 27.0 * smoothstep(LETS_GO, 1.35, t))
	for i in _leaks.size():
		_leaks[i].visible = t <= LETS_GO and _stage > (0 if i == 0 else 1)
	_flood_node.visible = t > 1.0
	_flood.set_shader_parameter(&"clock", t)
	_mist.visible = t > 1.2
	_mist.emitting = t > 1.2
	for i in _washed_art.size():
		_washed_art[i].visible = t < 2.95
	for i in _rafts.size():
		_rafts[i].transform = _raft_at(i, t)
	_moorings.visible = t >= FALL - 0.4
	_bits.visible = t > 0.0
	_tumble.set_shader_parameter(&"clock", t)
	_pose_knocked(t)
	_switch_ground(t)


static func _fling(
	from: Transform3D, to: Transform3D, start: float, seconds: float, t: float, gravity: float
) -> Transform3D:
	var k := clampf((t - start) / seconds, 0.0, 1.0)
	if k <= 0.0:
		return from
	var q := from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), k)
	return Transform3D(Basis(q), TownKit.arc(from.origin, to.origin, k, seconds, gravity))


func _pose_wall(w: Array, t: float) -> void:
	var node: MeshInstance3D = w[0]
	var home: Transform3D = w[1]
	var s: float = w[2]
	if s > 49.5 and s < 62.5:
		var k := clampf((t - LETS_GO - 0.15) / 1.3, 0.0, 1.0)
		var to := home.origin * Vector3(1.4, 0, 0) + Vector3(0, -3.0, -9.0)
		node.transform = Transform3D(
			Basis(Vector3.RIGHT, k * 4.0) * home.basis, TownKit.arc(home.origin, to, k, 1.3, 8.0)
		)
		node.visible = k < 1.0
		return
	var sunk := smoothstep(LETS_GO, LETS_GO + 0.5, t)
	var slope := (lift(s + 1.5) - lift(s - 1.5)) / 3.0
	node.transform = Transform3D(
		Basis(Vector3.BACK, atan(slope) * sunk) * home.basis, home.origin + Vector3.UP * lift(s) * sunk
	)


## The flood lifts a raft off the grass, turns it and carries it to its chains.
func _raft_at(i: int, t: float) -> Transform3D:
	var home := _raft_home[i]
	var rest := _raft_rest[i]
	var here := maxf(arrives(home.origin), 2.3)
	var k := smoothstep(here, FALL - 0.1, t)
	var p := home.origin.lerp(rest.origin, k)
	p.y = lerpf(home.origin.y, rest.origin.y, smoothstep(here, here + 0.7, t))
	var toss := sin(clampf((t - here) / (FALL - here), 0.0, 1.0) * PI)
	p.y += toss * (0.25 * sin(t * 5.0 + i) + 0.15)
	var turn := home.basis.get_rotation_quaternion().slerp(rest.basis.get_rotation_quaternion(), k)
	var rock := Basis.from_euler(Vector3(sin(t * 4.3 + i * 2.0), 0, cos(t * 3.7 + i)) * 0.09 * toss)
	return Transform3D(rock * Basis(turn), p)


## What can be stood on follows the fall too, so nobody drives over a hole.
func _switch_ground(t: float) -> void:
	var burst := t > LETS_GO + 0.15
	TownKit.enable(_whole_body, not burst)
	TownKit.enable(_wall_body, not burst)
	TownKit.enable(_broken_body, burst)
	for b in _washed_bodies:
		TownKit.enable(b, t < 3.0)


func _show_cracks(stage: int) -> void:
	_stage = stage
	_pose(0.0)


func _hazards(t: float) -> Array[Hazard]:
	var out: Array[Hazard] = []
	if t > LETS_GO and t < LETS_GO + 0.8:
		out.append(Hazard.new(Transform3D(Basis(), Vector3(0, 11.5, AXIS)), Vector3(4.0, 2.0, 6.5)))
	if t > 2.5 and t < 3.6:
		var s := Spillway.WASHED.x + 4.0
		while s < Spillway.WASHED.y - 3.0:
			var at := _line.point(s)
			if t > arrives(at) - 0.1:
				out.append(Hazard.new(Transform3D(Basis.looking_at(_line.tangent(s)), at), Vector3(8.0, 2.2, 3.6)))
			s += 7.2
	if t > 2.2:
		# Anyone down on the grass.
		out.append(Hazard.new(Transform3D(Basis(), Vector3(0, -3.4, 26.0)), Vector3(56.0, 1.9, 40.0)))
	return out


func impacts() -> Array:
	return [
		[LETS_GO + 0.1, Vector3(0, 11.0, AXIS + 6.0), 0.8],
		[LETS_GO + 1.3, Vector3(0, 0.5, -9.0), 0.7],
		[2.85, _line.point(MID_LOW) + Vector3.UP * 0.5, 1.0],
		[3.5, _line.point(MID_LOW + 24.0) + Vector3.UP * 0.5, 0.4],
	]


const MID_LOW := 256.5


func _set_down(down: bool) -> void:
	_start_clock(down)
	_afloat = 0.0
	_wet.clear()
	for i in _tilt.size():
		_tilt[i] = Vector2.ZERO


func _physics_process(dt: float) -> void:
	super(dt)
	if state == State.DOWN:
		_float(dt)
	if state == State.DOWN or (state == State.FALLING and _t > 3.0):
		_drown()


## On the water: a slow swell, and a raft gives a little under a car.
func _float(dt: float) -> void:
	_afloat += dt
	var ease_in := minf(_afloat, 1.0)
	var cars := get_tree().get_nodes_in_group(&"cars")
	for i in _rafts.size():
		var rest := _raft_rest[i]
		var load_on := Vector3.ZERO
		for c: Car in cars:
			var p := rest.affine_inverse() * c.global_position
			if absf(p.x) < RAFT_LONG * 0.5 and absf(p.z) < RAFT_HALF and absf(p.y) < 0.8:
				load_on += Vector3(p.x / RAFT_LONG, 1.0, p.z / RAFT_HALF)
		_tilt[i] = _tilt[i].lerp(Vector2(load_on.z * 0.022, load_on.y * 0.05), 1.0 - exp(-dt * 5.0))
		var swell := (
			Vector3(sin(_afloat * 1.1 + i * 1.7), sin(_afloat * 1.4 + i * 2.3), sin(_afloat * 0.9 + i)) * ease_in
		)
		var turn := Basis.from_euler(Vector3(swell.x * 0.008, 0, swell.z * 0.004)) * Basis(rest.basis.x, _tilt[i].x)
		_rafts[i].transform = Transform3D(turn * rest.basis, rest.origin + Vector3.UP * (swell.y * 0.03 - _tilt[i].y))


func _drown() -> void:
	for c: Car in get_tree().get_nodes_in_group(&"cars"):
		var under := c.global_position.y < Spillway.FLOOD - 0.35 and c.global_position.z > -16.0
		if under and not _wet.has(c):
			var at := c.global_position
			at.y = Spillway.FLOOD
			Fx.splash(get_parent(), at, Color(0.62, 0.55, 0.42), 60)
			Fx.dust(get_parent(), at, 1.0, Color(0.72, 0.68, 0.58, 0.5), 10)
			Sfx.play(&"cement_splash", at, 1.0)
			_wet[c] = true
		elif not under:
			_wet.erase(c)


func _spray(at: Vector3, size: float, amount: int) -> void:
	Fx.dust(get_parent(), at, size, Color(0.82, 0.85, 0.83, 0.5), amount)


func _on_cracked(piece: int, _s: int) -> void:
	if piece == index:
		_spray(Vector3(0, 8.6, AXIS + 9.0), 0.9, 12)
		Fx.dust(get_parent(), Vector3(0, 11.0, AXIS + 9.0), 1.0, Color(0.62, 0.6, 0.55, 0.45), 12)


func _on_falling(piece: int) -> void:
	if piece == index:
		for x: float in [-4.0, 0.0, 4.0]:
			_spray(Vector3(x, 9.4, AXIS + 9.0), 1.2, 10)


func _on_impact(piece: int, at: Vector3, strength: float) -> void:
	if piece != index:
		return
	if at.y > 5.0:
		for x: float in [-4.5, 0.0, 4.5]:
			Fx.dust(get_parent(), Vector3(x, 11.0, AXIS + 4.0), 1.7, Color(0.62, 0.6, 0.55, 0.5), 14)
			_spray(Vector3(x, 9.0, AXIS + 9.0), 1.8, 12)
	else:
		for k: float in [-24.0, -12.0, 0.0, 12.0, 24.0]:
			_spray(at + Vector3(k * strength, 0.4, 0), 0.9 + strength, 11)
