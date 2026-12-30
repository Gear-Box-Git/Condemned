class_name GameMap
extends Node3D
## Base for every map. A map builds its scenery and fills in the data below; the match,
## bots, camera and HUD work from that data alone and know nothing map-specific.

const IDS: Array[StringName] = [
	&"old_town", &"spillway", &"breakers_beach", &"last_ride",
	&"blast_pit", &"top_deck", &"whiteout", &"final_call"
]

var id: StringName
var title := ""
var routes: RouteMap
## Exactly three, in order A, B, C.
var pieces: Array[DemolitionPiece] = []
var small_drops: Array[SmallDrop] = []
## Weapon pick-ups as (s, lateral) on the main line.
var pickups: Array[Vector2] = []
## Grid position: distance along the main line of the front row.
var start_s := 0.0
## Below this height a car has fallen out of the map.
var kill_y := -12.0
## Metres off the road at which a car counts as lost and is put back.
var lost_beyond := 14.0
## Red line pace in m/s before it speeds up, for slower or faster maps.
var line_pace := 17.0
## Camera defaults a map may tune.
var camera_pitch := 24.0
var camera_near := 17.0
var camera_far := 74.0


static func create(map_id: StringName) -> GameMap:
	var path := "res://maps/%s/%s.gd" % [map_id, map_id]
	var map: GameMap = (load(path) as GDScript).new()
	map.id = map_id
	map.name = "Map"
	return map


static func exists(map_id: StringName) -> bool:
	return ResourceLoader.exists("res://maps/%s/%s.gd" % [map_id, map_id])


static func plan(map_id: StringName) -> Array:
	var text := FileAccess.get_file_as_string("res://data/track_plans.json")
	return JSON.parse_string(text)[map_id]["points"]


## Override: build everything. Called once, in the tree, before the first round.
func build() -> void:
	pass


## Override if a map has moving parts to restore each round (sunk ice sheets, rafts).
func on_round_start() -> void:
	pass


## Networked matches. Moving parts that depend on where cars are, and not on time alone,
## are decided by the host: it sends net_state() whenever it changes, plain values only.
func net_state() -> Array:
	return []


func apply_net_state(_state: Array) -> void:
	pass


## Called once on a computer that joined: leave those parts to apply_net_state().
func become_replica() -> void:
	pass


func mask() -> int:
	var m := 0
	for i in pieces.size():
		if pieces[i].state == DemolitionPiece.State.DOWN:
			m |= 1 << i
	return m


## Jump straight to a combination, for tests, previews and practice.
func set_mask(value: int) -> void:
	for i in pieces.size():
		pieces[i].reset_piece()
		if value & (1 << i):
			pieces[i].set_charges(MatchRules.CHARGES_TO_FALL, false)


## Lane open to one car at s. The same as routes.lane() unless a map has ground that others
## use up, like ice that carries one car. Only from what a driver could see.
func lane_for(_car: Car, s: float, state: int, margin: float) -> Vector2:
	return routes.lane(s, state, margin)


func is_settled() -> bool:
	return not pieces.any(func(p: DemolitionPiece) -> bool: return p.is_busy())


## World transform on the road at s, facing travel.
func road_transform(s: float, lateral: float, lift := 0.35) -> Transform3D:
	var line := routes.main
	var p := line.point(s, lateral)
	var q := PhysicsRayQueryParameters3D.create(
		p + Vector3.UP * 6.0, p + Vector3.DOWN * 6.0, Car.LAYER_GROUND | Car.LAYER_SCENERY
	)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		p = hit.position
	return Transform3D(Basis.looking_at(line.tangent(s)), p + Vector3.UP * lift)


## Slot 0 is the front. It gets the outside of the first bend, which evens out its head start.
## The inside is the quicker side, so its two places stand a little further back.
func grid_transform(slot: int) -> Transform3D:
	var bend := 0.0
	var d := 0.0
	while absf(bend) < 0.01 and d < 150.0:
		bend = routes.main.curvature(start_s + d, 9.0)
		d += 4.0
	var outside := -2.6 if bend >= 0.0 else 2.6
	var lateral := outside if slot % 2 == 0 else -outside
	var back := 0.0 if slot % 2 == 0 else 2.5
	return road_transform(start_s - 3.0 - slot * 4.2 - back, lateral)
