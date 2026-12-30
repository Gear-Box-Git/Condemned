class_name Gunner
extends Node3D
## A knocked-out player, now at the launcher that rides with the chase camera. This node is
## where they are aiming: a spot on the road that keeps pace with the pack. The HUD draws the
## marker. Rockets leave from the camera, slowly enough to be dodged.

const GROUP := &"gunners"
## Seconds between rockets, for each one at the launcher: two share its rate of fire.
const RELOAD := 3.6
## Before the first one.
const SETTLE := 1.6
const SIDE_PACE := 15.0
const LONG_PACE := 20.0
## How far past the front and back car the marker can go.
const PAST_LEAD := 16.0
const PAST_TAIL := 8.0
const PAST_KERB := 7.0
## Within this of a car, a rocket is led to where that car will be.
const LEAD_WITHIN := 4.5
## How far off a bot may be, by skill.
const BOT_ERROR: Array[float] = [3.4, 2.2, 1.3]

var player := -1
var runner: MatchRunner
## 0 just fired, 1 ready.
var loaded := 0.0
## Seconds at the launcher.
var age := 0.0
## A copy on a joining computer: the host moves it.
var replica := false

## Race distance of the middle of the pack, smoothed, and the marker ahead of that.
var _pack_s := 0.0
var _ahead := 0.0
var _lateral := 0.0
## The button that made the demolition choice has to come up first.
var _let_go := false
var _bot_wait := 0.0
var _bot_off := Vector2.ZERO
var _bot_mark: Car
var _shots := 0


static func enter(for_runner: MatchRunner, who: int) -> Gunner:
	var g := Gunner.new()
	g.runner = for_runner
	g.player = who
	g.loaded = 1.0 - SETTLE / g.reload()
	g._pack_s = g._middle()
	g._bot_think()
	for_runner.world.add_child(g)
	g._place()
	g.reset_physics_interpolation()
	Bus.weapon_moment.emit(&"camera_rocket", &"ready", g.global_position, 0.7)
	return g


func _ready() -> void:
	add_to_group(GROUP)
	add_to_group(NetProps.GROUP)


func reload() -> float:
	return RELOAD * maxi(runner.get_tree().get_nodes_in_group(GROUP).size(), 1)


func _middle() -> float:
	var sum := 0.0
	var pack := runner.live()
	for c in pack:
		sum += c.race_s / pack.size()
	return sum


func _physics_process(dt: float) -> void:
	age += dt
	if replica:
		loaded = minf(loaded + dt / reload(), 1.0)
		return
	var pack := runner.live()
	if pack.is_empty() or runner.phase != MatchRunner.Phase.RACING:
		return
	loaded = minf(loaded + dt / reload(), 1.0)
	var lead := -INF
	var tail := INF
	var pace := 0.0
	for c in pack:
		lead = maxf(lead, c.race_s)
		tail = minf(tail, c.race_s)
		pace += c.linear_velocity.dot(c.spot.tangent) / pack.size()
	_pack_s += pace * dt + (_middle() - _pack_s) * (1.0 - exp(-4.0 * dt))
	var fire := false
	var move := Vector2.ZERO
	if runner.config.is_bot(player):
		move = _bot_move(dt)
		fire = _bot_wait <= 0.0 and loaded >= 1.0 and move.length() < 0.15
	else:
		var i := runner.cars[player].input
		move = Vector2(i.steer, i.throttle - i.brake)
		_let_go = _let_go or not i.fire
		fire = i.fire and _let_go
	_lateral += move.x * SIDE_PACE * dt
	_ahead += move.y * LONG_PACE * dt
	_ahead = clampf(_ahead, tail - PAST_TAIL - _pack_s, lead + PAST_LEAD - _pack_s)
	var lane := runner.map.routes.lane(runner.map.start_s + _pack_s + _ahead, runner.map.mask())
	_lateral = clampf(_lateral, lane.x - PAST_KERB, lane.y + PAST_KERB)
	_place()
	if fire and loaded >= 1.0:
		_fire(pace)


func _place() -> void:
	global_position = _road(_pack_s + _ahead, _lateral, _near_car())


## The road at a race distance. Next to a car it is the road that car is on, so the marker
## finds the upper or the lower one.
func _road(s: float, lateral: float, near: Car) -> Vector3:
	var at := runner.map.routes.main.point(runner.map.start_s + s, lateral)
	if near:
		at.y = near.global_position.y
	return GroundPatch.ground_at(get_world_3d(), at)


func _near_car() -> Car:
	var best: Car = null
	var least := LEAD_WITHIN
	var at := runner.map.routes.main.point(runner.map.start_s + _pack_s + _ahead, _lateral)
	for c in runner.live():
		var d := Vector2(c.global_position.x - at.x, c.global_position.z - at.z).length()
		if d < least:
			least = d
			best = c
	return best


func _fire(pace: float) -> void:
	loaded = 0.0
	_shots += 1
	var near := _near_car()
	var along := pace
	if near:
		along = near.linear_velocity.dot(near.spot.tangent)
	var to := _road(_pack_s + _ahead + maxf(along, 0.0) * CameraRocket.FLIGHT, _lateral, near)
	CameraRocket.launch(runner, player, to)
	_bot_think()


# Bots


func _bot_think() -> void:
	var rng := runner.rng
	_bot_wait = rng.randf_range(0.3, 1.4)
	var miss: float = BOT_ERROR[runner.config.bot_skill]
	_bot_off = Vector2(rng.randf_range(-miss, miss), rng.randf_range(-miss, miss))
	var pack := runner.live()
	pack.sort_custom(func(a: Car, b: Car) -> bool: return a.race_s > b.race_s)
	# Mostly whoever leads, which keeps the round open.
	_bot_mark = pack[0] if rng.randf() < 0.65 else pack[rng.randi() % pack.size()]


func _bot_move(dt: float) -> Vector2:
	if _bot_mark == null or _bot_mark.out:
		_bot_think()
	_bot_wait -= dt
	var side := runner.map.routes.main.project(_bot_mark.global_position, _bot_mark.spot.s).y
	var want := Vector2(side + _bot_off.x - _lateral, _bot_mark.race_s + _bot_off.y - _pack_s - _ahead)
	return (want * 0.35).limit_length(1.0)


# Online play


func net_kind() -> StringName:
	return &"gunner"


func net_args() -> Array:
	return [player, loaded]


func net_state() -> Array:
	return [_shots]


## Every computer counts the seconds of loading by itself.
func apply_net_state(state: Array) -> void:
	if int(state[0]) > _shots:
		_shots = int(state[0])
		loaded = 0.0


static func net_make(for_runner: MatchRunner, args: Array) -> Node3D:
	var g := Gunner.new()
	g.runner = for_runner
	g.player = int(args[0])
	g.loaded = float(args[1])
	g.replica = true
	for_runner.world.add_child(g)
	return g
