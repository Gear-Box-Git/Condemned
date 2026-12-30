class_name RollingWheel
extends Node3D
## The big wheel loose on the road, for Last Ride's solo job. It leaves its stand, rolls
## round the lap behind the player, and lies down in the infield when the job is over.

## Seconds from the stand to the middle of the road.
const JOIN := 3.2
## Metres between where the rim touches the ground and where it reaches a car's roof.
const REACH := 6.0
## It keeps to the open side of what the coaster and the carousel leave on the road.
const LATERAL := -1.4
const TOPPLE := 1.9

## Race distance the rim has reached.
var front := 0.0

var _map: LastRide
var _wheel: MeshInstance3D
var _cabins: Array[MeshInstance3D] = []
var _t := 0.0
var _turn := BigWheel.FIRST_TURN
var _at := BigWheel.STAND
var _heading := 0.0
var _pace := 0.0
var _last_pace := 0.0
var _swing := 0.0
var _lean := 0.0
var _down := -1.0
var _fall_way := 1.0


func setup(map: LastRide) -> void:
	_map = map
	map.wheel.hand_over()
	_wheel = TownKit.place(self, FairPiece.part("wheel", "wheel"), Transform3D.IDENTITY)
	_wheel.set_instance_shader_parameter(&"alive", 0.75)
	for i in BigWheel.REST.size():
		var mesh := FairPiece.part("wheel", "cabin_" + BigWheel.COLOURS[i % 4])
		_cabins.append(TownKit.place(self, mesh, Transform3D.IDENTITY))
	_place()


## Rolls on until its rim reaches race distance `to`.
func roll(to: float, dt: float) -> void:
	front = to
	_t += dt
	var line := _map.routes.main
	var s := line.wrap_s(_map.start_s + front - REACH)
	var on := smoothstep(0.0, JOIN, _t)
	var road := line.point(s, LATERAL)
	var was := _at
	_at = BigWheel.STAND.lerp(Vector3(road.x, 0, road.z), on)
	var moved := _at - was
	var pace := moved.length() / dt
	_swing = lerpf(_swing, clampf((pace - _pace) / dt * 0.02, -0.5, 0.5), 1.0 - exp(-dt * 4.0))
	_pace = pace
	_turn -= moved.length() / BigWheel.RADIUS
	var way := line.tangent(s)
	_heading = lerp_angle(0.0, atan2(-way.z, way.x), smoothstep(0.2, 1.0, on))
	_place()


## Lets go of it: it lies down on the infield side.
func topple() -> void:
	if _down >= 0.0:
		return
	_down = 0.0
	_last_pace = _pace
	# Its own right is +Z when it rolls along +X.
	_fall_way = _map.infield(_map.start_s + front)


func _process(dt: float) -> void:
	if _down < 0.0 or _down > TOPPLE:
		return
	_down += dt
	var u := clampf(_down / TOPPLE, 0.0, 1.0)
	_lean = u * u * u * 1.5 * _fall_way
	roll(front + _last_pace * (1.0 - u) * dt, dt)
	if u >= 1.0:
		var side := Basis(Vector3.UP, _heading) * Vector3.BACK * _fall_way
		Fx.dust(get_parent(), _at + side * 14.0, 2.4, Color(0.50, 0.40, 0.34, 0.45), 30)
		Bus.camera_shake.emit(0.8)
		Sfx.play(&"metal_heavy", _at + side * 14.0)


func _physics_process(_dt: float) -> void:
	var pace := clampf(_pace / 24.0, 0.0, 1.0) if _down < 0.0 else 0.0
	Sfx.loop_on(_wheel, &"steel_roll", pace, 0.7 + 0.5 * pace)


func _place() -> void:
	var stood := Basis(Vector3.UP, _heading) * Basis(Vector3.RIGHT, _lean)
	var drop := smoothstep(0.0, 0.5, _t) * (BigWheel.HUB_HEIGHT - BigWheel.RADIUS)
	var up := stood * Vector3.UP * (BigWheel.HUB_HEIGHT - drop)
	up.y += BigWheel.AXLE * absf(sin(_lean))
	var hub := Transform3D(stood * Basis(Vector3.BACK, _turn), _at + up)
	_wheel.transform = hub
	for i in _cabins.size():
		var a := TAU * i / _cabins.size() + deg_to_rad(15.0)
		var pivot := hub * (Vector3(cos(a), sin(a), 0) * BigWheel.PIVOT)
		var hang := Basis(Vector3.UP, _heading) * Basis(Vector3.BACK, -_swing + sin(_t * 3.1 + i) * 0.1)
		_cabins[i].transform = Transform3D(hang * Basis(Vector3.RIGHT, _lean * 0.6), pivot)
