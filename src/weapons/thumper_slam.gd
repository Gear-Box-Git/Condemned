class_name ThumperSlam
extends Node3D
## One blow of the thumper: the plate lifts, drops, and a ring of dust runs out.

const WIND_UP := 0.24
const REACH := 7.5
const SPREAD := 0.35

var car: Car
var rig: WeaponRig
## A copy on a joining computer: it moves the plate and the ring, and hits nothing.
var replica := false

var _t := 0.0
var _done := false
var _ring: MeshInstance3D

static var _ring_mesh: Mesh


## Height of the plate above the road at time `t`.
static func plate_at(t: float) -> float:
	if t < WIND_UP:
		return 0.3 + 0.14 * t / WIND_UP
	return 0.3 * smoothstep(WIND_UP + 0.15, WIND_UP + 0.6, t)


func _ready() -> void:
	add_to_group(NetProps.GROUP)


func _physics_process(dt: float) -> void:
	_t += dt
	if not is_instance_valid(car) or (car.out and not _done):
		queue_free()
		return
	if is_instance_valid(rig):
		rig.parts[&"thumper_foot"].position.y = plate_at(_t)
	if _t >= WIND_UP and not _done:
		_done = true
		_slam()
	if _ring:
		var f := clampf((_t - WIND_UP) / SPREAD, 0.0, 1.0)
		var size := lerpf(1.2, REACH, 1.0 - (1.0 - f) * (1.0 - f))
		_ring.scale = Vector3(size, lerpf(1.0, 0.25, f), size)
		_ring.transparency = f
	if _t > WIND_UP + 0.7:
		queue_free()


func _slam() -> void:
	var at := car.global_position
	if car.grounded == 0:
		# Nothing to push against.
		if not replica:
			Bus.weapon_moment.emit(&"thumper", &"miss", at, 0.5)
		return
	if replica:
		_show_ring(at)
		return
	for r in Blow.rivals(get_tree(), car):
		var d := Blow.gap(r, at + Vector3.UP * r.spec.box_height)
		if d > REACH or r.grounded == 0 or absf(r.global_position.y - at.y) > 2.0:
			continue
		var k := 1.0 - d / REACH
		var away := r.global_position - at
		away = Vector3(away.x, 0, away.z).normalized()
		var spin := (1.4 if away.cross(r.forward()).y > 0.0 else -1.4) * k
		Blow.strike(
			r, Blow.nearest(r, at), away, 0.04 + 0.11 * k, away * (2.0 + 5.5 * k) + Vector3.UP * (1.8 + 3.0 * k), spin,
			car.player
		)
	car.apply_central_impulse(Vector3.UP * car.mass * 1.6)
	_show_ring(at)
	for i in 8:
		var a := TAU * i / 8.0
		Fx.dust(get_parent(), at + Vector3(cos(a), 0, sin(a)) * 2.4, 0.45, Color(0.62, 0.57, 0.5, 0.35), 5)
	Chips.spawn(get_parent(), global_position, Vector3.UP, 1.0)
	Bus.weapon_moment.emit(&"thumper", &"slam", at, 1.0)
	Bus.camera_shake.emit(0.4)


func _show_ring(at: Vector3) -> void:
	global_position = GroundPatch.ground_at(get_world_3d(), at) + Vector3.UP * 0.08
	_ring = MeshInstance3D.new()
	_ring.mesh = ring_shape()
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)
	reset_physics_interpolation()


static func ring_shape() -> Mesh:
	if _ring_mesh == null:
		var t := TorusMesh.new()
		t.inner_radius = 0.9
		t.outer_radius = 1.0
		t.rings = 40
		t.ring_segments = 6
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.78, 0.71, 0.62, 0.7)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 1.0
		t.material = m
		_ring_mesh = t
	return _ring_mesh


func net_kind() -> StringName:
	return &"thumper"


func net_args() -> Array:
	return [car.player]


## It finds its own place under the car.
func net_still() -> bool:
	return true


static func net_make(runner: MatchRunner, args: Array) -> Node3D:
	var slam := ThumperSlam.new()
	slam.replica = true
	slam.car = runner.cars[int(args[0])]
	for r: WeaponRig in slam.car.find_children("*", "WeaponRig", false, false):
		if r.weapon.id == &"thumper":
			slam.rig = r
			r.linger = 1.0
	runner.world.add_child(slam)
	return slam
