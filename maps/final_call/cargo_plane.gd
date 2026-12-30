class_name CargoPlane
extends AnimatableBody3D
## The last plane out, for the solo job. It taxis round the lap with its ramp down, drops
## freight on whoever is close behind, and swings wide of what has come down on the road.
## Where it is depends on the time alone, so every attempt meets the same plane.

## Race distance of its middle at the start, taxi pace.
const HEAD_START := 170.0
const PACE := 19.5
## Seconds from the start of the last run-up to wheels off, and how it gathers speed.
const RUN_UP := 4.0
const PUSH := 7.0
## The road leaves the runway about here.
const STRAIGHT_TO := 150.0
const SILL := Vector3(0, 0.80, 3.7)
const RAMP_DOWN := -0.215
const RAMP_UP := 1.1
## In the plane's own frame: a car with its middle in here is aboard.
const ABOARD := AABB(Vector3(-1.45, 0.0, 1.6), Vector3(2.9, 2.6, 4.6))
## Freight goes out this often while someone is this close behind.
const FREIGHT_EVERY := 2.6
const FREIGHT_REACH := 55.0
const FREIGHT_MOST := 7

var map: GameMap
## Seconds at which the wheels leave the runway.
var leaves_at := 77.0
var time := 0.0
var passenger: Car
## The chase is over: it shuts its ramp and flies on by itself.
var on_its_own := false

var _line: TrackLine
var _start := 0.0
var _look: Node3D
var _ramp: Node3D
var _props: Array[Node3D] = []
var _freight: Array[RigidBody3D] = []
var _next_freight := 1.5
var _closed := 0.0
var _seat_from := Transform3D.IDENTITY
var _dust := 0.0


func setup(on: GameMap, from_s: float, leave: float) -> void:
	map = on
	_line = on.routes.main
	_start = from_s + HEAD_START
	leaves_at = leave
	sync_to_physics = false
	collision_layer = Car.LAYER_SCENERY
	collision_mask = 0
	_look = Node3D.new()
	add_child(_look)
	TownKit.place(_look, AirPiece.part("cargo", "hull"), Transform3D.IDENTITY)
	_ramp = TownKit.place(_look, AirPiece.part("cargo", "ramp"), Transform3D(Basis(), SILL))
	for side: float in [-1.0, 1.0]:
		var at := Transform3D(Basis(), Vector3(3.2 * side, 4.02, -4.6))
		_props.append(TownKit.place(_look, AirPiece.part("cargo", "prop"), at))
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.74, 0.42)
	lamp.omni_range = 7.0
	lamp.light_energy = 2.2
	lamp.light_specular = 0.1
	_look.add_child(lamp)
	lamp.position = Vector3(0, 2.9, 1.8)
	# Walls, bulkhead and roof; the hold is hollow and its mouth is open.
	for b: Array in [
		[Vector3(-1.75, 2.0, -1.6), Vector3(0.3, 2.8, 10.6)],
		[Vector3(1.75, 2.0, -1.6), Vector3(0.3, 2.8, 10.6)],
		[Vector3(0, 2.0, -4.4), Vector3(3.2, 2.8, 5.0)],
		[Vector3(-1.95, 0.75, 0.3), Vector3(0.62, 1.3, 3.2)],
		[Vector3(1.95, 0.75, 0.3), Vector3(0.62, 1.3, 3.2)],
	]:
		TownKit.add_shape(self, TownKit.box(b[1]), Transform3D(Basis(), b[0]))
	# Deck and ramp, for wheels.
	TownKit.add_shape(self, TownKit.box(Vector3(2.9, 0.2, 5.6)), Transform3D(Basis(), Vector3(0, 0.7, 0.9)))
	var slope := Basis(Vector3.RIGHT, -RAMP_DOWN)
	var middle := SILL + slope * Vector3(0, -0.11, 1.7)
	TownKit.add_shape(self, TownKit.box(Vector3(2.7, 0.2, 3.4)), Transform3D(slope, middle))
	_place(0.0)
	Sfx.loop_on(self, &"jet", 0.5, 0.6)


## Race distance of the plane, on the same count as `Car.race_s`.
func race_at(t: float) -> float:
	var rush := maxf(t - (leaves_at - RUN_UP), 0.0)
	return HEAD_START + PACE * t + 0.5 * PUSH * rush * rush


## How far across the road it keeps, to clear wreckage it has seen come down.
func lateral_at(s: float) -> float:
	var out := 0.0
	# [piece, middle, half the stretch it keeps over, lateral]
	for w: Array in [[0, 82.0, 14.0, 9.6], [1, 303.0, 18.0, -10.2], [2, 514.0, 24.0, 4.2]]:
		if map.mask() & (1 << int(w[0])):
			var off := absf(_line.delta(w[1], s)) - float(w[2])
			out += float(w[3]) * (1.0 - smoothstep(0.0, 32.0, off))
	return out


func height_at(t: float) -> float:
	var up := maxf(t - leaves_at + 0.5, 0.0)
	return minf(2.2 * up * up + 0.6 * up, 60.0)


func frame_at(t: float) -> Transform3D:
	var gone := race_at(t) - race_at(leaves_at - RUN_UP)
	var s := _line.wrap_s(_start - HEAD_START + race_at(t))
	var here := _line.point(s, lateral_at(s))
	var way := (
		_line.point(s + 3.0, lateral_at(_line.wrap_s(s + 3.0))) - _line.point(s - 3.0, lateral_at(_line.wrap_s(s - 3.0)))
	)
	way.y = 0.0
	way = way.normalized()
	if t > leaves_at - RUN_UP:
		# Along the runway, and straight on where the road bends away from it.
		var began := _line.wrap_s(_start - HEAD_START + race_at(leaves_at - RUN_UP))
		var over := maxf(began + gone - STRAIGHT_TO, 0.0)
		if over > 0.0:
			here = _line.point(STRAIGHT_TO, lateral_at(STRAIGHT_TO)) + Vector3.RIGHT * over
		way = way.slerp(Vector3.RIGHT, smoothstep(STRAIGHT_TO - 40.0, STRAIGHT_TO, began + gone))
	here.y += height_at(t)
	var nose := 0.16 * smoothstep(leaves_at - 0.8, leaves_at + 0.6, t)
	return Transform3D(Basis.looking_at(way) * Basis(Vector3.RIGHT, nose), here)


## The mouth of the ramp, where a car has to get to.
func mouth() -> Vector3:
	return global_transform * Vector3(0, 0.4, 6.6)


func is_aboard(car: Car) -> bool:
	return passenger == null and ABOARD.has_point(global_transform.affine_inverse() * car.global_position)


func take_aboard(car: Car) -> void:
	passenger = car
	on_its_own = true
	car.controls_locked = true
	car.freeze = true
	car.collision_layer = 0
	car.collision_mask = 0
	_seat_from = global_transform.affine_inverse() * car.global_transform
	Sfx.play(&"metal_heavy", car.global_position, 0.6)


func advance(dt: float) -> void:
	time += dt
	_place(time)


func _place(t: float) -> void:
	global_transform = frame_at(t)


func _physics_process(dt: float) -> void:
	for i in 2:
		_props[i].rotate_object_local(Vector3.BACK, dt * 34.0)
	# Rocks a little on its tyres.
	_look.rotation.z = sin(time * 5.3) * 0.006
	_look.position.y = absf(sin(time * 8.1)) * 0.02
	if on_its_own:
		advance(dt)
		_closed = minf(_closed + dt / 1.2, 1.0)
	if passenger:
		var seat := Transform3D(Basis(), Vector3(0, 0.8 + passenger.spec.half.y, 0.6))
		var k := smoothstep(0.0, 0.5, _closed)
		passenger.global_transform = global_transform * _seat_from.interpolate_with(seat, k)
	_ramp.rotation.x = -lerpf(RAMP_DOWN, RAMP_UP, smoothstep(0.35, 1.0, _closed))
	_dust -= dt
	if _dust <= 0.0 and time > 0.0 and height_at(time) < 1.0:
		_dust = 0.3
		Fx.dust(get_parent(), global_transform * Vector3(0, 0.2, 9.0), 0.5, Color(0.55, 0.52, 0.48, 0.14), 4)


## Freight out of the back, one piece at a time, for whoever is `gap` metres behind.
func shed(dt: float, gap: float) -> void:
	_next_freight -= dt
	if _next_freight > 0.0 or gap > FREIGHT_REACH or gap < 13.0:
		return
	_next_freight = FREIGHT_EVERY
	if _freight.size() >= FREIGHT_MOST:
		_freight.pop_front().queue_free()
	var side: float = [-1.0, 0.6, 0.0, 1.0, -0.5][int(time * 7.0) % 5]
	var crate := RigidBody3D.new()
	crate.mass = 60.0
	crate.collision_layer = Car.LAYER_DEBRIS
	crate.collision_mask = Car.LAYER_GROUND | Car.LAYER_SCENERY | Car.LAYER_CAR | Car.LAYER_DEBRIS
	crate.angular_damp = 1.0
	var drum := int(time) % 2 == 0
	TownKit.add_shape(crate, TownKit.box(Vector3(0.62, 0.9, 0.62)), Transform3D(Basis(), Vector3(0, 0.45, 0)))
	TownKit.place(crate, AirPiece.part("drops", "drum") if drum else AirPiece.part("liner", "case_a"),
		Transform3D(Basis().scaled(Vector3.ONE * (1.0 if drum else 1.8)), Vector3.ZERO))
	get_parent().add_child(crate)
	crate.global_transform = global_transform * Transform3D(Basis(), Vector3(side * 0.6, 0.5, 8.0))
	# Slower than the plane, so it comes back at the chaser.
	crate.linear_velocity = -global_basis.z * PACE * 0.45 + global_basis.x * side * 3.0 + Vector3.UP * 1.5
	crate.angular_velocity = Vector3(3.0, side, 1.0)
	_freight.append(crate)
	Sfx.play(&"metal_medium", crate.global_position)
