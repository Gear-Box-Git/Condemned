class_name DemolitionPiece
extends Node3D
## A big piece: A, B or C. Subclasses supply looks and motion; this base owns the state
## machine, the 3 s warning, the marker and wrecking whatever is underneath.
##
## The rule that keeps falls identical: _pose(t) must depend on t alone. No physics, no
## random numbers without a fixed seed.

enum State { STANDING, WARNING, FALLING, DOWN }

const WARNING_SECONDS := 3.0

var index := 0
var title := ""
var charges := 0
var state := State.STANDING
## Seconds from release to rest.
var fall_seconds := 3.0
## World XZ outline of everything the fall can crush.
var landing_zone := PackedVector2Array()
## Where the letter badge floats while standing and once down.
var badge_standing := Vector3.ZERO
var badge_down := Vector3.ZERO

var _t := 0.0
var _marker: LandingMarker


## One crushing volume at time t.
class Hazard:
	extends RefCounted
	var xform := Transform3D.IDENTITY
	var half := Vector3.ONE

	func _init(x: Transform3D, h: Vector3) -> void:
		xform = x
		half = h

	func holds(p: Vector3, margin: float) -> bool:
		var l := (xform.affine_inverse() * p).abs()
		return l.x < half.x + margin and l.y < half.y + margin and l.z < half.z + margin


## Override: show crack stage 0, 1 or 2 (after that many charges).
func _show_cracks(_stage: int) -> void:
	pass


## Override: place every moving part for `t` seconds after release (0..fall_seconds).
func _pose(_t: float) -> void:
	pass


## Override: volumes that wreck cars at time t.
func _hazards(_t: float) -> Array[Hazard]:
	return []


## Override: swap to wreckage; enable its collision and disable the standing collision.
func _set_down(_down: bool) -> void:
	pass


## Override: [[time, position, strength], ...] of hits, for dust, sound and shake.
func impacts() -> Array:
	return []


func set_charges(count: int, animate: bool) -> void:
	charges = count
	if count < MatchRules.CHARGES_TO_FALL:
		_show_cracks(count)
		if animate:
			Bus.piece_cracked.emit(index, count)
	elif animate:
		_begin_warning()
	else:
		_finish()


func reset_piece() -> void:
	charges = 0
	state = State.STANDING
	_clear_marker()
	_set_down(false)
	_show_cracks(0)
	_pose(0.0)


## Skip ahead in the warning: a networked match heard of it this many seconds late.
func catch_up(seconds: float) -> void:
	if state == State.WARNING:
		_t += seconds


func is_busy() -> bool:
	return state == State.WARNING or state == State.FALLING


func badge_position() -> Vector3:
	return badge_down if state == State.DOWN else badge_standing


func _begin_warning() -> void:
	state = State.WARNING
	_t = 0.0
	_marker = LandingMarker.new()
	_marker.outline = landing_zone
	get_parent().add_child(_marker)
	Bus.piece_warning.emit(index, WARNING_SECONDS)


func _physics_process(dt: float) -> void:
	if state == State.WARNING:
		_t += dt
		if _t >= WARNING_SECONDS:
			state = State.FALLING
			_t = 0.0
			Bus.emit_everywhere(Bus.piece_falling, [index])
	elif state == State.FALLING:
		var before := _t
		_t += dt
		_pose(minf(_t, fall_seconds))
		for i: Array in impacts():
			if i[0] > before and i[0] <= _t:
				Bus.emit_everywhere(Bus.piece_impact, [index, i[1], i[2]])
		_crush()
		if _t >= fall_seconds:
			_finish()
			Bus.piece_down.emit(index)


func _crush() -> void:
	var hazards := _hazards(_t)
	for car: Car in get_tree().get_nodes_in_group(&"cars"):
		if car.out:
			continue
		for h in hazards:
			if h.holds(car.global_position + Vector3.UP * 0.7, 0.9):
				car.set_meta(&"crushed", true)
				break


func _finish() -> void:
	state = State.DOWN
	_clear_marker()
	_pose(fall_seconds)
	_set_down(true)


func _clear_marker() -> void:
	if _marker:
		_marker.queue_free()
		_marker = null
