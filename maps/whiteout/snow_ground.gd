class_name SnowGround
extends RefCounted
## The shape of the village: a slope under a mountain, with the road cut into it, a ploughed
## bank along both edges and a hole where the pond is. Heights are worked out once on a
## grid and read back anywhere.

const CELL := 0.8
const FROM := Vector2(-102, -74)
const COLS := 256
const ROWS := 188
## Height of the top of the village above the pond, and where the mountain starts.
const RISE := 9.0
const FOOT := -57.0
const BED := -3.6

static var _kept: SnowGround

var line: TrackLine
var pond: Transform3D
var heights := PackedFloat32Array()
## Metres to the middle of the road, 99 where it is far away.
var road := PackedFloat32Array()

var _noise := FastNoiseLite.new()
var _fine := FastNoiseLite.new()


## The same line always gives the same ground, so later matches reuse it.
static func over(for_line: TrackLine, pond_at: Transform3D) -> SnowGround:
	if _kept == null:
		_kept = SnowGround.new()
		_kept._work_out(for_line, pond_at)
	return _kept


## The slope as nature left it.
static func slope(z: float) -> float:
	return RISE * (1.0 - smoothstep(-44.0, 44.0, z))


func wild(x: float, z: float) -> float:
	var y := slope(z)
	var up := maxf(FOOT - z, 0.0)
	y += 0.42 * up * smoothstep(0.0, 26.0, up) + 0.05 * up
	y += _noise.get_noise_2d(x, z) * (1.3 + 0.05 * up)
	var out := maxf(absf(x) - 112.0, 0.0) + maxf(z - 84.0, 0.0)
	return y + 0.16 * out


func height(x: float, z: float) -> float:
	var f := (Vector2(x, z) - FROM) / CELL
	var i := int(floorf(f.x))
	var j := int(floorf(f.y))
	if i < 0 or j < 0 or i >= COLS - 1 or j >= ROWS - 1:
		return wild(x, z)
	var k := j * COLS + i
	var u := f.x - i
	var v := f.y - j
	return lerpf(
		lerpf(heights[k], heights[k + 1], u), lerpf(heights[k + COLS], heights[k + COLS + 1], u), v
	)


## Metres from the middle of the road, up to about 13; 99 beyond.
func off_road(x: float, z: float) -> float:
	var i := int(roundf((x - FROM.x) / CELL))
	var j := int(roundf((z - FROM.y) / CELL))
	return road[j * COLS + i] if i >= 0 and j >= 0 and i < COLS and j < ROWS else 99.0


func _work_out(for_line: TrackLine, pond_at: Transform3D) -> void:
	line = for_line
	pond = pond_at
	_noise.seed = 5
	_noise.frequency = 0.028
	_noise.fractal_octaves = 3
	_fine.seed = 8
	_fine.frequency = 0.33
	_fine.fractal_octaves = 2
	heights.resize(COLS * ROWS)
	road.resize(COLS * ROWS)
	road.fill(99.0)
	var level := PackedFloat32Array()
	level.resize(COLS * ROWS)
	var reach := 13.0
	for p in line.pts:
		var cx := (p.x - FROM.x) / CELL
		var cz := (p.z - FROM.y) / CELL
		var r := reach / CELL
		for j in range(maxi(int(cz - r), 0), mini(int(cz + r) + 1, ROWS)):
			var dz := (j - cz) * CELL
			for i in range(maxi(int(cx - r), 0), mini(int(cx + r) + 1, COLS)):
				var dx := (i - cx) * CELL
				var d := dx * dx + dz * dz
				var k := j * COLS + i
				if d < road[k] * road[k] and d < reach * reach:
					road[k] = sqrt(d)
					level[k] = p.y
	for j in ROWS:
		for i in COLS:
			var k := j * COLS + i
			var x := FROM.x + i * CELL
			var z := FROM.y + j * CELL
			var y := wild(x, z)
			var d := road[k]
			if d < reach:
				y = lerpf(level[k], y, smoothstep(8.5, reach, d)) + bank(d, x, z)
			var edge := IcePond.outline(pond.affine_inverse() * Vector3(x, 0, z))
			if edge < 3.0:
				y = lerpf(-0.10, y, smoothstep(0.4, 3.0, edge))
				if edge < 0.0:
					y = BED
			heights[k] = y


## The ploughed bank at `d` metres from the middle of the road, below the road under it.
func bank(d: float, x: float, z: float) -> float:
	if d < 5.7:
		return -0.14
	var lump := 0.8 + 0.6 * _fine.get_noise_2d(x, z)
	var bank := lump * smoothstep(5.7, 7.0, d) * (1.0 - 0.8 * smoothstep(7.4, 10.5, d))
	return bank - 0.14 * (1.0 - smoothstep(5.7, 6.1, d))


## Ground round the road, drawn and driven on; then the far country, only drawn.
func near_mesh() -> ArrayMesh:
	return _grid(FROM, CELL, COLS, ROWS, func(k: int, _x: float, _z: float) -> float: return heights[k], false)


func far_mesh() -> ArrayMesh:
	return _grid(
		Vector2(-208, -200), 4.0, 105, 90,
		func(_k: int, x: float, z: float) -> float: return wild(x, z) - 0.1, true
	)


func _grid(from: Vector2, cell: float, cols: int, rows: int, at: Callable, hollow: bool) -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	var index := PackedInt32Array()
	points.resize(cols * rows)
	normals.resize(cols * rows)
	colours.resize(cols * rows)
	for j in rows:
		for i in cols:
			var k := j * cols + i
			var x := from.x + i * cell
			var z := from.y + j * cell
			points[k] = Vector3(x, at.call(k, x, z), z)
			colours[k] = Color.WHITE
	for j in rows:
		for i in cols:
			var k := j * cols + i
			var dx := points[k + (1 if i < cols - 1 else 0)].y - points[k - (1 if i > 0 else 0)].y
			var dz := points[k + (cols if j < rows - 1 else 0)].y - points[k - (cols if j > 0 else 0)].y
			normals[k] = Vector3(-dx, 2.0 * cell, -dz).normalized()
			if i == cols - 1 or j == rows - 1:
				continue
			if hollow:
				var p := points[k]
				var inside := p.x >= FROM.x and p.x + cell <= FROM.x + (COLS - 1) * CELL
				if inside and p.z >= FROM.y and p.z + cell <= FROM.y + (ROWS - 1) * CELL:
					continue
			index.append_array([k, k + 1, k + cols, k + 1, k + cols + 1, k + cols])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = points
	a[Mesh.ARRAY_NORMAL] = normals
	a[Mesh.ARRAY_COLOR] = colours
	a[Mesh.ARRAY_INDEX] = index
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return out
