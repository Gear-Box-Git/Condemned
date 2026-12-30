class_name IcePond
extends FairPiece
## Piece C. The road crosses a frozen pond. Once it breaks there are two lanes of loose
## sheets beside a shelf of firm ice along the village shore. A sheet carries one car and
## goes under behind it; the shelf always holds. The sheets float back up for each round.

## Half the length of the crossing, and how far the pond reaches past the road.
const HALF := 10.6
const WIDE := 9.6
const ROWS := 4
## Edges between the two lanes of sheets and the shelf, metres right of the line.
const LANES := [-6.0, -1.9, 2.1]
const SHELF_TO := 6.0
const THICK := 0.42
const WATER := -0.3
const BREAKS := 0.9
const FALL := 3.4
## A sheet is steady this long after its car has gone, or after the first touch if it stops.
const HOLDS := 0.35
const HOLDS_STOPPED := 1.3
const UNDER := 0.55

var centre_s := 0.0
## On a computer that joined a networked match the host says which sheets go.
var replica := false
## [lane, row, body, art, middle, seconds since touched (-1 not yet), seconds sinking (-1 not)]
var sheets: Array = []

var _line: TrackLine
var _at := Transform3D.IDENTITY
var _ice: ShaderMaterial
var _firm: ShaderMaterial
var _water: ShaderMaterial
var _loose: Array = []
var _whole: StaticBody3D
var _shelf: StaticBody3D
var _claims := {}
var _time := 0.0


## Metres outside the pond (negative inside) for a point in its own frame: x along the
## road, z to the right of it.
static func outline(p: Vector3) -> float:
	var past := maxf(absf(p.z) - 6.2, 0.0) / (WIDE - 6.2)
	if past >= 1.0:
		return maxf(absf(p.z) - WIDE, 0.0) + maxf(absf(p.x) - HALF * 0.5, 0.0) + 0.3
	var reach := HALF * sqrt(1.0 - past * past)
	reach += 0.5 * past * sin(p.x * 0.9 + p.z * 1.7)
	return absf(p.x) - reach


func setup(map: GameMap, s: float) -> void:
	index = 2
	title = "Frozen pond"
	fall_seconds = FALL
	_line = map.routes.main
	centre_s = s
	_at = frame(_line, s)
	badge_standing = _at * Vector3(0, 2.6, 0)
	badge_down = _at * Vector3(0, 2.6, 0)
	for i in 28:
		var way := Vector3(cos(TAU * i / 28.0), 0, sin(TAU * i / 28.0))
		var r := 0.0
		while r < 14.0 and outline(way * r) < 0.0:
			r += 0.25
		var p := _at * (way * r)
		landing_zone.append(Vector2(p.x, p.z))
	var over := map.routes.add_stretch(s - HALF - 2.0, s + HALF + 1.0, 4)
	over.lat_min = LANES[2]
	# Dawdling on thin ice is how to end up under it.
	over.speed_min = 17.0
	_build_art()
	_build_bodies()
	Bus.piece_impact.connect(_on_impact)
	Bus.piece_cracked.connect(_on_cracked)


## Origin on the line at s, x along the road, z to its right.
static func frame(line: TrackLine, s: float) -> Transform3D:
	var t := line.tangent(s)
	t.y = 0.0
	t = t.normalized()
	return Transform3D(Basis(t, Vector3.UP, t.cross(Vector3.UP)), line.point(s) * Vector3(1, 0, 1))


func _build_art() -> void:
	_ice = ShaderMaterial.new()
	_ice.shader = load("res://maps/whiteout/ice.gdshader")
	_water = ShaderMaterial.new()
	_water.shader = load("res://maps/whiteout/water.gdshader")
	for m: ShaderMaterial in [_ice, _water]:
		m.set_shader_parameter(&"grime_tex", load("res://assets/textures/grime.webp"))
	_ice.set_shader_parameter(&"ice_tex", load("res://assets/textures/ice_d.webp"))
	_ice.set_shader_parameter(&"normal_tex", load("res://assets/textures/snow_n.webp"))
	# Wind-blown snow on the shelf tells drivers which part to trust.
	_firm = _ice.duplicate()
	var pool := TownKit.place(self, _pool_mesh(), _at.translated_local(Vector3.UP * WATER), _water)
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# A net of corners, pushed about a little, so neighbouring sheets always match.
	var rows: Array = []
	for i in ROWS + 1:
		rows.append(-HALF + 2.0 * HALF * i / ROWS)
	for lane in 2:
		for row in ROWS:
			_add_sheet(lane, row, rows)
	TownKit.place(self, _slab_mesh(_rect(LANES[2], SHELF_TO, rows[0], rows[ROWS]), Vector3.ZERO), _at, _firm)
	# Beyond the road the ice only has to look the part: it breaks small and drifts.
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for side: float in [-1.0, 1.0]:
		for i in 5:
			var x0 := -HALF + 2.0 * HALF * i / 5.0
			var x1 := x0 + 2.0 * HALF / 5.0
			var shape := _rect(6.0, WIDE + 0.4, x0, x1) if side > 0.0 else _rect(-WIDE - 0.4, -6.0, x0, x1)
			for k in shape.size():
				var past := clampf((absf(shape[k].y) - 6.2) / (WIDE - 6.2), 0.0, 0.97)
				var reach := HALF * sqrt(1.0 - past * past) + 0.5
				shape[k].x = clampf(shape[k].x, -reach, reach)
			var mid := Vector3((x0 + x1) * 0.5, 0, side * 7.9)
			var art := TownKit.place(self, _slab_mesh(shape, mid), _at.translated_local(mid), _ice)
			var to := mid + Vector3(rng.randf_range(-0.6, 0.6), 0, side * rng.randf_range(0.2, 0.7))
			_loose.append([art, mid, to, rng.randf_range(0.5, 0.78), rng.randf_range(-0.5, 0.5), rng.randf() * TAU])


func _add_sheet(lane: int, row: int, rows: Array) -> void:
	var from: float = LANES[lane]
	var to: float = LANES[lane + 1]
	var shape := _rect(from, to, rows[row], rows[row + 1])
	var mid := Vector3((rows[row] + rows[row + 1]) * 0.5, 0, (from + to) * 0.5)
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	body.collision_layer = 0
	body.collision_mask = 0
	body.set_meta(&"surface", &"ice")
	body.set_meta(&"slick", Whiteout.ICE_SLICK)
	add_child(body)
	body.transform = _at.translated_local(mid)
	var size := Vector3(2.0 * HALF / ROWS, THICK, to - from)
	TownKit.add_shape(body, TownKit.box(size), Transform3D(Basis(), Vector3.DOWN * THICK * 0.5))
	var art := TownKit.place(self, _slab_mesh(shape, mid), _at.translated_local(mid), _ice)
	sheets.append([lane, row, body, art, mid, -1.0, -1.0])


## The water, a little wider than the pond so its rim is under the snow of the shore. A plain
## rectangle would show at its corners, where the ground dips.
static func _pool_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var rim: Array[Vector3] = []
	for i in 48:
		var way := Vector3(cos(TAU * i / 48.0), 0, sin(TAU * i / 48.0))
		var r := 4.0
		while r < 14.0 and outline(way * r) < 0.0:
			r += 0.1
		rim.append(way * (r + 0.5))
	for i in 48:
		for p: Vector3 in [Vector3.ZERO, rim[i], rim[(i + 1) % 48]]:
			st.set_uv(Vector2(p.x, p.z))
			st.add_vertex(p)
	st.generate_tangents()
	return st.commit()


## Outline of the ice between two lanes and two rows as (along, across), wandering in a way
## that depends only on where it is.
static func _rect(z0: float, z1: float, x0: float, x1: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var corner: Array[Vector2] = [Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)]
	for i in 4:
		var a := corner[i]
		var b := corner[(i + 1) % 4]
		var n := maxi(int(roundf(a.distance_to(b) / 0.75)), 1)
		for k in n:
			var p := a.lerp(b, k / float(n))
			# Ends of the crossing stay straight, under the snow of the bank.
			var free := 0.0 if absf(p.x) > HALF - 0.1 else 1.0
			var push := Vector2(
				sin(p.y * 2.3 + p.x * 0.7) + 0.6 * sin(p.y * 5.1 + 1.0),
				sin(p.x * 2.1 + p.y * 0.9) + 0.6 * sin(p.x * 4.7)
			)
			out.append(p + push * 0.27 * free)
	return out


## A slab with a broken side. The rim carries the crack lines.
static func _slab_mesh(shape: PackedVector2Array, mid: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := shape.size()
	var centre := Vector2.ZERO
	for p in shape:
		centre += p / n
	var rim: Array[PackedVector2Array] = [shape, PackedVector2Array(), PackedVector2Array()]
	for k: float in [0.6, 1.4]:
		for p in shape:
			var to := centre - p
			rim[1 if k < 1.0 else 2].append(p + to.normalized() * minf(k, to.length() * 0.8))
	var put := func(p: Vector2, y: float, red: float, top: float, normal: Vector3) -> void:
		st.set_color(Color(red, top, 0.0))
		st.set_uv(p if top > 0.5 else Vector2(p.x + p.y, y * 3.0))
		st.set_normal(normal)
		st.add_vertex(Vector3(p.x - mid.x, y, p.y - mid.z))
	for i in n:
		var j := (i + 1) % n
		for r in 2:
			var red := [0.0, 0.6, 1.4]
			var q := [rim[r][i], rim[r][j], rim[r + 1][j], rim[r + 1][i]]
			for v: int in [0, 1, 2, 0, 2, 3]:
				put.call(q[v], 0.0, red[r + (1 if v > 1 else 0)], 1.0, Vector3.UP)
		for v: Vector2 in [rim[2][i], rim[2][j], centre]:
			put.call(v, 0.0, 1.4, 1.0, Vector3.UP)
		var a := shape[i]
		var b := shape[j]
		var out := Vector3(b.y - a.y, 0, a.x - b.x).normalized()
		var under_a := a.lerp(centre, 0.03)
		var under_b := b.lerp(centre, 0.03)
		for v: Array in [
			[a, 0.0], [under_a, -THICK], [under_b, -THICK], [a, 0.0], [under_b, -THICK], [b, 0.0]
		]:
			put.call(v[0], v[1], 1.0, 0.0, out)
	st.generate_tangents()
	return st.commit()


func _build_bodies() -> void:
	_whole = _plate(-SHELF_TO, SHELF_TO)
	_shelf = _plate(LANES[2], SHELF_TO)


func _plate(from: float, to: float) -> StaticBody3D:
	var body := TownKit.body(self, Car.LAYER_GROUND)
	body.set_meta(&"surface", &"ice")
	body.set_meta(&"slick", Whiteout.ICE_SLICK)
	var at := _at.translated_local(Vector3(0, -THICK * 0.5, (from + to) * 0.5))
	TownKit.add_shape(body, TownKit.box(Vector3(HALF * 2.0 + 0.3, THICK, to - from)), at)
	return body


func _show_cracks(stage: int) -> void:
	_ice.set_shader_parameter(&"cracked", float(stage))
	_firm.set_shader_parameter(&"cracked", float(stage) * 0.5)


func _pose(t: float) -> void:
	if t > 0.0:
		_ice.set_shader_parameter(&"cracked", 2.0)
	_firm.set_shader_parameter(&"snowy", lerpf(0.25, 0.95, smoothstep(BREAKS, FALL, t)))
	var free := smoothstep(BREAKS - 0.1, BREAKS + 0.5, t)
	# Everything heaves as the swell runs through, and settles.
	var since := maxf(t - BREAKS, 0.0)
	var swell := 0.55 * exp(-since * 1.5) * minf(since * 6.0, 1.0)
	_water.set_shader_parameter(&"rough_water", clampf(swell * 2.0, 0.0, 1.0) if t < FALL else 0.0)
	for sheet: Array in sheets:
		var mid: Vector3 = sheet[4]
		var phase := mid.x * 0.55 + mid.z * 0.4 - since * 9.0
		var y := swell * sin(phase)
		var tip := Basis(Vector3.BACK, swell * 0.34 * cos(phase)) * Basis(Vector3.RIGHT, swell * 0.22 * cos(phase + 1.3))
		var art: Node3D = sheet[3]
		var small := Basis.from_scale(Vector3(1.0 - 0.055 * free, 1.0, 1.0 - 0.065 * free))
		art.transform = _at * Transform3D(tip * small, mid + Vector3.UP * y)
		(sheet[2] as Node3D).transform = _at.translated_local(mid)
	for l: Array in _loose:
		var k := smoothstep(BREAKS, FALL, t)
		var phase: float = l[5]
		var y := swell * sin(phase - since * 8.0) * 1.4 - 0.13 * free
		var turn := Basis(Vector3.UP, l[4] * k) * Basis(Vector3.RIGHT, swell * 0.5 * cos(phase - since * 8.0))
		var small := Basis.from_scale(Vector3(lerpf(1.0, l[3], free), 1.0, lerpf(1.0, l[3], free)))
		l[0].transform = _at * Transform3D(turn * small, (l[1] as Vector3).lerp(l[2], k) + Vector3.UP * y)


func _hazards(t: float) -> Array[Hazard]:
	var out: Array[Hazard] = []
	if t > BREAKS and t < BREAKS + 0.9:
		out.append(Hazard.new(_at.translated_local(Vector3.UP * 0.6), Vector3(HALF - 1.0, 1.6, 6.4)))
	return out


func impacts() -> Array:
	return [
		[0.15, _at * Vector3(-6, 0.2, 2), 0.35],
		[BREAKS, _at * Vector3(0, 0.2, 0), 1.0],
		[BREAKS + 0.7, _at * Vector3(5, 0.2, -4), 0.45],
	]


func _set_down(down: bool) -> void:
	TownKit.enable(_whole, not down)
	TownKit.enable(_shelf, down)
	refloat()


## Every sheet back at the surface and fresh.
func refloat() -> void:
	_claims.clear()
	_time = 0.0
	for sheet: Array in sheets:
		sheet[5] = -1.0
		sheet[6] = -1.0
		(sheet[2] as CollisionObject3D).collision_layer = Car.LAYER_GROUND if state == State.DOWN else 0
	if state == State.DOWN:
		_pose(FALL)


func _process(_dt: float) -> void:
	pass


func _physics_process(dt: float) -> void:
	super(dt)
	if state != State.DOWN:
		return
	_time += dt
	var cars := get_tree().get_nodes_in_group(&"cars")
	for sheet: Array in sheets:
		_float(sheet, cars, dt)


func _float(sheet: Array, cars: Array, dt: float) -> void:
	var mid: Vector3 = sheet[4]
	var loaded := false
	var lean := Vector2.ZERO
	if sheet[6] < 0.0:
		for car: Car in cars:
			var p := _at.affine_inverse() * car.global_position - mid
			# A wheel over the edge counts: the box is a little smaller than the car needs.
			if absf(p.x) < HALF / ROWS + 0.9 and absf(p.z) < 2.0 + 0.45 and p.y < 0.5 and p.y > -0.8 and not car.freeze:
				loaded = true
				lean = Vector2(p.x, p.z)
	if loaded and sheet[5] < 0.0 and not replica:
		_load(sheet)
	if sheet[5] >= 0.0 and sheet[6] < 0.0:
		sheet[5] += dt
		sheet[7] = 0.0 if loaded else sheet[7] + dt
		if (sheet[7] > HOLDS or sheet[5] > HOLDS_STOPPED) and not replica:
			_sink(sheet)
	var body: AnimatableBody3D = sheet[2]
	var art: Node3D = sheet[3]
	var y := 0.012 * sin(_time * 1.4 + mid.x) - (0.05 if loaded else 0.0)
	var tip := Basis(Vector3.BACK, -lean.x * 0.012) * Basis(Vector3.RIGHT, lean.y * 0.014)
	if sheet[6] >= 0.0:
		sheet[6] += dt
		var k: float = sheet[6] / UNDER
		y -= 0.6 * k * k
		tip = Basis(Vector3.BACK, 0.16 * minf(k, 2.2) * (1.0 if int(sheet[1]) % 2 else -1.0)) * tip
		if y < -2.6:
			y = -2.6
		body.collision_layer = 0 if y < -0.8 else Car.LAYER_GROUND
		body.transform = _at.translated_local(mid + Vector3.UP * maxf(y, -2.6))
	art.transform = _at * Transform3D(tip * Basis.from_scale(Vector3(0.945, 1.0, 0.935)), mid + Vector3.UP * y)


func _load(sheet: Array) -> void:
	sheet[5] = 0.0
	sheet.resize(8)
	sheet[7] = 0.0
	Sfx.play(&"ice_crack", _at * (sheet[4] as Vector3), 0.35)


func _sink(sheet: Array) -> void:
	sheet[6] = 0.0
	Fx.splash(get_parent(), _at * (sheet[4] as Vector3), Color(0.75, 0.88, 0.95), 14)


## Per sheet: 0 fresh, 1 carrying or used, 2 going under.
func stages() -> Array:
	return sheets.map(func(x: Array) -> int: return int(x[5] >= 0.0) + int(x[6] >= 0.0))


func set_stages(now: Array) -> void:
	for i in mini(now.size(), sheets.size()):
		if now[i] >= 1 and sheets[i][5] < 0.0:
			_load(sheets[i])
		if now[i] >= 2 and sheets[i][6] < 0.0:
			_sink(sheets[i])


## True while no sheet of a lane has been driven on.
func is_fresh(lane: int) -> bool:
	return not sheets.any(func(x: Array) -> bool: return x[0] == lane and x[5] >= 0.0)


## What one driver can use of the crossing, as anyone could see from behind the wheel: the
## firm shelf, or a lane whose sheets are all afloat and that nobody ahead is making for.
func lane_for(car: Car) -> Vector2:
	var here := _line.delta(centre_s, car.spot.s)
	var lat := car.spot.lateral
	if here > -HALF - 1.0:
		_claims.erase(car.player)
		if here < HALF + 1.0:
			for lane in 2:
				if lat > LANES[lane] - 1.0 and lat < LANES[lane + 1]:
					return Vector2(LANES[lane], LANES[lane + 1])
			return Vector2(LANES[2], SHELF_TO)
	elif _claims.has(car.player):
		var kept: int = _claims[car.player]
		if kept == 2 or is_fresh(kept) or here > -HALF - 9.0:
			return _lane(kept)
		_claims.erase(car.player)
	if here > HALF:
		return Vector2(-SHELF_TO, SHELF_TO)
	var pick := 2
	var best := absf(lat - 4.0) + 1.0
	for lane in 2:
		var away := absf(lat - (LANES[lane] + LANES[lane + 1]) * 0.5)
		if is_fresh(lane) and not _claims.values().has(lane) and away < best:
			best = away
			pick = lane
	if here > -HALF - 26.0:
		_claims[car.player] = pick
	return _lane(pick)


func _lane(i: int) -> Vector2:
	return Vector2(LANES[i], LANES[i + 1] if i < 2 else SHELF_TO)


func _spray(at: Vector3, amount: int) -> void:
	Fx.splash(get_parent(), at, Color(0.8, 0.9, 0.96), amount)


func _on_cracked(piece: int, stage: int) -> void:
	if piece == index:
		for i in 3 * stage:
			Fx.crumbs(get_parent(), _at * Vector3(-8.0 + 16.0 * i / (3.0 * stage), 0.1, 3.0 * sin(i * 2.4)), Vector3.UP, 5, 0.07)


func _on_impact(piece: int, at: Vector3, strength: float) -> void:
	if piece != index:
		return
	_spray(at, int(18 * strength))
	if strength > 0.9:
		for i in 12:
			_spray(_at * Vector3(-9.0 + 1.6 * i, 0.1, 7.0 * sin(i * 2.1)), 16)
