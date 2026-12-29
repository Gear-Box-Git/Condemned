class_name Weapon
extends RefCounted
## A held weapon. The car calls tick() every physics frame; subclasses act in _use().
## Spawned things (rivets, dynamite, patches) are added under `world`, which the match
## clears between rounds; anything in the group "keep" stays until the match ends.

var car: Car
var world: Node3D
var id: StringName
var ammo := 1
var cooldown := 0.4

var _wait := 0.0
var _was_down := false


static func ids() -> Array[StringName]:
	return [&"rivet_gun", &"dynamite"]


static func create(weapon_id: StringName, owner_car: Car, in_world: Node3D) -> Weapon:
	var script: GDScript = load("res://src/weapons/%s.gd" % weapon_id)
	var w: Weapon = script.new()
	w.id = weapon_id
	w.car = owner_car
	w.world = in_world
	return w


## True for hold-to-fire weapons.
func _automatic() -> bool:
	return false


## Do the thing. Return false to keep the ammo.
func _use() -> bool:
	return true


func tick(dt: float, fire: bool) -> void:
	_wait -= dt
	if fire and _wait <= 0.0 and ammo > 0 and (_automatic() or not _was_down):
		if _use():
			ammo -= 1
			_wait = cooldown
			Bus.weapon_fired.emit(car, id)
	_was_down = fire


func is_empty() -> bool:
	return ammo <= 0


## Bots ask this instead of knowing every weapon: should it fire now?
func bot_wants_fire(_rivals: Array[Car]) -> bool:
	return false
