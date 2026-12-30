class_name BreakerStrike
extends Node3D
## One blow of the breaker: wind-up, thrust, slow return.

const WIND_UP := 0.18
const THRUST := 0.09
const HOLD := 0.18
const BACK := 0.5
## Metres in front of the bumper that the head gets to.
const REACH := 2.3
const DAMAGE := 0.40
const SHOVE := 10.0

var car: Car
var rig: WeaponRig

## A copy on a joining computer: it moves the ram and hits nothing.
var replica := false

var _t := 0.0
var _landed := false
var _done := false


func _ready() -> void:
	add_to_group(NetProps.GROUP)


func nose() -> Vector3:
	return car.global_transform * Vector3(0, car.spec.box_height - 0.15, -car.spec.half.z)


## How far out the head is at time `t`.
static func reach_at(t: float) -> float:
	if t < WIND_UP:
		return -0.12 * t / WIND_UP
	t -= WIND_UP
	if t < THRUST:
		return REACH * t / THRUST
	t -= THRUST
	return REACH * (1.0 - smoothstep(HOLD, HOLD + BACK, t))


func _physics_process(dt: float) -> void:
	_t += dt
	if car.out:
		queue_free()
		return
	var out := reach_at(_t)
	if is_instance_valid(rig):
		rig.extend_ram(maxf(out - 0.45, minf(out, 0.0)))
	if replica:
		pass
	elif _t >= WIND_UP and not _landed and _t < WIND_UP + THRUST + HOLD:
		_landed = _hit(maxf(out, 0.3))
	elif _t >= WIND_UP + THRUST + HOLD and not _landed and not _done:
		_done = true
		Bus.weapon_moment.emit(&"breaker", &"miss", nose(), 0.5)
	if _t > WIND_UP + THRUST + HOLD + BACK:
		queue_free()


func _hit(out: float) -> bool:
	var fwd := car.forward()
	var from := nose()
	for r in Blow.rivals(get_tree(), car):
		for side: float in [0.0, -0.45, 0.45]:
			var along := 0.0
			while along <= out:
				var p := from + car.global_basis.x * side + fwd * along
				if Blow.gap(r, p) < 0.12:
					_strike(r, p, fwd)
					return true
				along += 0.25
	var q := PhysicsRayQueryParameters3D.create(from, from + fwd * out, Car.LAYER_SCENERY)
	var wall := car.get_world_3d().direct_space_state.intersect_ray(q)
	if wall.is_empty() or wall.normal.y > 0.6:
		return false
	Chips.spawn(get_parent(), wall.position, wall.normal, 1.0)
	car.apply_central_impulse(-fwd * car.mass * 6.0)
	Bus.weapon_moment.emit(&"breaker", &"hit", wall.position, 0.8)
	return true


func _strike(r: Car, at: Vector3, fwd: Vector3) -> void:
	var off := (at - r.global_position).cross(fwd).y
	Blow.strike(r, at, fwd, DAMAGE, fwd * SHOVE + Vector3.UP * 2.6, clampf(off * 1.6, -2.4, 2.4), car.player)
	car.apply_central_impulse(-fwd * car.mass * 2.0)
	Fx.sparks(get_parent(), at, 30)
	Fx.dust(get_parent(), at, 0.5, Color(0.7, 0.68, 0.64, 0.4), 8)
	Bus.weapon_moment.emit(&"breaker", &"hit", at, 1.0)
	Bus.camera_shake.emit(0.45)


func net_kind() -> StringName:
	return &"breaker"


func net_args() -> Array:
	return [car.player]


func net_anchor() -> int:
	return car.player


static func net_make(runner: MatchRunner, args: Array) -> Node3D:
	var strike := BreakerStrike.new()
	strike.replica = true
	strike.car = runner.cars[int(args[0])]
	for r: WeaponRig in strike.car.find_children("*", "WeaponRig", false, false):
		if r.weapon.id == &"breaker":
			strike.rig = r
			r.linger = 1.2
	runner.world.add_child(strike)
	return strike
