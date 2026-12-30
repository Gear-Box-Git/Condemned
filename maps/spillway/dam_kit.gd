class_name DamKit
extends RefCounted
## What Spillway's pieces and dressing share: model parts, its materials and broken road.

const MODELS := "res://maps/spillway/models/%s.glb"
const CROWN: Array[Vector2] = [
	Vector2(-5.6, 0.0), Vector2(-2.8, 0.05), Vector2(0, 0.07), Vector2(2.8, 0.05), Vector2(5.6, 0.0)
]

static var _made := {}


static func part(file: String, name: String) -> Mesh:
	return TownKit.mesh(MODELS % file, name)


## One of this map's own shaders with the shared textures in it.
static func shader(id: String, textures := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://maps/spillway/%s.gdshader" % id)
	m.set_shader_parameter(&"grime_tex", load("res://assets/textures/grime.webp"))
	for key: String in textures:
		m.set_shader_parameter(key, load("res://assets/textures/%s.webp" % textures[key]))
	return m


static func meadow() -> ShaderMaterial:
	if not _made.has("meadow"):
		_made["meadow"] = shader("meadow", {"albedo_tex": "dirt_a", "normal_tex": "dirt_n", "orm_tex": "dirt_orm"})
	return _made["meadow"]


## This road has its own copy: the shader is told the length of the lap.
static func asphalt(lap: float) -> ShaderMaterial:
	if not _made.has("asphalt"):
		var m := MatLib.get_material(&"asphalt").duplicate() as ShaderMaterial
		m.set_shader_parameter(&"lap", lap)
		_made["asphalt"] = m
	return _made["asphalt"]


static func crown(lat: float) -> float:
	return 0.07 * (1.0 - pow(clampf(absf(lat) / HALF, 0.0, 1.0), 1.7))


const HALF := 5.6


## Road or deck from s0 to s1 raised by `lift(s)`. `torn` is -1 or 1 for a ragged start or
## end; a ragged edge also gets a face going down. `half` is how far it reaches each side.
static func strip(
	line: TrackLine, s0: float, s1: float, half: float, lift: Callable, torn := 0, domed := true
) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(s0 * 10.0)
	var cols := 16
	var rows := maxi(int((s1 - s0) / 0.8), 2)
	var rag := PackedFloat32Array()
	for c in cols + 1:
		rag.append(rng.randf_range(-0.45, 0.3) if torn else 0.0)
	for r in range(-1, rows + 2):
		var k := clampf(r / float(rows), 0.0, 1.0)
		var skirt := r < 0 or r > rows
		for c in cols + 1:
			var lat := lerpf(-half, half, c / float(cols))
			var s := lerpf(s0, s1, k)
			if (torn < 0 and k == 0.0) or (torn > 0 and k == 1.0):
				s += rag[c] * -signf(torn)
			var p := line.point(s, lat)
			var y: float = lift.call(s) + (crown(lat) if domed else 0.0)
			p.y += y - (0.9 if skirt else 0.0)
			st.set_uv(Vector2(lat, s))
			st.add_vertex(p)
	var w := cols + 1
	for r in rows + 2:
		for c in cols:
			var a := r * w + c
			for i: int in [a, a + w, a + 1, a + 1, a + w, a + w + 1]:
				st.add_index(i)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


## A sagging cable from a to b.
static func cable(st: SurfaceTool, a: Vector3, b: Vector3, sag: float, radius: float) -> void:
	var n := 14
	var way := (b - a).normalized()
	var side := way.cross(Vector3.UP).normalized() * radius
	for i in n:
		var pts := []
		for k in 2:
			var f := (i + k) / float(n)
			pts.append(a.lerp(b, f) + Vector3.DOWN * sag * 4.0 * f * (1.0 - f))
		var up := Vector3.UP * radius
		for q: Array in [[side, up], [up, -side], [-side, -up], [-up, side]]:
			for v: Vector3 in [
				pts[0] + q[0], pts[1] + q[0], pts[1] + q[1], pts[0] + q[0], pts[1] + q[1], pts[0] + q[1]
			]:
				st.set_normal((q[0] + q[1]).normalized())
				st.add_vertex(v)


static func plain(colour: Color, rough := 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.roughness = rough
	return m


## A column of smoke that goes on rising. Only for places well off the road.
static func smoke(
	parent: Node3D, at: Vector3, size: float, colour: Color, amount: int, drift: Vector3
) -> GPUParticles3D:
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = size * 0.45
	m.direction = Vector3.UP
	m.spread = 12.0
	m.initial_velocity_min = 2.4
	m.initial_velocity_max = 4.0
	m.gravity = drift
	m.angle_max = 360.0
	m.angular_velocity_min = -14.0
	m.angular_velocity_max = 14.0
	m.scale_min = 0.8
	m.scale_max = 1.3
	var grow := Curve.new()
	grow.max_value = 4.0
	grow.add_point(Vector2(0, 0.6))
	grow.add_point(Vector2(1, 3.2))
	m.scale_curve = CurveTexture.new()
	(m.scale_curve as CurveTexture).curve = grow
	m.color_ramp = Fx._fade(Color(1, 1, 1, 1), Color(1, 1, 1, 0))
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = 5.0
	p.preprocess = 5.0
	p.process_material = m
	p.draw_pass_1 = Fx.puff_mesh(size, colour)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-25, -4, -25), Vector3(50, 45, 50))
	parent.add_child(p)
	p.position = at
	return p
