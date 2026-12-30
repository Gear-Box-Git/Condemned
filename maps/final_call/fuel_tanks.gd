class_name FuelTanks
extends AirPiece
## Piece C. Three fuel tanks go up one after another. What was in them runs across the
## inside of the last bend and burns there for the rest of the match.

const FALL := 5.2
const TANKS := [Vector3(-93.0, 0, 14.0), Vector3(-82.0, 0, 8.0), Vector3(-82.5, 0, 19.5)]
const BLASTS := [0.7, 1.35, 1.95]
## Burning patches: distance along the lap, metres across it, half length, half width.
const PATCHES := [[501.0, -5.0, 3.6, 2.0], [509.0, -3.7, 4.6, 3.1], [518.5, -3.6, 4.8, 3.2], [528.0, -4.9, 3.8, 2.1]]
## Distance along the lap where the lane narrows, and what stays clear.
const FROM_S := 494.0
const TO_S := 534.0
const KEEP := 0.7
## When the fuel reaches the road and when all of it burns.
const SPREADS := 2.3
const BURNS := 4.4
const LID_REST := [Vector3(-104.5, 0.1, 8.0), Vector3(-70.0, 0.1, -4.0), Vector3(-71.0, 0.1, 19.0)]
const LIFT := [16.0, 20.0, 14.0]

var fire: FuelFire

var _tanks: Array[MeshInstance3D] = []
var _rings: Array[MeshInstance3D] = []
var _lids: Array[MeshInstance3D] = []
var _leak: MeshInstance3D
var _pool: MeshInstance3D
var _pool_mat: ShaderMaterial
var _pilot: Node3D
var _smoke: GPUParticles3D
var _standing_body: StaticBody3D
var _down_body: StaticBody3D
var _s := FROM_S


func setup(map: GameMap) -> void:
	_start(map, 2, "Fuel tanks", FALL)
	badge_standing = Vector3(-86, 12.0, 14)
	badge_down = Vector3(-86, 6.5, 14)
	var spots := []
	for s: float in [496.0, 503.0, 510.0, 517.0, 524.0, 532.0]:
		spots.append(Vector2(s, KEEP - 0.2))
	for s: float in [532.0, 522.0, 512.0, 502.0, 496.0]:
		spots.append(Vector2(s, -8.5))
	landing_zone = _outline(spots)
	var round_tanks := PackedVector2Array()
	for i in 24:
		var v := Vector2.from_angle(TAU * i / 24.0)
		round_tanks.append(Vector2(-86.0, 13.5) + v * Vector2(13.0, 12.5))
	more_zones = [round_tanks]
	map.routes.add_stretch(FROM_S, TO_S, 4).lat_min = KEEP
	_build_art()
	_build_bodies()
	fire = FuelFire.new()
	add_child(fire)
	fire.setup(map.routes, PATCHES)


static func _mesh(id: String) -> Mesh:
	return part("tanks", id)


func _build_art() -> void:
	for i in 3:
		var turn := Basis(Vector3.UP, i * 2.1 + 0.6)
		_tanks.append(TownKit.place(self, _mesh("tank"), Transform3D(turn, TANKS[i])))
		_rings.append(TownKit.place(self, _mesh("ring_%d" % i), Transform3D(turn, TANKS[i])))
		_lids.append(TownKit.place(self, _mesh("lid"), Transform3D(turn, TANKS[i])))
	TownKit.place(self, _mesh("pipes"), Transform3D(Basis(Vector3.UP, 0.5), Vector3(-74, 0, 13)))
	var fuel: Shader = load("res://maps/final_call/fuel.gdshader")
	_leak = TownKit.place(
		self, _disc(5.5), Transform3D(Basis(), TANKS[0] + Vector3(-3.0, 0.015, 3.6)), _fuel_material(fuel)
	)
	(_leak.material_override as ShaderMaterial).set_shader_parameter(&"spread", 0.62)
	_pool_mat = _fuel_material(fuel)
	_pool = TownKit.place(self, _pool_mesh(), Transform3D.IDENTITY, _pool_mat)
	_pilot = Node3D.new()
	add_child(_pilot)
	for k: Array in [[Vector3(-5.6, 0.1, 2.6), 1.3], [Vector3(-4.9, 0.1, 4.4), 1.0], [Vector3(-6.4, 0.1, 4.0), 0.8]]:
		TownKit.flame(_pilot, TANKS[0] + k[0], Vector2(k[1], k[1] * 1.3), k[1])
	_smoke = _smoke_column()
	_scatter()


static func _fuel_material(shader: Shader) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter(&"grime_tex", load("res://assets/textures/grime.webp"))
	return m


## UV runs from 0 in the middle to 1 at the rim; the shader makes the rim ragged.
static func _disc(radius: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 32:
		for v: Array in [[0.0, 0], [1.0, k], [1.0, k + 1]]:
			var d := Vector2.from_angle(TAU * float(v[1]) / 32.0) * float(v[0])
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(v[0], 0))
			st.add_vertex(Vector3(d.x, 0, d.y) * radius)
	return st.commit()


## The burnt, soaked ground from the tanks across the inside of the bend.
func _pool_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 30
	var lats := [-22.0, -16.0, -11.0, -8.4, -7.2, -5.4, -3.6, -1.8, 0.0, 1.2]
	for r in rows + 1:
		var f := r / float(rows)
		var s := lerpf(FROM_S - 1.0, TO_S + 1.0, f)
		for lat: float in lats:
			# Lines cross the infield toward the tanks, so that strip narrows to them.
			var p := (
				_line.point(s, maxf(lat, -7.2))
				if lat >= -7.2
				else _line.point(s, -7.2).lerp(TANKS[0] + Vector3(1, 0, 2), inverse_lerp(-7.2, -22.0, lat))
			)
			var crown := 0.07 * (1.0 - pow(clampf(absf(lat) / 7.2, 0.0, 1.0), 2.0)) if absf(lat) < 7.2 else 0.0
			p.y = crown + 0.022
			var edge := maxf(absf(f - 0.5) * 2.0, inverse_lerp(-6.0, 1.2, lat))
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(clampf(edge, 0.0, 1.0), 0))
			st.add_vertex(p)
	var w := lats.size()
	for r in rows:
		for c in w - 1:
			var a := r * w + c
			for i: int in [a, a + w, a + 1, a + 1, a + w, a + w + 1]:
				st.add_index(i)
	return st.commit()


## Rises out of the tanks and leans away from the road. Never crosses it.
func _smoke_column() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 46
	p.lifetime = 7.0
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-15, -2, -45), Vector3(50, 60, 60))
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = 1.8
	m.direction = Vector3(0.18, 1, -0.2)
	m.spread = 7.0
	m.initial_velocity_min = 4.0
	m.initial_velocity_max = 5.5
	m.gravity = Vector3(0.45, 0.1, -0.5)
	m.angle_max = 360.0
	m.angular_velocity_min = -14.0
	m.angular_velocity_max = 14.0
	m.scale_min = 0.8
	m.scale_max = 1.25
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.3))
	grow.add_point(Vector2(1, 1))
	var grow_tex := CurveTexture.new()
	grow_tex.curve = grow
	m.scale_curve = grow_tex
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.12, 0.6, 1.0])
	fade.colors = PackedColorArray(
		[
			Color(0.35, 0.16, 0.07, 0.0),
			Color(0.05, 0.045, 0.04, 0.85),
			Color(0.09, 0.08, 0.08, 0.55),
			Color(0.16, 0.14, 0.14, 0)
		]
	)
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	m.color_ramp = ramp
	p.process_material = m
	p.draw_pass_1 = Fx.puff_mesh(9.0, Color(1, 1, 1, 0.8))
	add_child(p)
	p.position = TANKS[1] + Vector3(0, 1.2, 1.0)
	return p


func _scatter() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var metal := _scrap_material("rust_metal", Vector3(0.62, 0.52, 0.46))
	for g: Array in [["plate_0", 9], ["plate_1", 22]]:
		var list := []
		while list.size() < int(g[1]):
			var from: Vector3 = TANKS[list.size() % 3]
			var a := rng.randf() * TAU
			var p := from + Vector3(cos(a), 0, sin(a)) * rng.randf_range(5.5, 17.0)
			if _line.project(p).y > -10.5:
				continue
			p.y = 0.04
			TownKit.add_bit(
				list, rng, p, from + Vector3.UP * 4.0, BLASTS[list.size() % 3], rng.randf_range(1.2, 2.2), 0.8
			)
		TownKit.scatter(_mesh(g[0]), list, _bits, metal)
	var crumbs := []
	for i in 320:
		var from: Vector3 = TANKS[i % 3]
		var a := rng.randf() * TAU
		var p := from + Vector3(cos(a), 0, sin(a)) * (4.6 + absf(rng.randfn(0.0, 9.0)))
		p.y = 0.03
		if _line.project(p).y > KEEP - 1.0:
			continue
		TownKit.add_bit(
			crumbs, rng, p, from + Vector3.UP * rng.randf_range(1, 6), BLASTS[i % 3], rng.randf_range(0.9, 2.4), 0.8
		)
	TownKit.scatter(part("liner", "skin_3"), crumbs, _bits, metal)


func _build_bodies() -> void:
	_standing_body = TownKit.body(self, Car.LAYER_SCENERY)
	_down_body = TownKit.body(self, Car.LAYER_SCENERY)
	for at: Vector3 in TANKS:
		for low: Array in [[_standing_body, 8.0], [_down_body, 1.8]]:
			var drum := CylinderShape3D.new()
			drum.radius = 4.6
			drum.height = low[1]
			TownKit.add_shape(low[0], drum, Transform3D(Basis(), at + Vector3.UP * float(low[1]) * 0.5))


func _pose(t: float) -> void:
	_pose_scraps(t)
	for i in 3:
		var since := t - float(BLASTS[i])
		var blown := since >= 0.0
		_tanks[i].visible = not blown
		_rings[i].visible = blown
		_lids[i].visible = blown
		# The sides swell just before they split; the second charge has already bent them.
		var swell := 0.05 * smoothstep(-0.35, 0.0, since) if t > 0.0 else 0.0
		var lean := 0.03 if _stage >= 2 and i == 0 else 0.0
		var turn := Basis(Vector3.UP, i * 2.1 + 0.6)
		_tanks[i].transform = Transform3D(
			Basis(Vector3.BACK, lean) * turn.scaled(Vector3(1.0 + swell, 1.0 + swell * 0.5, 1.0 + swell)), TANKS[i]
		)
		var k := clampf(since / 2.4, 0.0, 1.0)
		var up: Vector3 = (TANKS[i] as Vector3) + Vector3.UP * 7.6
		var rest := Transform3D(Basis(Vector3.UP, i * 1.9) * Basis(Vector3.RIGHT, 0.05), LID_REST[i])
		_lids[i].transform = _throw(
			Transform3D(turn, up), rest, k, 2.4, LIFT[i], Vector3(cos(i * 2.0), 0.0, sin(i * 2.0)), 1.0
		)
	_leak.visible = _stage >= 1 or t > 0.0
	_pilot.visible = (_stage >= 2 or t > 0.0) and t < SPREADS
	var over := clampf((t - float(BLASTS[0])) / (BURNS - float(BLASTS[0])), 0.0, 1.0)
	_pool.visible = over > 0.0
	_pool_mat.set_shader_parameter(&"spread", over)
	if not _smoke.visible:
		# Already burning when a match opens on the wreck; building up when it falls.
		_smoke.preprocess = 7.0 if t >= FALL else 0.0
	_smoke.visible = t > float(BLASTS[1])
	_smoke.emitting = _smoke.visible
	if fire:
		fire.set_reach(clampf((t - SPREADS) / (BURNS - SPREADS), 0.0, 1.0))


func _hazards(t: float) -> Array[Hazard]:
	var out: Array[Hazard] = []
	for i in 3:
		if t >= float(BLASTS[i]) and t < float(BLASTS[i]) + 0.15:
			out.append(Hazard.new(Transform3D(Basis(), (TANKS[i] as Vector3) + Vector3.UP * 3.0), Vector3(7, 4, 7)))
	return out


func impacts() -> Array:
	var out := []
	for i in 3:
		out.append([BLASTS[i], (TANKS[i] as Vector3) + Vector3.UP * 3.0, [0.8, 0.8, 1.0][i]])
	return out


func _set_down(down: bool) -> void:
	super(down)
	TownKit.enable(_standing_body, not down)
	TownKit.enable(_down_body, down)
	if not down and fire:
		fire.set_reach(0.0)


func _on_cracked(piece: int, to: int) -> void:
	if piece == index:
		_puff(TANKS[0] + Vector3(-4.4, 0.6, 2.4), 0.7 + 0.4 * to, 10, Color(0.24, 0.21, 0.19, 0.5))


func _on_impact(piece: int, at: Vector3, strength: float) -> void:
	if piece != index:
		return
	Fx.explosion(get_parent(), at, 2.0 + strength)
	_puff(at + Vector3.UP * 3.0, 2.6, 12, Color(0.10, 0.09, 0.085, 0.55))
