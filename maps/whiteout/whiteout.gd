class_name Whiteout
extends GameMap
## Whiteout: a ski village under a loose mountain. The longest lap, with four hairpins.
##
## Clockwise: east along the top under the mountain, down through two hairpins on the right,
## west along the bottom over the frozen pond, and back up through two on the left.

const SCALE := 1.9
const HALF_ROAD := 5.6
## Share of grip the packed snow and the pond's ice take away.
const SNOW_SLICK := 0.16
const ICE_SLICK := 0.36
## The snow banks are soft to look at and firm to hit.
const WALL := 7.7
const CROWN: Array[Vector2] = [
	Vector2(-6.1, -0.16), Vector2(-5.6, 0.0), Vector2(-3.0, 0.03), Vector2(0, 0.05),
	Vector2(3.0, 0.03), Vector2(5.6, 0.0), Vector2(6.1, -0.16)
]

var ground: SnowGround
var avalanche: Avalanche
var tower: CableTower
var pond: IcePond
## Middle of the pond along the lap.
var pond_s := 0.0


func build() -> void:
	title = "Whiteout"
	var line := TrackLine.from_plan(
		GameMap.plan(id), SCALE, func(p: Vector3) -> float: return SnowGround.slope(p.z)
	)
	routes = RouteMap.new(line, HALF_ROAD)
	routes.grip = 1.0 - SNOW_SLICK
	start_s = 17.0
	line_pace = 16.5
	lost_beyond = 6.0
	kill_y = -1.5
	camera_near = 18.0
	pond_s = line.project(Vector3(-36, 0, 57)).x
	ground = SnowGround.over(line, IcePond.frame(line, pond_s))
	_build_ground()
	avalanche = Avalanche.new()
	add_child(avalanche)
	avalanche.setup(self)
	tower = CableTower.new()
	add_child(tower)
	tower.setup(self)
	pond = IcePond.new()
	add_child(pond)
	pond.setup(self, pond_s)
	pieces = [avalanche, tower, pond]
	for spot: Vector3 in [Vector3(66, 0, -8), Vector3(40, 0, 25), Vector3(12, 0, 56), Vector3(-62, 0, 21)]:
		var s := line.project(spot).x
		for lateral: float in [-3.4, 0.0, 3.4]:
			pickups.append(Vector2(s, lateral))
	_add_drops()
	var dressing := SnowDressing.new()
	add_child(dressing)
	dressing.build(self)
	for p in pieces:
		p.reset_piece()


func on_round_start() -> void:
	pond.refloat()


func net_state() -> Array:
	return pond.stages()


func apply_net_state(state: Array) -> void:
	pond.set_stages(state)


func become_replica() -> void:
	pond.replica = true


func lane_for(car: Car, s: float, state: int, margin: float) -> Vector2:
	var lane := routes.lane(s, state, margin)
	if not state & 4 or absf(routes.main.delta(pond.centre_s, s)) > IcePond.HALF + 2.0:
		return lane
	var open := pond.lane_for(car)
	var mid := (open.x + open.y) * 0.5
	return Vector2(minf(open.x + margin, mid), maxf(open.y - margin, mid))


## A strip that follows the line `lateral` metres off it, left out where the inside of a
## hairpin is tighter than that. Gives runs of points.
func edge_runs(lateral: float, step: float, s_from := 0.0, s_to := -1.0) -> Array[PackedVector3Array]:
	var line := routes.main
	var out: Array[PackedVector3Array] = []
	var run := PackedVector3Array()
	var span := line.length if s_to < 0.0 else s_to - s_from
	var n := int(span / step)
	for i in n + 1:
		var s := s_from + span * i / n
		var p := line.point(s, lateral)
		if absf(line.project(p, s, 30.0).y) > absf(lateral) - 0.25:
			run.append(p)
		elif run.size() > 0 and run[-1].distance_to(p) > 2.5:
			run.append(run[-1].lerp(p, 0.5))
	if run.size() > 1:
		out.append(run)
	return out


## Upright boxes along such a strip.
func add_walls(to: CollisionObject3D, s_from := 0.0, s_to := -1.0) -> void:
	for side: float in [-1.0, 1.0]:
		for run in edge_runs(WALL * side, 2.0, s_from, s_to):
			for i in run.size() - 1:
				var a := run[i]
				var b := run[i + 1]
				if a.distance_to(b) < 0.3:
					continue
				var mid := (a + b) * 0.5 + Vector3.UP * 1.0
				var size := Vector3(0.5, 3.4, a.distance_to(b) + 0.3)
				TownKit.add_shape(to, TownKit.box(size), Transform3D(Basis.looking_at(b - a), mid))


func piste() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://maps/whiteout/piste.gdshader")
	for map: Array in [["normal_tex", "snow_n"], ["data_tex", "snow_d"], ["grime_tex", "grime"]]:
		m.set_shader_parameter(map[0], load("res://assets/textures/%s.webp" % map[1]))
	return m


func _build_ground() -> void:
	var line := routes.main
	var from := pond_s + IcePond.HALF
	var road := RoadBuilder.sweep(
		line, PackedVector2Array(CROWN), from, pond_s - IcePond.HALF + line.length, 1.2, from
	)
	var m := RoadBuilder.add(self, road, piste())
	m.get_child(0).set_meta(&"slick", SNOW_SLICK)
	var near := RoadBuilder.add(self, ground.near_mesh(), MatLib.get_material(&"snow"))
	near.get_child(0).set_meta(&"rough", true)
	near.get_child(0).set_meta(&"slick", SNOW_SLICK)
	TownKit.place(self, ground.far_mesh(), Transform3D.IDENTITY, MatLib.get_material(&"snow"))
	add_walls(TownKit.body(self, Car.LAYER_SCENERY))


func _add_drops() -> void:
	var line := routes.main
	var models := "res://maps/whiteout/models/drops.glb"
	# [node, label, place, side of the road, lane it ends in]
	for d: Array in [
		["sign_flake", "Snowflake sign", Vector3(-22, 0, -46), 1.0, 2.6],
		["sign_slope", "Piste sign", Vector3(58, 0, 33), 1.0, 2.4],
		["sign_hut", "Hut sign", Vector3(-58, 0, -8), -1.0, -2.6]
	]:
		var s := line.project(d[2]).x
		var board := ShopSign.new()
		board.model = models
		add_child(board)
		board.setup(self, d[0], d[1], s, d[3], d[4])
		board.position.y = line.point(s).y
		small_drops.append(board)
	for d: Array in [
		["Log, right hairpin", Vector3(50, 0, -5), 1.0, 3.0],
		["Log, bottom straight", Vector3(50, 0, 56), 1.0, 3.2],
		["Log, left climb", Vector3(-68, 0, 25), 1.0, 3.0]
	]:
		var s := line.project(d[1]).x
		var log_drop := SnowLog.new()
		log_drop.model = models
		add_child(log_drop)
		log_drop.setup(self, d[0], s, d[2], d[3])
		log_drop.set_meta(&"side", d[2])
		log_drop.position.y = line.point(s).y
		small_drops.append(log_drop)
