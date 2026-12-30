class_name BeachLoot
extends Node3D
## One load of scrap worth stealing. Drive over it and it is yours.

signal taken

const REACH := 2.9
const FLY := 0.45

var is_taken := false

var _model: MeshInstance3D
var _thief: Car
var _from := Vector3.ZERO
var _t := 0.0


## at: a point above the ground, in world x and z.
func setup(kind: String, at: Vector3, turn: float) -> void:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 5.0, at + Vector3.DOWN * 5.0, Car.LAYER_GROUND)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	position = hit.position if not hit.is_empty() else at
	_model = TownKit.place(self, BeachPiece.art("loot", kind), Transform3D(Basis(Vector3.UP, turn), Vector3.ZERO))


func mark() -> Vector3:
	return global_position + Vector3.UP * 0.8


func watch(car: Car, dt: float) -> void:
	if not is_taken:
		var off := car.global_position - global_position
		if not car.out and Vector2(off.x, off.z).length() < REACH and absf(off.y) < 3.0:
			_take(car)
		return
	if not _model.visible:
		return
	# Up in an arc and into the car.
	_t += dt / FLY
	var to := _thief.global_position + Vector3.UP * 0.9
	_model.global_position = _from.lerp(to, minf(_t, 1.0)) + Vector3.UP * sin(minf(_t, 1.0) * PI) * 1.8
	_model.scale = Vector3.ONE * lerpf(1.0, 0.25, minf(_t, 1.0))
	if _t >= 1.0:
		_model.visible = false


func _take(car: Car) -> void:
	is_taken = true
	_thief = car
	_from = global_position
	Fx.sparks(get_parent(), global_position + Vector3.UP * 0.6, 14)
	Sfx.play(&"metal_medium", global_position, 0.7)
	taken.emit()
