extends Node
## Game-wide events. Systems listen here and never reach into each other.
## Emitted by the match, cars and map; heard by HUD, audio, camera and rumble.

signal round_started(round_number: int, is_decider: bool)
signal countdown(seconds_left: int)
signal racing_started
signal overtime_started
signal car_hit(car: Car, at: Vector3, strength: float)
signal panel_lost(car: Car, zone: int)
signal car_out(player: int, cause: StringName, at: Vector3)
signal car_reset(player: int)
signal choice_opened(player: int, kind: int, options: Array, seconds: float)
signal choice_moved(player: int, option: int)
signal choice_made(player: int, kind: int, option: int, was_auto: bool)
signal piece_cracked(piece: int, charges: int)
signal piece_warning(piece: int, seconds: float)
signal piece_falling(piece: int)
signal piece_impact(piece: int, at: Vector3, strength: float)
signal piece_down(piece: int)
signal small_drop_warning(at: Vector3, seconds: float)
signal small_drop_landed(at: Vector3)
signal weapon_picked(car: Car, weapon: StringName)
signal weapon_fired(car: Car, weapon: StringName)
signal weapon_moment(weapon: StringName, what: StringName, at: Vector3, strength: float)
signal explosion(at: Vector3, strength: float)
signal round_ended(winner: int, points: PackedInt32Array)
signal match_ended(winner: int, points: PackedInt32Array)
signal camera_shake(strength: float)

## True while a signal goes out that every computer in a networked match works out by
## itself, so the host must not pass it on as well.
var everywhere := false


func emit_everywhere(what: Signal, args: Array) -> void:
	var was := everywhere
	everywhere = true
	what.emit.callv(args)
	everywhere = was
