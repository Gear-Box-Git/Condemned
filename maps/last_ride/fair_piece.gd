class_name FairPiece
extends DemolitionPiece
## What the funfair's three falls share: a second marker for the way a thing travels, light
## things it flattens as it passes, and splinters that keep rolling once it is down.

const MODELS := "res://maps/last_ride/models/%s.glb"

## Outline of the ground it crosses before it reaches its landing zone.
var path_zone := PackedVector2Array()

var _path_marker: LandingMarker
## [node, home, seconds, way it falls]
var _knocked: Array = []
var _stage := 0
var _live := false
var _clock := 0.0
var _settle := 2.0
var _tumble: ShaderMaterial
var _bits: Node3D


static func part(file: String, name: String) -> Mesh:
	return TownKit.mesh(MODELS % file, name)


## Seconds after release at which this piece flattens something light standing at `p`, or
## INF if it never comes near.
func reaches(_p: Vector3) -> float:
	return INF


## Hand over a light thing standing at `home`. It lies down for good at `when`.
func knock_down(node: Node3D, when: float) -> void:
	var home := node.transform
	var turn := fposmod(home.origin.x * 1.7 + home.origin.z * 2.3, 1.0) * TAU
	_knocked.append([node, home, when, Vector3(sin(turn), 0, cos(turn))])


func _begin_warning() -> void:
	super()
	if path_zone.size() > 2:
		_path_marker = LandingMarker.new()
		_path_marker.outline = path_zone
		get_parent().add_child(_path_marker)


func _clear_marker() -> void:
	super()
	if _path_marker:
		_path_marker.queue_free()
		_path_marker = null


func _pose_knocked(t: float) -> void:
	for k: Array in _knocked:
		var home: Transform3D = k[1]
		var u := clampf((t - float(k[2])) / 0.3, 0.0, 1.0)
		var axis: Vector3 = k[3]
		var lie := Basis(axis, u * u * 1.52)
		(k[0] as Node3D).transform = Transform3D(lie * home.basis, home.origin + Vector3.UP * 0.04 * u)


func _start_clock(down: bool) -> void:
	if down:
		_clock = fall_seconds if _live else fall_seconds + _settle + 9.0
		_tumble.set_shader_parameter(&"clock", _clock)
		set_process(_live)
	else:
		_stage = 0
		set_process(false)
	_live = false


func _process(dt: float) -> void:
	_clock += dt
	_tumble.set_shader_parameter(&"clock", _clock)
	if _clock > fall_seconds + _settle:
		set_process(false)


## A low heap of dug-up earth or splinters, as a mesh `half` metres across.
static func mound(half: Vector3, seed_value: int, tone := Color.WHITE) -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 0.45
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 26
	for i in n + 1:
		for j in n + 1:
			var q := Vector2(i, j) / n * 2.0 - Vector2.ONE
			var x := q.x * half.x
			var z := q.y * half.z
			var fade := clampf(1.0 - q.length(), 0.0, 1.0)
			var y := half.y * smoothstep(0.0, 0.9, fade) * (0.8 + 0.7 * noise.get_noise_2d(x * 2.0, z * 2.0))
			y += (noise.get_noise_2d(x * 7.0, z * 7.0)) * 0.16 * smoothstep(0.0, 0.3, fade)
			st.set_color(tone)
			st.set_uv(Vector2(x, z))
			st.add_vertex(Vector3(x, y - 0.1, z))
	for i in n:
		for j in n:
			var a := i * (n + 1) + j
			for k: int in [a, a + n + 1, a + 1, a + 1, a + n + 1, a + n + 2]:
				st.add_index(k)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()
