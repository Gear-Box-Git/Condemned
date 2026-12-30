extends SoloJob
## Two loads of explosives go from the high road to the pit floor. A hard knock sets them off.

## Where loads are set down and picked up: distance along the road, metres to the side.
const FLOOR := Vector2(302.0, 0.0)
const STORE := Vector2(12.0, 0.0)
## A stop counts between the cones, anywhere across the road, no faster than this.
const REACH := Vector2(5.0, 8.0)
const WALKING := 9.0
## Race distances on the way back up at which each piece is let go. The player is well clear of each
## and finds it on the ground the second time round.
const DROPS := [[130.0, 0], [240.0, 1], [255.0, 2]]
## The hardest knock the load survives, in metres a second, and the one that makes it slide.
const HARD := 8.0
const FIRM := 4.0
## Where the load rides on each car.
const SEATS := {
	&"muscle": Vector3(0.0, 1.0, 1.55), &"pickup": Vector3(0.0, 0.95, 1.4), &"buggy": Vector3(0.0, 1.05, 1.2),
	&"hatch": Vector3(0.0, 1.0, 1.62), &"van": Vector3(0.0, 1.95, 0.9), &"rod": Vector3(0.0, 1.0, 1.3)
}

var loaded := true
var _load: Node3D
var _bays: Array[Node3D] = []
var _fall := 0.0
var _dropped := 0


func _init() -> void:
	title = "Handle with Care"
	goal = "Take two loads down to the pit floor. Slow right down between the cones. One hard knock sets them off."
	targets = [45.0, 34.0, 29.0]
	time_limit = 90.0
	weapon_crates = false
	softness = 0.6
	steps_total = 2


func _begin() -> void:
	_load = _stack(car.visual, SEATS.get(car.spec.id, Vector3(0, 1.0, 1.4)))
	for bay: Vector2 in [FLOOR, STORE]:
		_bays.append(_mark_out(bay))
	for side: float in [-0.75, 0.75]:
		_stack(_bays[1], Vector3(-8.4, 0.0, side * 1.4))


func _tick(dt: float) -> void:
	var fall := car.linear_velocity.y
	if loaded:
		# Dropping off the ledge is a knock too, though nothing hit the bodywork.
		_knock(fall - _fall)
	_fall = fall
	if _dropped < DROPS.size() and car.race_s >= DROPS[_dropped][0]:
		_drop(DROPS[_dropped][1])
		_dropped += 1
	_load.position = _load.position.lerp(SEATS.get(car.spec.id, Vector3(0, 1.0, 1.4)), minf(dt * 5.0, 1.0))
	if state == State.RUNNING and _stopped_at(FLOOR if loaded else STORE):
		if loaded:
			_set_down()
		else:
			_pick_up()


func marks() -> Array[Vector3]:
	return [_at(FLOOR if loaded else STORE) + Vector3.UP * 1.2]


func _on_hit(strength: float) -> void:
	if loaded:
		_knock(strength * Car.SCRAPE_SPEED)


func _on_player_out(cause: StringName) -> bool:
	if loaded:
		return super(cause)
	return true


func _at(bay: Vector2) -> Vector3:
	return map.routes.main.point(bay.x, bay.y)


func _stopped_at(bay: Vector2) -> bool:
	var on := map.routes.main.project(car.global_position)
	var inside := absf(map.routes.main.delta(bay.x, on.x)) < REACH.x and absf(on.y - bay.y) < REACH.y
	return inside and car.linear_velocity.length() < WALKING


func _knock(speed: float) -> void:
	if state != State.RUNNING:
		return
	if speed > HARD:
		_blow_up()
	elif speed > FIRM:
		_load.position += Vector3(0.12, 0.1, 0.1)
		Fx.sparks(runner.world, _load.global_position, 8)
		Sfx.play(&"rattle", _load.global_position)


func _blow_up() -> void:
	_load.hide()
	Fx.explosion(runner.world, _load.global_position, 6.0)
	fail("Blown up")
	runner._take_out(car, &"wrecked")


func _set_down() -> void:
	loaded = false
	_load.hide()
	_stack(_bays[0], Vector3(9.0, 0.0, -0.8 + 1.6 * steps_done))
	step_done()


func _pick_up() -> void:
	loaded = true
	_load.show()
	Sfx.play(&"checkpoint")


func _drop(piece: int) -> void:
	runner.rules.charges[piece] = MatchRules.CHARGES_TO_FALL
	map.pieces[piece].set_charges(MatchRules.CHARGES_TO_FALL, true)


func _stack(parent: Node3D, at: Vector3) -> Node3D:
	return TownKit.place(parent, PitDressing.yard("explosives"), Transform3D(Basis.from_scale(Vector3.ONE * 0.9), at))


## Cones down both sides of the road.
func _mark_out(bay: Vector2) -> Node3D:
	var root := Node3D.new()
	root.add_to_group(&"keep")
	runner.world.add_child(root)
	root.global_transform = map.road_transform(bay.x, bay.y, 0.0)
	for side: float in [-1.0, 1.0]:
		for along: float in [-4.5, -1.5, 1.5, 4.5]:
			TownKit.place(root, PitDressing.yard("cone"), Transform3D(Basis(), Vector3(side * 6.4, 0.02, along)))
	return root
