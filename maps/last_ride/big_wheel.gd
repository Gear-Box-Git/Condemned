class_name BigWheel
extends FairPiece
## Piece A. The big wheel drops off its stand, rolls through the crossing, leans and lies
## down over the lower right bend, propped on its hub and its cabins. The road under it is
## a slalom between cabins: a wide gap on the inside, a tight one outside.

const RADIUS := 18.0
const PIVOT := 15.0
const HALF := 1.45
const AXLE := 4.3
const STAND := Vector3(-50, 0, 0)
const HUB_HEIGHT := 21.5
## Where the rim last touches the ground, and which way from there the hub lands.
const LAST_TOUCH := Vector3(55, 0, 0)
const FINAL_LEAN := 1.51
const DROP := 0.8
const LEAN_FROM := 5.3
const LANDS := 8.3
const FALL := 9.1
## Turn of the wheel while it stands, so its cabins end up where REST wants them.
const FIRST_TURN := -0.1885
## Turn of the wheel once it is down.
const FINAL_TURN := FIRST_TURN - (LAST_TOUCH.x - STAND.x) / RADIUS
## Where each cabin ends up: degrees round the hub (0 is +X, 90 is +Z), metres from it,
## lean, colour. They line the road at 45 to 82 metres into the lap.
const REST := [
	[15.0, 17.0, Vector2(0.10, -0.06)],
	[45.0, 17.4, Vector2(-0.12, 0.2)],
	[75.0, 16.6, Vector2(0.16, 0.1)],
	[105.0, 17.2, Vector2(-0.2, -0.1)],
	[135.0, 17.3, Vector2(0.05, 0.12)],
	[165.0, 11.2, Vector2(-0.3, 0.2)],
	[195.0, 15.6, Vector2(0.25, 0.3)],
	[225.0, 16.0, Vector2(0.4, -0.2)],
	[255.0, 15.0, Vector2(-0.35, 0.1)],
	[285.0, 15.8, Vector2(0.2, 0.42)],
	[315.0, 15.2, Vector2(-0.1, -0.4)],
	[345.0, 12.6, Vector2(0.3, 0.1)]
]
const COLOURS := ["yellow", "red", "teal", "blue"]
## Metres of lap the wheel covers, and the stretches between its cabins.
const LANES := [[45.0, 60.0, 0.15], [60.0, 76.0, 4.0], [76.0, 91.0, 0.4]]

var _wheel: MeshInstance3D
var _bent: MeshInstance3D
var _stand: MeshInstance3D
var _stand_bent: MeshInstance3D
var _spall: Node3D
var _cabins: Array[MeshInstance3D] = []
var _rest: Array[Transform3D] = []
var _standing_body: StaticBody3D
var _down_body: StaticBody3D
var _travel := PackedFloat32Array()
var _leans := PackedFloat32Array()


func setup(map: GameMap) -> void:
	index = 0
	title = "Big wheel"
	fall_seconds = FALL
	badge_standing = STAND + Vector3.UP * HUB_HEIGHT
	badge_down = _hub_rest() + Vector3.UP * 3.0
	var hub := _hub_rest()
	for i in 28:
		var a := TAU * i / 28.0
		landing_zone.append(Vector2(hub.x, hub.z) + Vector2.from_angle(a) * (RADIUS + 0.8))
	path_zone = PackedVector2Array([Vector2(-52, -2.6), Vector2(42, -2.6), Vector2(42, 2.6), Vector2(-52, 2.6)])
	for l: Array in LANES:
		map.routes.add_stretch(l[0], l[1], 1).lat_max = l[2]
	_make_tables()
	_build_art()
	_build_bodies()
	Bus.piece_impact.connect(_on_impact)
	Bus.piece_falling.connect(_on_falling)
	Bus.piece_cracked.connect(_on_cracked)


## Distance rolled and lean, stepped once so every fall reads the same numbers.
func _make_tables() -> void:
	var dt := 0.02
	var x := 0.0
	var a := 0.045
	var w := 0.0
	var raw := PackedFloat32Array()
	for i in int(FALL / dt) + 2:
		var t := i * dt
		var pace := (
			smoothstep(0.5, 3.2, t) * (1.0 - 0.72 * smoothstep(5.0, 7.2, t)) * (1.0 - smoothstep(7.0, LANDS, t))
		)
		x += pace * dt
		_travel.append(x)
		if t >= LEAN_FROM:
			w += 1.25 * sin(a) * dt
			a += w * dt
			raw.append(a)
	for i in _travel.size():
		_travel[i] *= (LAST_TOUCH.x - STAND.x) / x
	# Stretch the lean so it is all but flat exactly when it lands.
	var end := 0
	while end < raw.size() - 1 and raw[end] < FINAL_LEAN:
		end += 1
	for i in 101:
		var f := i / 100.0 * end
		var k := mini(int(f), raw.size() - 2)
		_leans.append(lerpf(raw[k], raw[k + 1], f - k) - 0.045 * (1.0 - i / 100.0))


func _hub_rest() -> Vector3:
	return LAST_TOUCH + Vector3(0, AXLE * sin(FINAL_LEAN) + 0.1, RADIUS)


func rolled(t: float) -> float:
	var f := clampf(t, 0.0, FALL) / 0.02
	var k := mini(int(f), _travel.size() - 2)
	return lerpf(_travel[k], _travel[k + 1], f - k)


func lean_at(t: float) -> float:
	if t < LEAN_FROM:
		return 0.02 * sin(t * 2.6) * smoothstep(0.6, 2.0, t)
	var f := clampf((t - LEAN_FROM) / (LANDS - LEAN_FROM), 0.0, 1.0) * 100.0
	var k := mini(int(f), 99)
	var start := 0.02 * sin(LEAN_FROM * 2.6) * (1.0 - smoothstep(0.0, 25.0, f))
	return minf(lerpf(_leans[k], _leans[k + 1], f - k) + start, FINAL_LEAN)


## Frame of the wheel at t: hub, axle along Z, spokes turned by the distance rolled.
func frame_at(t: float) -> Transform3D:
	if t <= 0.0:
		var sag: float = [0.0, 0.012, 0.035][_stage]
		var lean := Basis(Vector3.RIGHT, sag) * Basis(Vector3.BACK, FIRST_TURN)
		return Transform3D(lean, STAND + Vector3(0, HUB_HEIGHT - sag * 8.0, 0))
	var x := rolled(t)
	var a := lean_at(t)
	var hub := Vector3(STAND.x + x, 0, 0)
	# Down off the saddle, one low bounce, then rolling.
	var high := HUB_HEIGHT - 3.5 * minf(t / DROP, 1.0) ** 2
	if t > DROP:
		high += 0.5 * maxf(sin((t - DROP) / 0.5 * PI), 0.0) * float(t < DROP + 0.5)
	high -= RADIUS
	# Past eighty degrees it rests on the end of its axle, not its rim.
	hub.y = maxf(RADIUS * cos(a) + high, AXLE * sin(a) + 0.1)
	hub.z = RADIUS * sin(a) if t < LANDS else RADIUS
	hub.z = lerpf(hub.z, RADIUS, smoothstep(LANDS - 0.4, LANDS, t))
	# It rocks once on its cabins.
	if t > LANDS:
		var u := (t - LANDS) / (FALL - LANDS)
		a -= 0.03 * sin(u * PI * 2.0) * (1.0 - u)
	return Transform3D(Basis(Vector3.RIGHT, a) * Basis(Vector3.BACK, FIRST_TURN - x / RADIUS), hub)


func reaches(p: Vector3) -> float:
	if absf(p.z) < 3.0 and p.x > STAND.x - 3.0 and p.x < LAST_TOUCH.x:
		var t := DROP
		while t < LANDS and STAND.x + rolled(t) < p.x - 2.0:
			t += 0.05
		return t
	var hub := _hub_rest()
	var flat := Vector2(p.x - hub.x, p.z - hub.z).length()
	return LANDS - 0.12 if flat < RADIUS + 1.0 else INF


func _build_art() -> void:
	_wheel = TownKit.place(self, part("wheel", "wheel"), Transform3D.IDENTITY)
	_bent = TownKit.place(self, part("wheel", "wheel_bent"), Transform3D.IDENTITY)
	_bent.set_instance_shader_parameter(&"alive", 0.45)
	_stand = TownKit.place(self, part("wheel", "stand"), Transform3D(Basis(), STAND))
	_stand_bent = TownKit.place(self, part("wheel", "stand_bent"), Transform3D(Basis(), STAND))
	_stand_bent.set_instance_shader_parameter(&"alive", 0.4)
	for i in REST.size():
		var r: Array = REST[i]
		var a := deg_to_rad(r[0])
		var at := _hub_rest() + Vector3(cos(a), 0, sin(a)) * float(r[1])
		var tip: Vector2 = r[2]
		var turn := Basis.from_euler(Vector3(tip.x, i * 1.9, tip.y))
		at.y = 3.0 * turn.y.y - 0.12
		_rest.append(Transform3D(turn, at))
		var crushed := "_crushed" if absf(tip.x) + absf(tip.y) > 0.27 else ""
		var pair := [part("wheel", "cabin_" + COLOURS[i % 4]), part("wheel", "cabin_" + COLOURS[i % 4] + crushed)]
		var m := TownKit.place(self, pair[0], Transform3D.IDENTITY)
		m.set_meta(&"meshes", pair)
		_cabins.append(m)
	_tumble = TownKit.tumbling("painted_metal", Vector3(1.5, 1.35, 1.2))
	_bits = Node3D.new()
	add_child(_bits)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var lists := {"plank_3": [], "plank_1": []}
	var hub := _hub_rest()
	for i in 420:
		var a := rng.randf() * TAU
		var r := RADIUS + rng.randfn(-1.0, 2.6)
		var p := hub + Vector3(cos(a) * r, 0, sin(a) * r)
		p.y = 0.05
		var from := hub + Vector3(cos(a) * RADIUS, rng.randf_range(-0.5, 2.0), sin(a) * RADIUS)
		TownKit.add_bit(
			lists["plank_1" if i % 9 == 0 else "plank_3"],
			rng,
			p,
			from,
			LANDS - rng.randf() * 0.1,
			rng.randf_range(0.4, 0.9),
			0.7
		)
	for i in 160:  # shed along the way
		var t0 := rng.randf_range(0.7, 5.5)
		var from := (
			frame_at(t0) * Vector3(rng.randf_range(-14, 14), rng.randf_range(-14, 14), rng.randf_range(-1.4, 1.4))
		)
		var p := Vector3(from.x + rng.randf_range(0, 5), 0.05, rng.randfn(0.0, 3.4))
		TownKit.add_bit(lists["plank_3"], rng, p, from, t0, minf(sqrt(from.y / 7.0) + 0.1, 1.9), 0.6)
	for id: String in lists:
		TownKit.scatter(part("coaster", id), lists[id], _bits, _tumble)
	# Lumps knocked out of the plinth by the second charge.
	_spall = Node3D.new()
	add_child(_spall)
	var rubble := MatLib.get_material(&"concrete")
	for i in 26:
		var b := BoxMesh.new()
		b.size = Vector3(rng.randf_range(0.2, 0.7), rng.randf_range(0.15, 0.4), rng.randf_range(0.2, 0.6))
		var foot := Vector3(-7.2 if i % 2 else 7.2, 0, 6.0) + Vector3(rng.randfn(0.0, 1.0), 0, rng.randfn(1.4, 0.7))
		foot.y = 0.95 if absf(foot.z) < 7.2 and absf(foot.x) < 8.6 else 0.05
		var spin := Basis.from_euler(Vector3(rng.randf(), rng.randf() * 6.0, rng.randf()))
		TownKit.place(_spall, b, Transform3D(spin, STAND + foot), rubble)


func _build_bodies() -> void:
	var base := TownKit.body(self, Car.LAYER_SCENERY)
	TownKit.add_shape(base, TownKit.box(Vector3(17.5, 3.0, 14.6)), Transform3D(Basis(), STAND + Vector3.UP * 1.0))
	base.set_meta(&"fade", _stand)
	_standing_body = TownKit.body(self, Car.LAYER_SCENERY)
	_down_body = TownKit.body(self, Car.LAYER_SCENERY)
	for r in _rest:
		var tube := CylinderShape3D.new()
		tube.radius = 1.12
		tube.height = 3.2
		TownKit.add_shape(_down_body, tube, Transform3D(Basis(), Vector3(r.origin.x, 1.6, r.origin.z)))
	var post := CylinderShape3D.new()
	post.radius = 1.2
	post.height = 4.0
	TownKit.add_shape(_down_body, post, Transform3D(Basis(), _hub_rest() + Vector3.DOWN * 2.0))


func _pose(t: float) -> void:
	_live = _live or (t > 0.0 and t < FALL)
	var frame := frame_at(t)
	var hit := t >= LANDS
	_wheel.visible = not hit
	_bent.visible = hit
	_wheel.transform = frame
	_bent.transform = frame
	_wheel.set_instance_shader_parameter(&"alive", 0.62 if t > 0.0 else [1.0, 0.86, 0.62][_stage])
	_stand.visible = t < 0.35
	_stand_bent.visible = not _stand.visible
	_spall.visible = _stage >= 2 or t > 0.0
	_bits.visible = t > 0.0
	_tumble.set_shader_parameter(&"clock", t)
	_pose_knocked(t)
	# Cabins hang from their axles, lag as it speeds up, and drop out when it lies down.
	var pace := (rolled(t + 0.1) - rolled(t - 0.1)) / 0.2
	var push := (rolled(t + 0.3) - 2.0 * rolled(t) + rolled(maxf(t - 0.3, 0.0))) / 0.09
	for i in _cabins.size():
		var a := deg_to_rad(REST[i][0]) - FINAL_TURN
		var pivot := frame * Vector3(cos(a) * PIVOT, sin(a) * PIVOT, 0)
		var swing := clampf(-push * 0.03, -0.5, 0.5) + sin(t * 3.1 + i) * 0.012 * pace
		if t <= 0.0:
			swing = 0.0 if _stage < 2 or i != 7 else 0.5
		var hang := Transform3D(Basis(Vector3.BACK, swing), pivot)
		var w := clampf((t - (LANDS - 0.45)) / 0.5, 0.0, 1.0)
		if w > 0.0:
			var rest := _rest[i]
			var q := hang.basis.get_rotation_quaternion().slerp(rest.basis.get_rotation_quaternion(), w)
			hang = Transform3D(Basis(q), hang.origin.lerp(rest.origin, w * w))
		_cabins[i].transform = hang
		var pair: Array = _cabins[i].get_meta(&"meshes")
		_cabins[i].mesh = pair[1 if hit else 0]
		_cabins[i].set_instance_shader_parameter(&"alive", 0.4 if hit else 1.0)


## Takes the wheel off its stand for good. The solo job has its own use for it.
func hand_over() -> void:
	for m: MeshInstance3D in [_wheel, _bent, _stand] + _cabins:
		m.hide()
	_stand_bent.show()


func _show_cracks(stage: int) -> void:
	_stage = stage
	_pose(0.0)


func _hazards(t: float) -> Array[Hazard]:
	var out: Array[Hazard] = []
	if t < 0.3 or t > LANDS + 0.1:
		return out
	var frame := frame_at(t)
	var a := lean_at(t)
	if a < 0.9:
		var lean := Transform3D(Basis(Vector3.RIGHT, a), frame.origin)
		out.append(Hazard.new(lean.translated_local(Vector3.DOWN * (RADIUS - 2.2)), Vector3(6.5, 2.4, 1.7)))
		return out
	# Lying down, five boxes make the disc. They reach the ground below the rim.
	var flat := Transform3D(Basis(Vector3.RIGHT, a), frame.origin).translated_local(Vector3.BACK * 1.6)
	for half: Vector2 in [
		Vector2(17.4, 4.6), Vector2(15.6, 9), Vector2(12.7, 12.7), Vector2(9, 15.6), Vector2(4.6, 17.4)
	]:
		out.append(Hazard.new(flat, Vector3(half.x, half.y, 2.6)))
	return out


func impacts() -> Array:
	var hub := _hub_rest()
	return [
		[DROP, STAND + Vector3(0, 0.3, 0), 0.7],
		[LANDS, hub + Vector3(0, -3.5, 10), 1.0],
		[LANDS + 0.3, hub + Vector3(0, -3.5, -14), 0.5],
	]


func _set_down(down: bool) -> void:
	_start_clock(down)
	TownKit.enable(_standing_body, not down)
	TownKit.enable(_down_body, down)


func _puff(at: Vector3, size: float, amount: int) -> void:
	Fx.dust(get_parent(), at, size, Color(0.50, 0.40, 0.34, 0.45), amount)


func _on_cracked(piece: int, stage: int) -> void:
	if piece == index:
		_puff(STAND + Vector3(7.2, 1.6, 6.0), 0.8 + stage * 0.3, 12)
		Fx.sparks(get_parent(), STAND + Vector3(0, HUB_HEIGHT, 4.6), 22)


func _on_falling(piece: int) -> void:
	if piece == index:
		Fx.sparks(get_parent(), STAND + Vector3(0, HUB_HEIGHT, 4.6), 30)


func _on_impact(piece: int, at: Vector3, strength: float) -> void:
	if piece != index:
		return
	if strength < 0.9:
		_puff(at, 1.5, 14)
		return
	var hub := _hub_rest()
	for i in 9:
		var a := TAU * i / 9.0
		_puff(Vector3(hub.x + cos(a) * 16.0, 0.4, hub.z + sin(a) * 16.0), 1.7, 10)
		if i % 3 == 0:
			Fx.sparks(get_parent(), Vector3(hub.x + cos(a) * 16.0, 1.0, hub.z + sin(a) * 16.0), 20)


## The roll is heard for as long as it lasts, louder and higher with speed.
func _rumble() -> void:
	var pace := 0.0
	if state == State.FALLING and _t > DROP and _t < LANDS:
		pace = clampf((rolled(_t + 0.1) - rolled(_t - 0.1)) / 0.2 / 22.0, 0.0, 1.0)
	Sfx.loop_on(_wheel, &"steel_roll", pace, 0.7 + 0.5 * pace)


# Seeing through it


## Drawn thin while anybody drives underneath, so the lattice never hides a car.
func _physics_process(dt: float) -> void:
	super(dt)
	_rumble()
	if state != State.DOWN:
		_bent.transparency = 0.0
		return
	var hub := _hub_rest()
	var goal := 0.0
	for car: Car in get_tree().get_nodes_in_group(&"cars"):
		if (
			not car.out
			and Vector2(car.global_position.x - hub.x, car.global_position.z - hub.z).length() < RADIUS + 3.0
		):
			goal = 0.45
	_bent.transparency = move_toward(_bent.transparency, goal, dt * 1.6)


## Where its cabins and hub stand once it is down.
func resting() -> PackedVector3Array:
	var out := PackedVector3Array([_hub_rest() * Vector3(1, 0, 1)])
	for r in _rest:
		out.append(r.origin * Vector3(1, 0, 1))
	return out
