class_name CarVoice
extends AudioStreamPlayer3D
## Everything one car sounds like while it runs: engine layers, tyres, rubble, scraping.
## All of it goes through a single 3D player, and a loop is only decoded while it is heard.

const QUIET := 0.004
## Top of each gear as a share of top speed, revs at rest and flat out, and the revs each
## recorded layer was made at (see tools/audio/engines.py).
const ENGINES := {
	&"muscle": {
		"gears": [0.30, 0.54, 0.80, 1.12], "idle": 720.0, "red": 5200.0,
		"at": {&"idle": 720.0, &"on_low": 1500.0, &"on_mid": 2800.0, &"on_high": 4700.0,
			&"off_low": 1500.0, &"off_high": 4700.0},
		"db": 0.0
	},
	&"pickup": {
		"gears": [0.27, 0.50, 0.77, 1.12], "idle": 640.0, "red": 3450.0,
		"at": {&"idle": 640.0, &"on_low": 1200.0, &"on_mid": 2050.0, &"on_high": 3150.0,
			&"off_low": 1200.0, &"off_high": 3150.0},
		"db": 0.5
	},
	&"buggy": {
		"gears": [0.24, 0.42, 0.61, 0.82, 1.12], "idle": 1250.0, "red": 10200.0,
		"at": {&"idle": 1250.0, &"on_low": 3300.0, &"on_mid": 6000.0, &"on_high": 9400.0,
			&"off_low": 3300.0, &"off_high": 9400.0},
		"db": -2.0
	},
	&"hatch": {
		"gears": [0.25, 0.43, 0.62, 0.84, 1.12], "idle": 980.0, "red": 7300.0,
		"at": {&"idle": 980.0, &"on_low": 2300.0, &"on_mid": 4200.0, &"on_high": 6700.0,
			&"off_low": 2300.0, &"off_high": 6700.0},
		"db": -1.0
	},
	&"van": {
		"gears": [0.29, 0.52, 0.78, 1.12], "idle": 620.0, "red": 2550.0,
		"at": {&"idle": 620.0, &"on_low": 1050.0, &"on_mid": 1650.0, &"on_high": 2300.0,
			&"off_low": 1050.0, &"off_high": 2300.0},
		"db": 0.0
	},
	&"rod": {
		"gears": [0.34, 0.62, 0.86, 1.12], "idle": 840.0, "red": 6100.0,
		"at": {&"idle": 840.0, &"on_low": 1800.0, &"on_mid": 3300.0, &"on_high": 5600.0,
			&"off_low": 1800.0, &"off_high": 5600.0},
		"db": -0.5
	},
}
const ON_CHAIN: Array[StringName] = [&"idle", &"on_low", &"on_mid", &"on_high"]
const OFF_CHAIN: Array[StringName] = [&"idle", &"off_low", &"off_high"]
## How much the tyres still squeal on each ground.
const SQUEAL := {&"rubble": 0.25, &"snow": 0.05, &"ice": 0.12, &"sand": 0.05, &"wet": 0.4, &"boards": 0.8}
const SHIFT_SECONDS := 0.17
## Two of the same car never run at quite the same pitch.
const TUNING: Array[float] = [1.0, 0.972, 1.031, 0.948]

var car: Car
## Others step back when a person is driving somebody else.
var is_bot := false
var rpm := 0.0
var gear := 0
## 0 rolling, 1 pulling; eased so lifting off does not click.
var load_now := 0.0
## Loop name -> current level, 0 to 1. Tests read this.
var levels := {}
## What the tyres are on, one of SoundBank.GROUNDS, or empty for tarmac.
var ground := &""

var _bank: SoundBank
var _live := false
var _spec: Dictionary
var _ids := {}
var _shift := 0.0
var _scrape := 0.0
var _tick := 0
var _fire_was := false
var _was_empty := false
var _map_sound := {}
var _air := 0.0
## Seconds until the next misfire, and left of the current one.
var _miss_in := 1.0
var _miss := 0.0


func setup(for_car: Car, bank: SoundBank, live: bool) -> void:
	car = for_car
	_bank = bank
	_live = live
	_spec = ENGINES.get(car.spec.id, ENGINES[&"muscle"])
	rpm = _spec.idle
	for id in SoundBank.LAYERS + SoundBank.CAR_LOOPS:
		levels[id] = 0.0
	if live:
		# Read now, on the grid, and not when the revs first reach them.
		for id in SoundBank.LAYERS:
			bank.stream(SoundBank.engine_file(car.spec.id, id))
	bus = &"Engines"
	Sfx.place_in_world(self, 30.0)
	var poly := AudioStreamPolyphonic.new()
	poly.polyphony = 16
	stream = poly
	var runner := car.get_parent() as MatchRunner
	if runner and runner.map:
		_map_sound = SoundBank.MAPS.get(runner.map.id, {})
	if runner and runner.config:
		var people := runner.config.devices.any(func(d: int) -> bool: return d != GameConfig.DEVICE_BOT)
		is_bot = people and runner.config.is_bot(car.player)


func _ready() -> void:
	if _live:
		play()


func _process(dt: float) -> void:
	update_engine(dt)
	_update_tyres(dt)
	_watch_trigger()
	_watch_landing()
	if _live:
		_apply()


## Revs from road speed through a pretend gearbox. No clutch, no torque, just the tune.
func update_engine(dt: float) -> void:
	var gears: Array = _spec.gears
	var pace := absf(car.forward_speed) / car.spec.top_speed
	var throttle := 0.0 if car.out else car.input.throttle
	_shift = maxf(_shift - dt, 0.0)
	if _shift == 0.0:
		if gear < gears.size() - 1 and pace > gears[gear] * 0.97:
			gear += 1
			_shift = SHIFT_SECONDS
		elif gear > 0 and pace < gears[gear - 1] * 0.7:
			gear -= 1
			_shift = SHIFT_SECONDS * 0.5
	var turn: float = pace / gears[gear]
	if car.controls_locked:
		# On the grid the pedal only makes noise.
		turn = throttle * 0.62
	else:
		# Pulling away slips the clutch; wheels in the air or sliding spin up.
		turn = maxf(turn, throttle * 0.34)
		if car.grounded == 0:
			turn += 0.16 * throttle
		elif car.drifting:
			turn += 0.07 * throttle
	var want := lerpf(_spec.idle, _spec.red, clampf(turn, 0.0, 1.06))
	rpm = lerpf(rpm, want, 1.0 - exp(-dt * (13.0 if want > rpm else 7.0)))
	_cough(dt, throttle)
	var pull := throttle * (0.15 if _shift > 0.0 or _miss > 0.0 else 1.0)
	load_now = lerpf(load_now, pull, 1.0 - exp(-dt * 16.0))
	for id in SoundBank.LAYERS:
		levels[id] = 0.0
	if car.out:
		return
	var revs := clampf(inverse_lerp(_spec.idle, _spec.red, rpm), 0.0, 1.0)
	_spread(ON_CHAIN, load_now, lerpf(0.50, 1.0, revs))
	_spread(OFF_CHAIN, 1.0 - load_now, lerpf(0.42, 0.62, revs))


## A smoking engine drops a beat now and then; one on fire can hardly keep going.
func _cough(dt: float, throttle: float) -> void:
	_miss = maxf(_miss - dt, 0.0)
	var hurt := car.damage.total
	if hurt < CarDamage.SMOKE or car.out or car.controls_locked:
		return
	_miss_in -= dt * (0.4 + 0.6 * throttle)
	if _miss_in <= 0.0:
		_miss = randf_range(0.06, 0.14)
		_miss_in = randf_range(0.5, 1.5) * lerpf(2.0, 0.6, inverse_lerp(CarDamage.SMOKE, 1.0, hurt))
		Sfx.play(&"misfire", car.global_position, 0.4 + 0.6 * hurt)


## Share `amount` between the two layers either side of the current revs, equal power.
func _spread(chain: Array[StringName], amount: float, loud: float) -> void:
	var at: Dictionary = _spec.at
	var i := 0
	while i < chain.size() - 2 and rpm > at[chain[i + 1]]:
		i += 1
	var f := clampf(log(rpm / at[chain[i]]) / log(at[chain[i + 1]] / at[chain[i]]), 0.0, 1.0)
	# Hold each recording longer round its own speed; the mix of two is the weak spot.
	f = smoothstep(0.15, 0.85, f)
	var power := amount * loud * loud
	levels[chain[i]] = sqrt(levels[chain[i]] ** 2 + power * (1.0 - f))
	levels[chain[i + 1]] = sqrt(levels[chain[i + 1]] ** 2 + power * f)


func _update_tyres(dt: float) -> void:
	var speed := car.linear_velocity.length()
	var running := not car.freeze and not car.controls_locked
	var on_road := 1.0 if running and car.grounded > 0 else 0.0
	var slide := smoothstep(0.22, 0.75, car.drift_amount()) * clampf((speed - 4.0) / 10.0, 0.0, 1.0)
	if car.input.brake > 0.8 and car.forward_speed > 8.0:
		slide = maxf(slide, 0.3)
	if _tick % 6 == 0 and running:
		ground = _find_ground()
	_ease(&"skid", slide * on_road * SQUEAL.get(ground, 1.0) * 0.8, dt, 14.0)
	for id in SoundBank.GROUNDS:
		var under := 1.0 if id == ground else 0.0
		if id == &"wet":
			under = maxf(under, car.drag_factor)
		_ease(id, on_road * under * clampf(speed / 14.0, 0.0, 1.0), dt, 11.0)
	var burning := car.visible and car.damage.total >= CarDamage.FIRE
	_ease(&"car_fire", 0.9 if burning else 0.0, dt, 5.0)
	_tick += 1
	if _tick % 3 == 0:
		_scrape = 0.0
		if running and speed > 4.0 and car.get_contact_count() > 0:
			for body in car.get_colliding_bodies():
				if body is StaticBody3D:
					_scrape = clampf(speed / 20.0, 0.2, 0.9)
					break
	_ease(&"scrape", _scrape, dt, 16.0)


## A body may say what it is with meta `surface`; otherwise the map knows.
func _find_ground() -> StringName:
	var usual: StringName = _map_sound.get("rough", &"rubble") if car.on_rough else _map_sound.get("road", &"")
	if not _live or car.grounded == 0:
		return usual
	var from := car.global_position + Vector3.UP
	var q := PhysicsRayQueryParameters3D.create(
		from, from + Vector3.DOWN * 2.5, Car.LAYER_GROUND | Car.LAYER_SCENERY, [car.get_rid()]
	)
	var hit := car.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and hit.collider.has_meta(&"surface"):
		return hit.collider.get_meta(&"surface")
	return usual


func _watch_landing() -> void:
	var now := car.air_time()
	if now == 0.0 and _air > 0.28 and car.grounded > 0 and not car.freeze and not car.controls_locked:
		Sfx.play(&"landing", car.global_position, clampf(_air / 0.9, 0.35, 1.0))
	_air = now


func _ease(id: StringName, want: float, dt: float, rate: float) -> void:
	levels[id] = lerpf(levels[id], want, 1.0 - exp(-dt * rate))
	if want == 0.0 and levels[id] < QUIET:
		levels[id] = 0.0


## The trigger pulled on an empty weapon. The press that fires the last round is not that.
func _watch_trigger() -> void:
	var empty := car.weapon != null and car.weapon.is_empty()
	var fire := car.input.fire and not car.out and not car.controls_locked
	if fire and not _fire_was and empty and _was_empty:
		Sfx.play(&"dry_click", car.global_position)
	_fire_was = fire
	_was_empty = empty


func _apply() -> void:
	if not playing:
		play()
	var voice := get_stream_playback() as AudioStreamPlaybackPolyphonic
	if voice == null:
		return
	var tune := TUNING[car.player % TUNING.size()]
	var trim: float = _spec.db - (4.0 if is_bot else 0.0)
	for id: StringName in levels:
		var level: float = levels[id]
		var pitch := 1.0
		var db := linear_to_db(maxf(level, 0.0001))
		if _spec.at.has(id):
			pitch = clampf(rpm / _spec.at[id], 0.4, 2.2) * tune
			db += trim
		elif id == &"skid":
			pitch = (0.88 + 0.2 * clampf(car.linear_velocity.length() / 30.0, 0.0, 1.0)) * tune
		else:
			pitch = (0.8 + 0.35 * clampf(car.linear_velocity.length() / 30.0, 0.0, 1.0)) * tune
		var playing_id: int = _ids.get(id, -1)
		var alive := playing_id >= 0 and voice.is_stream_playing(playing_id)
		if level < QUIET:
			if alive:
				voice.stop_stream(playing_id)
				_ids.erase(id)
			continue
		if alive:
			voice.set_stream_volume(playing_id, db)
			voice.set_stream_pitch_scale(playing_id, pitch)
			continue
		var path := SoundBank.engine_file(car.spec.id, id) if _spec.at.has(id) else SoundBank.loop_file(id)
		var sound := _bank.stream(path)
		if sound:
			# Somewhere in the middle, so four alike never march in step.
			_ids[id] = voice.play_stream(sound, randf() * sound.get_length() * 0.9, db, pitch)
