class_name Rumble
extends Node
## Controller vibration for people in the match, scaled by the rumble setting.

var runner: MatchRunner


static func pulse(device: int, strength: float, seconds: float) -> void:
	var k := clampf(strength, 0.0, 1.0) * float(Saves.setting("rumble"))
	if device >= 0 and k > 0.02:
		Input.start_joy_vibration(device, k * 0.7, k * k, seconds)


static func stop_all() -> void:
	for device in Input.get_connected_joypads():
		Input.stop_joy_vibration(device)


func _ready() -> void:
	Bus.car_hit.connect(func(car: Car, _at: Vector3, s: float) -> void: _one(car.player, 0.25 + s, 0.16))
	Bus.panel_lost.connect(func(car: Car, _zone: int) -> void: _one(car.player, 0.7, 0.25))
	Bus.car_out.connect(func(p: int, _cause: StringName, _at: Vector3) -> void: _one(p, 1.0, 0.5))
	Bus.weapon_fired.connect(func(car: Car, _id: StringName) -> void: _one(car.player, 0.25, 0.08))
	Bus.explosion.connect(_near)
	Bus.piece_warning.connect(func(_i: int, _s: float) -> void: _all(0.2, 0.6))
	Bus.piece_impact.connect(func(_i: int, _at: Vector3, s: float) -> void: _all(0.4 + s * 0.6, 0.5))


func _exit_tree() -> void:
	stop_all()


func _one(player: int, strength: float, seconds: float) -> void:
	pulse(runner.config.devices[player], strength, seconds)


func _all(strength: float, seconds: float) -> void:
	for p in MatchRules.PLAYERS:
		_one(p, strength, seconds)


func _near(at: Vector3, strength: float) -> void:
	for car in runner.cars:
		var close := 1.0 - car.global_position.distance_to(at) / 25.0
		if close > 0.0 and not car.out:
			_one(car.player, strength * close, 0.3)
