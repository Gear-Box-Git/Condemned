class_name CameraRocket
extends Node3D
## A demolition charge on a rocket, from the launcher beside the camera to a spot on the road
## picked when it was fired. The spot is ringed in the shooter's colour from the start and
## does not move: brake, or change lane. A roof in the way stops it.

const FLIGHT := 1.35
const RADIUS := 4.2
const DAMAGE := 0.04
const MORE_CLOSE := 0.13

var player := -1
var from := Vector3.ZERO
var to := Vector3.ZERO
var seconds := FLIGHT
## False where something overhead takes the hit: there is nothing to dodge below.
var on_road := true
## A copy on a joining computer: it flies the same path and does no harm.
var replica := false

var _t := 0.0
var _body: MeshInstance3D
var _closing: MeshInstance3D
var _ring: Node3D

static var _looks := {}


static func launch(runner: MatchRunner, who: int, at: Vector3) -> CameraRocket:
	var r := CameraRocket.new()
	r.player = who
	r.to = at
	var cam := runner.camera.global_transform
	# Out of a lower corner of the picture, the left one for P1 and P3.
	r.from = cam * Vector3(3.2 if who % 2 else -3.2, -2.2, -1.0)
	var q := PhysicsRayQueryParameters3D.create(r.from, at + Vector3.UP * 0.6, Car.LAYER_SCENERY)
	var roof := runner.get_world_3d().direct_space_state.intersect_ray(q)
	if not roof.is_empty():
		var whole := r.from.distance_to(at)
		r.to = roof.position
		r.seconds = FLIGHT * clampf(r.from.distance_to(roof.position) / whole, 0.2, 1.0)
		r.on_road = false
	runner.world.add_child(r)
	Bus.weapon_moment.emit(&"camera_rocket", &"launch", r.from, 0.9)
	return r


func _ready() -> void:
	add_to_group(NetProps.GROUP)
	_body = WeaponArt.part(&"rocket")
	add_child(_body)
	_body.add_child(_trail())
	if on_road:
		_mark()
	_fly()
	reset_physics_interpolation()


## What it looks like, for drawing once before the race.
static func looks() -> Array[Node3D]:
	return [_trail(), _hoop(0.9, 0)]


static func _trail() -> GPUParticles3D:
	var trail := GPUParticles3D.new()
	trail.amount = 14
	trail.lifetime = 0.35
	trail.local_coords = false
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3.BACK
	m.initial_velocity_min = 1.0
	m.initial_velocity_max = 3.0
	m.gravity = Vector3.ZERO
	m.scale_min = 0.5
	trail.process_material = m
	trail.draw_pass_1 = Fx.puff_mesh(0.55, Color(1.0, 0.6, 0.25, 0.7), 1.6)
	trail.position.z = 0.8
	return trail


## The outer ring is the reach of the blast. The inner one closes as the rocket comes.
func _mark() -> void:
	_ring = Node3D.new()
	_ring.top_level = true
	add_child(_ring)
	var hit := GroundPatch.ground_hit(get_world_3d(), to)
	var up: Vector3 = hit.normal if not hit.is_empty() else Vector3.UP
	_ring.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, up)), to + up * 0.2)
	var outer := _hoop(0.91, player)
	outer.scale = Vector3(RADIUS, 0.6, RADIUS)
	_closing = _hoop(0.82, player)
	_ring.add_child(outer)
	_ring.add_child(_closing)
	_ring.reset_physics_interpolation()
	if not replica:
		_ring.add_to_group(&"bot_avoid")
		_ring.set_meta(&"avoid_radius", RADIUS - 1.0)


static func _hoop(inner: float, who: int) -> MeshInstance3D:
	var key := [Palette.player(who), inner]
	if not _looks.has(key):
		var t := TorusMesh.new()
		t.inner_radius = inner
		t.outer_radius = 1.0
		t.rings = 40
		t.ring_segments = 5
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Palette.player(who)
		t.material = m
		_looks[key] = t
	var h := MeshInstance3D.new()
	h.mesh = _looks[key]
	h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return h


func _physics_process(dt: float) -> void:
	_t += dt
	_fly()
	if _t >= seconds and not replica:
		_burst()


## Its place depends on time alone, so that every computer flies it alike.
func _fly() -> void:
	var f := pow(clampf(_t / seconds, 0.0, 1.0), 1.5)
	var way := to - from
	var weave := way.cross(Vector3.UP).normalized() * sin(f * PI) * sin(_t * 9.0) * 0.5
	global_position = from + way * f + weave
	if way.length() > 0.1 and absf(way.normalized().y) < 0.99:
		global_basis = Basis.looking_at(way)
	_body.rotation.z = _t * 7.0
	if _closing:
		var size := lerpf(RADIUS, 0.6, clampf(_t / seconds, 0.0, 1.0))
		_closing.scale = Vector3(size, 0.6, size)


func _burst() -> void:
	var hit := false
	for car: Car in get_tree().get_nodes_in_group(&"cars"):
		var d := Blow.gap(car, to)
		if car.out or d > RADIUS:
			continue
		hit = true
		var k := 1.0 - d / RADIUS
		var away := car.global_position - to
		away = Vector3(away.x, 0, away.z).normalized()
		var spin := k * (1.2 if away.cross(car.forward()).y > 0.0 else -1.2)
		Blow.strike(
			car, Blow.nearest(car, to), away, DAMAGE + MORE_CLOSE * k,
			away * (1.5 + 4.5 * k) + Vector3.UP * (0.6 + 1.6 * k), spin, player
		)
	Bus.explosion.emit(to, 0.55)
	Fx.explosion(get_parent(), to, 0.6)
	Chips.spawn(get_parent(), to, Vector3.UP, 0.8)
	if hit:
		Bus.weapon_moment.emit(&"camera_rocket", &"hit", to, 1.0)
	queue_free()


# Online play


func net_kind() -> StringName:
	return &"rocket"


func net_args() -> Array:
	return [player, from, to, seconds, on_road, _t]


func net_still() -> bool:
	return true


## Skip ahead: a networked match heard of it this many seconds late.
func catch_up(late: float) -> void:
	_t += late
	_fly()
	reset_physics_interpolation()


static func net_make(runner: MatchRunner, args: Array) -> Node3D:
	var r := CameraRocket.new()
	r.replica = true
	r.player = int(args[0])
	r.from = args[1]
	r.to = args[2]
	r.seconds = float(args[3])
	r.on_road = bool(args[4])
	r._t = float(args[5])
	runner.world.add_child(r)
	return r
