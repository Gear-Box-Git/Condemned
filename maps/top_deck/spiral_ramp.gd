class_name SpiralRamp
extends FairPiece
## Piece C. The spiral ramp beside the far bend folds up. Its rings drop into the street;
## the lift shaft in the middle comes down across the roof's edge, breaks up and spills
## over the outer half of the bend.

const CENTRE := Vector3(90.3, 0, -20.0)
const LETS_GO := 0.7
const BREAKS := 2.15
const FALL := 4.8
const FROM_S := 173.0
const TO_S := 191.0
const KEEP := 0.8
const FUNNEL := [
	Vector2(164.0, 11.0),
	Vector2(169.0, 6.4),
	Vector2(174.5, 2.1),
	Vector2(189.0, 2.1),
	Vector2(194.5, 6.4),
	Vector2(200.0, 11.0)
]
const WALL := Vector2(-31.5, -11.5)
## Where the parts of the shaft lie: distance along the lap, across it, height, how it leans.
const SHAFT := {
	"core_3": [176.0, 13.4, 1.6, Vector3(0.1, 0.3, 1.45)],
	"core_4": [181.5, 11.3, 1.7, Vector3(0.0, -0.5, 1.62)],
	"core_5": [186.5, 10.0, 1.75, Vector3(0.2, 0.9, 1.5)],
	"core_6": [178.5, 8.3, 1.8, Vector3(0.0, 1.9, 1.56)],
	"head": [184.0, 5.6, 0.9, Vector3(0.35, 0.8, 2.3)]
}

var _map: TopDeck
var _line: TrackLine
var _frame: Shards
var _spill: Shards
## For each spilled piece: resting place on the roof, start, when, seconds.
var _spill_rest: Array = []
var _heap: MeshInstance3D
var _deck: Node3D
var _down_body: StaticBody3D
var _standing_body: StaticBody3D
var _wall: Array = []
var _wall_body: StaticBody3D
var _posed := 0.0


func setup(map: TopDeck) -> void:
	_map = map
	_line = map.routes.main
	index = 2
	title = "Spiral ramp"
	fall_seconds = FALL
	badge_standing = CENTRE + Vector3(-1.5, 8.2, 2.6)
	badge_down = _line.point(181.0, 8.0) + Vector3.UP * 4.4
	for p: Vector2 in [
		Vector2(171, 11.5), Vector2(172, 1.4), Vector2(182, 1.0), Vector2(192, 1.4), Vector2(193, 11.5)
	]:
		var at := _line.point(p.x, p.y)
		landing_zone.append(Vector2(at.x, at.z))
	map.routes.add_stretch(FROM_S - 2.4, FROM_S, 4).lat_max = KEEP + 1.2
	map.routes.add_stretch(FROM_S, TO_S + 4.0, 4).lat_max = KEEP
	_build_art()
	_build_bodies()
	Bus.piece_impact.connect(_on_impact)
	Bus.piece_falling.connect(_on_falling)
	Bus.piece_cracked.connect(_on_cracked)


## Walls the shaft goes through belong to it.
func claim_wall(mesh: Mesh, at: Transform3D) -> bool:
	if at.origin.z < WALL.x or at.origin.z > WALL.y:
		return false
	TownKit.add_shape(_wall_body, TownKit.box(Vector3(4.1, 3.2, 0.5)), at.translated_local(Vector3.UP * 1.6))
	var k := _wall.size()
	var lie := Basis.from_euler(Vector3(-1.45 - 0.05 * k, 0.12 * (k % 3) - 0.1, 0.0))
	var to := Transform3D(at.basis * lie, at.origin + Vector3(-0.6 - 0.35 * (k % 2), 0.2, 0))
	_wall.append([TownKit.place(self, mesh, at), at, to])
	return true


func _build_art() -> void:
	var chunks := []
	var parts := TownKit.parts(DeckKit.MODELS % "ramp")
	for id: String in parts:
		chunks.append([id, parts[id]["mesh"], Transform3D(Basis(), CENTRE + parts[id]["at"])])
	_frame = Shards.new()
	add_child(_frame)
	_frame.build(chunks, AABB(Vector3(56, -15, -38), Vector3(52, 34, 40)))
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var list := []
	for i in 64:
		var id: String = [
			"lump_0", "shell_a", "lump_1", "lump_2", "shell_b", "lump_3", "lump_3", "lump_4", "parapet_lump"
		][i % 9]
		var reach := {
			"lump_0": 1.2, "shell_a": 1.7, "shell_b": 1.7, "lump_1": 0.95, "lump_2": 0.8, "parapet_lump": 1.0
		}
		var size: float = reach.get(id, 0.6)
		var s := rng.randf_range(171.5, 192.5)
		var inner := 2.0 + maxf(absf(s - 182.0) - 6.5, 0.0) * 1.1
		var lat := inner + size + absf(rng.randfn(0.0, 3.3))
		if lat > 11.0:
			lat = inner + size + rng.randf() * 2.0
		var p := _line.point(s, lat)
		p.y = size * (0.35 if id.begins_with("lump") else 0.05) + (0.5 if i % 4 == 0 else 0.0)
		var turn := Basis.from_euler(
			Vector3(rng.randf_range(-0.35, 0.35), rng.randf() * TAU, rng.randf_range(-0.35, 0.35))
		)
		var from := CENTRE + Vector3(rng.randf_range(-13.5, -4.0), rng.randf_range(0.8, 2.6), rng.randf_range(-3, 3))
		_spill_rest.append([Transform3D(turn, p), from, BREAKS + rng.randf() * 0.35, rng.randf_range(0.55, 1.0)])
		list.append(["s%d" % i, DeckKit.part("rubble", id), Transform3D(turn, p)])
	_spill = Shards.new()
	add_child(_spill)
	_spill.build(list, AABB(Vector3(52, -8, -40), Vector3(34, 16, 36)))
	_deck = Node3D.new()
	add_child(_deck)
	var path := PackedVector2Array(
		[
			Vector2(167, 10.5),
			Vector2(171, 6.8),
			Vector2(175.5, 4.6),
			Vector2(188, 4.6),
			Vector2(192.5, 6.8),
			Vector2(197, 10.5)
		]
	)
	_heap = TownKit.place(_deck, TownKit.bank(_line, path, 1.9, 0.4), Transform3D.IDENTITY, _grit())
	_tumble = TownKit.tumbling("concrete", Vector3(1.35, 1.35, 1.35))
	_bits = Node3D.new()
	_deck.add_child(_bits)
	var lists := {"crumb_a": [], "crumb_b": []}
	for i in 900:
		var stray := i % 6 == 0
		var s := 182.0 + rng.randfn(0.0, 7.0)
		var lat := rng.randf_range(-4.8, 2.0) if stray else 2.6 + absf(rng.randfn(0.0, 3.6))
		if lat > 11.3:
			continue
		var p := _line.point(s, lat)
		p.y = (
			0.09
			if stray
			else 0.12 + 0.4 * smoothstep(2.0, 4.6, lat) * (1.0 - smoothstep(170.0, 182.0, absf(s - 182.0) + 170.0))
		)
		var from := CENTRE + Vector3(rng.randf_range(-13, -5), rng.randf_range(0.6, 2.4), rng.randf_range(-3, 3))
		var id := "crumb_b" if stray or rng.randf() < 0.55 else "crumb_a"
		TownKit.add_bit(lists[id], rng, p, from, BREAKS + rng.randf() * 0.4, rng.randf_range(0.5, 1.1), 0.9)
	for id: String in lists:
		TownKit.scatter(DeckKit.part("rubble", id), lists[id], _bits, _tumble)


func _build_bodies() -> void:
	_wall_body = TownKit.body(_map.slab.panels[2], Car.LAYER_SCENERY)
	_standing_body = TownKit.body(self, Car.LAYER_SCENERY)
	var tube := CylinderShape3D.new()
	tube.radius = 2.2
	tube.height = 24.0
	TownKit.add_shape(_standing_body, tube, Transform3D(Basis(), CENTRE))
	_standing_body.set_meta(&"fade", _frame)
	_down_body = TownKit.body(_deck, Car.LAYER_SCENERY)
	_down_body.set_meta(&"surface", &"rubble")
	TownKit.bank_wall(_line, PackedVector2Array(FUNNEL), _down_body)
	for id: String in SHAFT:
		var at := _shaft_rest(id)
		TownKit.add_shape(_down_body, TownKit.box(Vector3(3.4, 3.0, 3.4)), Transform3D(Basis(), at.origin))


## Crushed concrete: the rubble everyone uses, with the brick washed out of it.
static func _grit() -> ShaderMaterial:
	var m := MatLib.get_material(&"rubble").duplicate() as ShaderMaterial
	m.set_shader_parameter(&"tint", Color(0.72, 0.92, 1.0))
	return m


func _shaft_rest(id: String) -> Transform3D:
	var r: Array = SHAFT[id]
	var p := _line.point(r[0], r[1])
	p.y = r[2]
	return Transform3D(Basis.from_euler(r[3]), p)


## The slab under the rubble has moved: put everything back on it.
func refresh() -> void:
	if _deck:
		_pose(_posed)


func _pose(t: float) -> void:
	_posed = t
	_live = _live or (t > 0.0 and t < FALL)
	var lean: float = [0.0, 0.012, 0.032][2 if t > 0.0 else _stage]
	var k := clampf((t - LETS_GO) / (BREAKS - LETS_GO), 0.0, 1.0)
	var fall := lean + 0.05 * smoothstep(0.0, LETS_GO, t) + 1.42 * k * k * k
	_deck.transform = _map.slab.panels[2].transform
	for i in _frame.names.size():
		_frame.place(i, _chunk_at(_frame.names[i], _frame.homes[i], fall, t))
	for i in _spill_rest.size():
		var s: Array = _spill_rest[i]
		if t < s[2]:
			_spill.hide_chunk(i)
			continue
		var rest := _map.slab.carry(s[0])
		var u := clampf((t - s[2]) / s[3], 0.0, 1.0)
		var spin := Basis(Vector3(sin(i), 0.4, cos(i)).normalized(), (1.0 - u) * 4.0)
		_spill.place(i, Transform3D(spin * rest.basis, TownKit.arc(s[1], rest.origin, u, s[3], 12.0)))
	for i in _wall.size():
		var w: Array = _wall[i]
		var u := clampf((t - BREAKS + 0.1 - 0.03 * i) / 0.35, 0.0, 1.0)
		var turn := (w[1] as Transform3D).interpolate_with(w[2], u * u)
		w[0].transform = _map.slab.carry(turn)
	_heap.visible = t > BREAKS + 0.35
	_heap.scale.y = clampf((t - BREAKS - 0.35) / 0.4, 0.02, 1.0)
	_bits.visible = t > 0.0
	_tumble.set_shader_parameter(&"clock", t)
	_pose_knocked(t)


func _chunk_at(id: String, home: Transform3D, fall: float, t: float) -> Transform3D:
	var foot := CENTRE + Vector3.UP * 0.6
	var tipped := Basis(Vector3.BACK, fall)
	if SHAFT.has(id):
		var on := Transform3D(tipped, foot + tipped * (home.origin - foot))
		if t <= BREAKS:
			return on
		var late := 0.04 * float(id.length())
		var rest := _map.slab.carry(_shaft_rest(id))
		var u := clampf((t - BREAKS - late) / 0.95, 0.0, 1.0)
		var q := on.basis.get_rotation_quaternion().slerp(
			rest.basis.get_rotation_quaternion(), smoothstep(0.0, 1.0, u)
		)
		return Transform3D(Basis(q), TownKit.arc(on.origin, rest.origin, u, 0.95, 6.0))
	if id.begins_with("core"):
		var part := Basis(Vector3.BACK, minf(fall, 0.09) * (1.0 if id == "core_2" else 0.4))
		return Transform3D(part, CENTRE + part * (home.origin - CENTRE))
	var n := int(id.get_slice("_", 1))
	var out := home.origin - CENTRE
	out.y = 0.0
	out = out.normalized()
	var axis := Vector3.UP.cross(out)
	if id.begins_with("post"):
		var u := clampf((t - LETS_GO - 0.55 - 0.05 * n) / 1.4, 0.0, 1.0)
		var turn := Basis(axis, 1.5 * u * u + lean_of(t) * 0.5)
		return Transform3D(turn, home.origin)
	# Rings: the top turn goes first and stacks on the lower one.
	var upper := n < 12
	var jitter := fposmod(n * 0.618, 1.0)
	var floor_y := TopDeck.STREET + (1.6 if upper else 0.35) + jitter * 0.7
	var start := LETS_GO + 0.25 + (0.0 if upper else 0.35) + jitter * 0.3
	var seconds := sqrt(2.0 * maxf(home.origin.y - floor_y, 0.3) / 13.0)
	var u := clampf((t - start) / seconds, 0.0, 1.0)
	var spread := out * (0.6 + 2.6 * jitter) * u
	var tilt := Basis(axis, (jitter - 0.35) * 0.75 * u) * Basis(Vector3.UP, (jitter - 0.5) * 0.5 * u)
	var p := home.origin + spread
	p.y = lerpf(home.origin.y, floor_y, u * u) - (lean_of(t) * 3.0 * jitter if upper and u == 0.0 else 0.0)
	return Transform3D(tilt, p)


func lean_of(t: float) -> float:
	return [0.0, 0.012, 0.032][2 if t > 0.0 else _stage]


func _show_cracks(stage: int) -> void:
	_stage = stage
	_pose(0.0)


func _hazards(t: float) -> Array[Hazard]:
	var out: Array[Hazard] = []
	if t < BREAKS - 0.05 or t > BREAKS + 0.95:
		return out
	var s := 175.0
	while s < 191.0:
		var at := _line.point(s, 5.4) + Vector3.UP * 1.0
		out.append(Hazard.new(Transform3D(Basis.looking_at(_line.tangent(s)), at), Vector3(3.4, 1.8, 2.2)))
		s += 4.0
	return out


func impacts() -> Array:
	var deck := _line.point(181.0, 8.0) + Vector3.UP * 0.8
	return [
		[LETS_GO + 1.2, CENTRE + Vector3(0, TopDeck.STREET + 3.0, 6), 0.55],
		[BREAKS, deck, 1.0],
		[BREAKS + 0.8, _line.point(182.0, 4.5) + Vector3.UP * 0.6, 0.5],
	]


func _set_down(down: bool) -> void:
	_start_clock(down)
	TownKit.enable(_standing_body, not down)
	TownKit.enable(_wall_body, not down)
	TownKit.enable(_down_body, down)


func _dust(at: Vector3, size: float, amount: int) -> void:
	Fx.dust(get_parent(), at, size, Color(0.64, 0.61, 0.56, 0.45), amount)


func _on_cracked(piece: int, stage: int) -> void:
	if piece == index:
		for a in 4:
			_dust(CENTRE + Vector3(cos(a * 1.57), 0.3, sin(a * 1.57)) * 3.0, 0.8 + 0.3 * stage, 8)


func _on_falling(piece: int) -> void:
	if piece == index:
		_dust(CENTRE + Vector3.UP, 1.8, 14)


func _on_impact(piece: int, at: Vector3, strength: float) -> void:
	if piece != index:
		return
	_dust(at, 1.0 + strength, 14)
	if at.y < TopDeck.FLOOR:
		for a in 6:
			_dust(at + Vector3(cos(a * 1.05), 0, sin(a * 1.05)) * 9.0, 2.4, 12)
