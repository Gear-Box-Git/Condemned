extends SoloJob
## Push the last parked cars off the roof, without going over with them.

## Model, x, z, heading in degrees, and the gap it should go out by.
const LEFT_BEHIND := [
	["saloon_white", -8.5, 34.5, 20.0, Vector2(-6.0, 43.3)],
	["pickup_blue", -3.0, 35.5, -30.0, Vector2(-6.0, 43.3)],
	["saloon_white", 33.0, 40.0, 82.0, Vector2(33.0, 43.3)],
	["pickup_olive", 78.0, 1.5, 6.0, Vector2(80.8, 1.5)],
	["saloon_silver", 38.0, -39.6, 97.0, Vector2(38.0, -42.8)],
	["saloon_yellow", -2.0, -34.5, 35.0, Vector2(-2.0, -42.8)],
	["pickup_sand", -44.0, -39.0, 86.0, Vector2(-44.0, -42.8)],
	["saloon_navy", -81.8, -1.0, -5.0, Vector2(-84.8, -1.0)]
]
## Gaps knocked in the wall for this job, besides those the map has already.
const OPENINGS := [
	Vector3(33.0, 0.0, 43.3), Vector3(38.0, 0.0, -42.8), Vector3(-44.0, 0.0, -42.8), Vector3(-84.8, 0.0, -1.0)
]
const HALF_GAP := 9.0
## How many are marked at a time, and how far back one still counts as the next.
const SHOWN := 3
const BEHIND := 25.0

var parked: Array[ParkedCar] = []


func _init() -> void:
	title = "Clear the Roof"
	goal = "Push all eight parked cars off the roof. Don't go over with them."
	targets = [110.0, 75.0, 55.0]
	time_limit = 150.0
	weapon_crates = false
	softness = 0.4
	steps_total = LEFT_BEHIND.size()


func _begin() -> void:
	var deck := map as TopDeck
	# All of the roof is in play here, not only the road.
	deck.lost_beyond = 60.0
	# Stand further back, to see what is being shoved and where the edge is.
	deck.camera_near = 31.0
	deck.dressing.clear_for_job()
	deck.slab.clear_for_job()
	for o: Vector3 in OPENINGS:
		deck.dressing.open_edge(o, HALF_GAP)
	for c: Array in LEFT_BEHIND:
		var at := Transform3D(Basis(Vector3.UP, deg_to_rad(c[3])), Vector3(c[1], 0.02, c[2]))
		var body := ParkedCar.create(c[0], at)
		body.add_to_group(&"keep")
		runner.world.add_child(body)
		body.gone.connect(step_done)
		parked.append(body)


## Going over the edge costs a few seconds, not the job.
func _on_player_out(_cause: StringName) -> bool:
	return true


## Only the next few along the road: eight arrows at once say nothing.
func marks() -> Array[Vector3]:
	var line := map.routes.main
	var left := parked.filter(func(p: ParkedCar) -> bool: return not p.is_gone)
	var ahead := {}
	for p: ParkedCar in left:
		ahead[p] = fposmod(line.project(p.global_position).x - car.spot.s + BEHIND, line.length)
	left.sort_custom(func(a: ParkedCar, b: ParkedCar) -> bool: return ahead[a] < ahead[b])
	var out: Array[Vector3] = []
	for p: ParkedCar in left.slice(0, SHOWN):
		out.append(p.mark())
	return out
