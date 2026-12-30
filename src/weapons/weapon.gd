class_name Weapon
extends RefCounted
## A held weapon. The car calls tick() every physics frame; subclasses act in _use().
## Spawned things (rivets, dynamite, patches) are added under `world`, which the match
## clears between rounds; anything in the group "keep" stays until the match ends.

static var _scripts := {}

var car: Car
var world: Node3D
var id: StringName
var ammo := 1
var cooldown := 0.4
## The model on the car. It goes by itself when the car no longer holds this weapon.
var rig: WeaponRig
## True while something is under way that _running() looks after: a ball on its chain, a
## magnet pulling. _use() is not called meanwhile. Set ammo to 0 when it is over.
var active := false

var _wait := 0.0
var _was_down := false


static func ids() -> Array[StringName]:
	return [
		&"rivet_gun", &"ball_and_chain", &"tipper", &"crash_cage", &"road_saw", &"wet_cement",
		&"tow_hook", &"dynamite", &"girder", &"magnet", &"thumper", &"breaker"
	]


## Kept once read: a script nobody holds is dropped, and read again at the next pick-up.
static func script_of(weapon_id: StringName) -> GDScript:
	if not _scripts.has(weapon_id):
		_scripts[weapon_id] = load("res://src/weapons/%s.gd" % weapon_id)
	return _scripts[weapon_id]


static func create(weapon_id: StringName, owner_car: Car, in_world: Node3D) -> Weapon:
	var w: Weapon = script_of(weapon_id).new()
	w.id = weapon_id
	w.car = owner_car
	w.world = in_world
	w.rig = WeaponRig.new()
	w.rig.weapon = w
	owner_car.add_child(w.rig)
	return w


## True for hold-to-fire weapons.
func _automatic() -> bool:
	return false


## Do the thing. Return false to keep the ammo.
func _use() -> bool:
	return true


## Called every frame while `active`. `pressed` is true on the frame fire goes down.
func _running(_dt: float, _pressed: bool) -> void:
	pass


func tick(dt: float, fire: bool) -> void:
	_wait -= dt
	var pressed := fire and not _was_down
	_was_down = fire
	if active:
		_running(dt, pressed)
	elif fire and _wait <= 0.0 and ammo > 0 and (_automatic() or pressed):
		if _use():
			ammo -= 1
			_wait = cooldown
			Bus.weapon_fired.emit(car, id)


func is_empty() -> bool:
	return ammo <= 0


## Bots ask this instead of knowing every weapon: should it fire now?
func bot_wants_fire(_rivals: Array[Car]) -> bool:
	return false


## True if a car is within `reach` ahead and less than `off` metres out of the line of fire.
func lined_up(r: Car, reach: float, off: float) -> bool:
	var to := r.global_position - car.global_position
	var d := to.length()
	return d < reach and to.normalized().dot(car.forward()) > cos(atan2(off, d))


## Asked when another weapon hits this car. True if this one takes the blow instead.
func absorb(_damage: float) -> bool:
	return false
