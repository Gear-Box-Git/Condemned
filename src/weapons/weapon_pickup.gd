class_name WeaponPickup
extends Area3D
## A plate in the road with a weapon hovering over it: what you see is what you get. The
## next one comes a few seconds after it is taken.

const RESPAWN_SECONDS := 4.0

var offer: StringName
## On a computer that joined a networked match the host says who takes it.
var replica := false

var _wait := 0.0
var _slot := 0
var _taken := 0
var _round := 0
var _show: Node3D
var _halo: MeshInstance3D
var _spot := Vector2.ZERO
var _spot_for: Array = []

static var _halo_mesh: Mesh


func _ready() -> void:
	collision_layer = 0
	collision_mask = Car.LAYER_CAR
	_slot = get_tree().get_nodes_in_group(&"pickups").size()
	add_to_group(&"pickups")
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 1.7
	shape.shape = sphere
	shape.position.y = 0.8
	add_child(shape)
	add_child(WeaponArt.part(&"pallet"))
	_halo = MeshInstance3D.new()
	_halo.mesh = _ring()
	_halo.position.y = 0.09
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_halo)
	Bus.round_started.connect(_on_round)
	_stock()


## The order follows from the slot, the round and how often it was taken, so the same
## driving always gives the same weapons and a row of three always offers three kinds.
func _stock() -> void:
	var ids := Weapon.ids()
	offer = ids[(_slot + _slot / ids.size() * 3 + _taken * 5 + _round * 2) % ids.size()]
	if _show:
		_show.queue_free()
	_show = WeaponArt.display(offer)
	_show.position.y = 1.0
	add_child(_show)


func _on_round(number: int, _decider: bool) -> void:
	_round = number - 1
	_taken = 0
	_wait = 0.0
	_stock()


func is_ready() -> bool:
	return _wait <= 0.0


## Where along and across the road it lies. Searching the whole lap is slow and every bot asks
## many times a second, so the answer is kept until the plate or the road moves.
func road_spot(line: TrackLine) -> Vector2:
	var now := [line, line.revision, global_position]
	if _spot_for != now:
		_spot_for = now
		_spot = line.project(global_position)
	return _spot


func _physics_process(dt: float) -> void:
	if _wait > 0.0:
		_wait -= dt
		if _wait <= 0.0:
			_stock()
	_show.visible = _wait <= 0.0
	_halo.visible = _show.visible
	_show.rotate_y(dt * 1.6)
	if _wait > 0.0 or replica:
		return
	for body in get_overlapping_bodies():
		var car := body as Car
		if car == null or car.out or car.weapon != null:
			continue
		car.weapon = Weapon.create(offer, car, get_parent().get(&"world"))
		take()
		Bus.weapon_picked.emit(car, offer)
		return


func take() -> void:
	_taken += 1
	_wait = RESPAWN_SECONDS


## A glowing edge, so a pick-up can be seen from the back of the pack.
static func _ring() -> Mesh:
	if _halo_mesh == null:
		var t := TorusMesh.new()
		t.inner_radius = 0.86
		t.outer_radius = 0.96
		t.rings = 24
		t.ring_segments = 6
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(1.25, 0.6, 0.04)
		t.material = m
		_halo_mesh = t
	return _halo_mesh
