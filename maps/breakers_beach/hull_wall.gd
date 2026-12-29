class_name HullWall
extends BeachPiece
## Piece B. Two plates cut out of the ship's side fold down onto the sand. The gap is a way
## out of the hull: up the drifted sand to the sill, then down the plates.

const FALL := 3.3
## Hinge line of the plates and how long they are.
const HINGE_Z := -2.6
const LONG := 9.7
## Seconds each plate starts at, and how long it takes to go down.
const PLATES := [["plate_a", 0.55, 1.75], ["plate_b", 0.25, 1.75]]
const HALF_LANE := 3.4
## Middle of the way out, in world x and z.
const LANE := [
	Vector2(-11, -15.6),
	Vector2(-3, -13.2),
	Vector2(5.5, -8.8),
	Vector2(13.5, -2.6),
	Vector2(21.5, 2.4),
	Vector2(31, 5.2),
	Vector2(44, 6),
	Vector2(60, 5.4),
	Vector2(74, 6.4),
	Vector2(85, 10.4),
	Vector2(92.5, 16.6),
	Vector2(96.2, 23),
	Vector2(96, 28.5)
]

var branch: RouteMap.Branch

var _plates: Array[MeshInstance3D] = []
var _cuts: MeshInstance3D
var _skirt: MeshInstance3D
var _standing_body: StaticBody3D
var _down_body: StaticBody3D
var _flat := 0.0


func setup(map: GameMap) -> void:
	index = 1
	title = "Hull wall"
	fall_seconds = FALL
	_flat = PI * 0.5 + asin((ShipHull.SILL - 0.1) / LONG)
	var points := PackedVector3Array()
	for p: Vector2 in LANE:
		points.append(Vector3(p.x, 0, p.y))
	branch = map.routes.add_branch(&"hull_side", points, HALF_LANE, 2)
	branch.speed = 20.0
	branch.appeal = 0.95
	badge_standing = Vector3((ShipHull.GAP.x + ShipHull.GAP.y) * 0.5, 8.5, HINGE_Z + 1.2)
	badge_down = Vector3(badge_standing.x, 6.5, HINGE_Z + 6.0)
	landing_zone = PackedVector2Array(
		[
			Vector2(ShipHull.GAP.x - 0.6, HINGE_Z),
			Vector2(ShipHull.GAP.y + 0.6, HINGE_Z),
			Vector2(ShipHull.GAP.y + 0.6, HINGE_Z + LONG + 0.8),
			Vector2(ShipHull.GAP.x - 0.6, HINGE_Z + LONG + 0.8)
		]
	)
	for i in 2:
		_plates.append(TownKit.place(self, art("ship", PLATES[i][0]), Transform3D.IDENTITY))
	_cuts = TownKit.place(self, art("ship", "cuts"), Transform3D(Basis(), ShipHull.AT))
	_cuts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_build_ramp()
	_build_scrap()
	Bus.piece_impact.connect(_on_impact)
	Bus.piece_falling.connect(_on_falling)
	Bus.piece_cracked.connect(_on_cracked)


## Top of the wreckage outside the hull: along the plates, with sand pushed up beside them.
static func ramp_height(x: float, z: float) -> float:
	var ends := (
		smoothstep(ShipHull.GAP.x - 3.4, ShipHull.GAP.x, x)
		* (1.0 - smoothstep(ShipHull.GAP.y, ShipHull.GAP.y + 3.8, x))
	)
	return (
		(
			(ShipHull.SILL + 0.04)
			* (
				1.0
				- smoothstep(0.0, 1.0, (z - HINGE_Z) / (LONG + 0.6)) * 0.35
				- 0.65 * clampf((z - HINGE_Z) / LONG, 0.0, 1.0)
			)
			* ends
		)
		- 0.06
	)


func _build_ramp() -> void:
	_standing_body = TownKit.body(self, Car.LAYER_SCENERY)
	var high := ShipHull.HEAD - ShipHull.SILL
	var wide := ShipHull.GAP.y - ShipHull.GAP.x
	TownKit.add_shape(
		_standing_body,
		TownKit.box(Vector3(wide, high, 0.5)),
		Transform3D(Basis(), Vector3(badge_standing.x, ShipHull.SILL + high * 0.5, HINGE_Z - 0.25))
	)
	_down_body = TownKit.body(self, Car.LAYER_GROUND)
	_down_body.set_meta(&"rough", true)
	_down_body.set_meta(&"surface", &"plates")
	var area := Rect2(ShipHull.GAP.x - 4.0, HINGE_Z - 0.5, wide + 8.4, LONG + 1.8)
	var top := ShipHull.surface(area, ramp_height, 1.0)
	TownKit.add_shape(_down_body, TownKit.trimesh(top))
	# Drawn a little lower, so the plates lie on the sand and not in it.
	_skirt = TownKit.place(self, top, Transform3D(Basis(), Vector3.DOWN * 0.16), dug_sand())


func _build_scrap() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 51
	var spots := PackedVector3Array()
	for i in 120:
		var p := Vector3(rng.randf_range(-3, 30), 0.05, rng.randf_range(-1.5, 12.0))
		if p.x > ShipHull.GAP.x and p.x < ShipHull.GAP.y and p.z < HINGE_Z + LONG:
			p.z += LONG
		spots.append(p)
	_throw_scrap(spots, AABB(Vector3(2, 3, -2), Vector3(22, 8, 2)), Vector2(0.3, 1.6), 52)


## Tilt of plate `i` at time t: a slow start, a slam, one small bounce.
func angle_at(i: int, t: float) -> float:
	var start: float = PLATES[i][1]
	var seconds: float = PLATES[i][2]
	var k := clampf((t - start) / seconds, 0.0, 1.0)
	var a := _flat * pow(k, 2.7)
	var after := t - start - seconds
	if after > 0.0:
		a -= 0.05 * absf(sin(after / 0.3 * PI)) * maxf(1.0 - after / 0.6, 0.0)
	return a


func _show_cracks(stage: int) -> void:
	_stage = stage
	_pose(0.0)


func _pose(t: float) -> void:
	_live = _live or (t > 0.0 and t < FALL)
	for i in 2:
		var lean: float = [0.0, 0.02, 0.06][_stage] * (1.0 if i == 0 else 0.7)
		var a := maxf(angle_at(i, t), lean)
		var x := lerpf(ShipHull.GAP.x, ShipHull.GAP.y, 0.25 + 0.5 * i)
		_plates[i].transform = Transform3D(
			Basis(Vector3.RIGHT, a) * Basis(Vector3.UP, 0.02 * (1 - 2 * i) * a), Vector3(x, ShipHull.SILL, HINGE_Z)
		)
	_cuts.visible = t <= 0.0 and _stage > 0
	_skirt.visible = t > 1.8
	_skirt.position.y = lerpf(-1.4, -0.16, smoothstep(1.8, 2.5, t))
	_bits.visible = t > 0.0
	_tumble.set_shader_parameter(&"clock", t)
	_pose_knocked(t)


func _hazards(t: float) -> Array[Hazard]:
	var out: Array[Hazard] = []
	for i in 2:
		var a := angle_at(i, t)
		if a > 0.5 and t < PLATES[i][1] + PLATES[i][2] + 0.1:
			var half := Vector3(5.4, LONG * 0.5, 0.6)
			out.append(Hazard.new(_plates[i].transform.translated_local(Vector3.UP * LONG * 0.5), half))
	return out


func impacts() -> Array:
	var y := 0.8
	return [
		[PLATES[1][1] + PLATES[1][2], Vector3(18.5, y, HINGE_Z + 6.0), 0.8],
		[PLATES[0][1] + PLATES[0][2], Vector3(7.5, y, HINGE_Z + 6.0), 0.9],
	]


func _set_down(down: bool) -> void:
	_start_clock(down)
	TownKit.enable(_standing_body, not down)
	TownKit.enable(_down_body, down)


func _on_cracked(piece: int, stage: int) -> void:
	if piece == index:
		for k in 3:
			var x := lerpf(ShipHull.GAP.x, ShipHull.GAP.y, 0.5 * k)
			Fx.sparks(get_parent(), Vector3(x, 3.0 * stage, HINGE_Z + 0.3), 18)
		_puff(badge_standing + Vector3.DOWN * 6.0, 1.0, 10)


func _on_falling(piece: int) -> void:
	if piece == index:
		for k in 5:
			var x := lerpf(ShipHull.GAP.x, ShipHull.GAP.y, 0.25 * k)
			Fx.sparks(get_parent(), Vector3(x, ShipHull.HEAD, HINGE_Z + 0.3), 16)


func _on_impact(piece: int, at: Vector3, strength: float) -> void:
	if piece != index:
		return
	for k: float in [-4.5, 0.0, 4.5]:
		_puff(at + Vector3(k, 0, 2.5), 1.0 + strength, 11)
