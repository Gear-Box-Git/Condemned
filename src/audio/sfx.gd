extends Node
## All sound goes through here. The rest of the game emits Bus events or calls play();
## it never touches players or buses.
##
## Events and their files are in SoundBank, a car's running noise in CarVoice. Buses:
## Master (limiter) > Music, Effects > Engines. With no sound card, as in headless tests,
## nothing is loaded or played.

const FLAT_POOL := 8
const WORLD_POOL := 24
## How far each stem waits before joining, as (starts, fully in) of the intensity.
const STEM_RANGE: Array[Vector2] = [Vector2(-1.0, 0.0), Vector2(0.06, 0.14), Vector2(0.26, 0.42), Vector2(0.58, 0.78)]
## Bus.weapon_moment, as "weapon what", and the event that answers it.
const MOMENTS := {
	"rivet_gun chip": &"chip", "dynamite land": &"dynamite_land",
	"ball_and_chain drop": &"chain_drop", "ball_and_chain hit": &"chain_hit",
	"ball_and_chain clang": &"chain_clang", "ball_and_chain release": &"chain_release",
	"magnet hum": &"magnet_hum", "magnet grab": &"magnet_grab",
	"magnet throw": &"magnet_throw", "magnet hit": &"metal_medium",
	"wet_cement pour": &"cement_pour", "wet_cement splash": &"cement_splash", "wet_cement set": &"cement_set",
	"breaker charge": &"breaker_charge", "breaker hit": &"breaker_hit", "breaker miss": &"breaker_miss",
	"road_saw launch": &"saw_launch", "road_saw bounce": &"saw_bounce", "road_saw bite": &"saw_bite",
	"road_saw break": &"breaker_miss", "tow_hook fire": &"hook_fire", "tow_hook latch": &"magnet_grab",
	"tow_hook yank": &"hook_snap", "tow_hook snap": &"hook_snap",
	"thumper charge": &"breaker_charge", "thumper slam": &"thumper_slam", "thumper miss": &"breaker_miss",
	"tipper dump": &"blocks_dump", "tipper knock": &"block_knock",
	"crash_cage deploy": &"cage_deploy", "crash_cage block": &"cage_block", "crash_cage drop": &"chain_release",
	"girder extend": &"cage_deploy", "girder hit": &"girder_hit", "girder snap": &"chain_clang",
	"camera_rocket ready": &"rocket_ready", "camera_rocket launch": &"rocket_launch",
	"camera_rocket hit": &"metal_heavy"
}
const MUSIC_DB := 0.0
const ENGINES_DB := -0.5

## True when playing would be wasted. Tests may turn it off.
var silent := false
var bank := SoundBank.new()
var voices: Array[CarVoice] = []

var _flat: Array[AudioStreamPlayer] = []
var _world: Array[AudioStreamPlayer3D] = []
## player node -> [event, priority, start order]
var _busy := {}
var _order := 0
var _clock := 0.0
var _last_time := {}
var _last_pick := {}
var _known_missing := {}
## [clock time, event, at, strength] waiting to sound.
var _later: Array[Array] = []
var _last_hit := {"time": -1.0, "at": Vector3.INF, "strength": 0.0}

var _music: AudioStreamPlayer
var _muffle := AudioEffectLowPassFilter.new()
## The track in the player, and the one play_music() asked for by name.
var _track := &""
var _named_track := &""
var _stems: AudioStreamSynchronized
var _stem_level: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _music_on := false
var _music_fade := 0.0
var _asked := 0.0
var _racing := false
var _overtime := false
var _decider := false
var _charges := {}
var _alive := 4

var _wind: AudioStreamPlayer
var _place: AudioStreamPlayer
var _alarm: AudioStreamPlayer
var _alarm_level := 0.0
## The helicopter that carries the camera, heard while someone is at its launcher.
var _rotor: AudioStreamPlayer
var _rotor_level := 0.0
## bus -> [depth now, depth wanted, seconds to hold, dB per second back]
var _ducks := {&"music": [0.0, 0.0, 0.0, 6.0], &"engines": [0.0, 0.0, 0.0, 6.0]}


func _ready() -> void:
	# Menus click and music plays on while the game is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS
	silent = AudioServer.get_driver_name() == "Dummy" and not OS.has_feature("movie")
	_make_buses()
	for i in FLAT_POOL:
		_flat.append(_flat_player(&"Effects"))
	for i in WORLD_POOL:
		var p := AudioStreamPlayer3D.new()
		p.bus = &"Effects"
		p.process_mode = Node.PROCESS_MODE_PAUSABLE
		place_in_world(p, 30.0)
		add_child(p)
		_world.append(p)
	_music = _flat_player(&"Music")
	_wind = _flat_player(&"Effects")
	_place = _flat_player(&"Effects")
	_alarm = _flat_player(&"Effects")
	_alarm.process_mode = Node.PROCESS_MODE_PAUSABLE
	_rotor = _flat_player(&"Engines")
	_rotor.process_mode = Node.PROCESS_MODE_PAUSABLE
	_listen()
	Saves.changed.connect(_apply_settings)
	# Saves loads after this node; its settings are there a moment later.
	_apply_settings.call_deferred()


# Public


## Play an event from SoundBank. Leave `at` out for sounds with no place in the world.
## `strength` 0 to 1 sets how loud and heavy it is.
func play(event: StringName, at := Vector3.INF, strength := 1.0) -> void:
	if silent:
		return
	if not SoundBank.EVENTS.has(event):
		if not _known_missing.has(event):
			_known_missing[event] = true
			push_warning("No sound event called %s" % event)
		return
	var e: Array = SoundBank.EVENTS[event]
	if _clock - _last_time.get(event, -10.0) < e[7]:
		return
	var in_world: bool = e[6] > 0.0 and at.is_finite()
	var player := _claim(event, e, _world if in_world else _flat)
	if player == null:
		return
	var files := SoundBank.files_of(event)
	var pick := randi() % files.size()
	if files.size() > 1 and pick == _last_pick.get(event, -1):
		pick = (pick + 1) % files.size()
	var sound := bank.stream(files[pick])
	if sound == null:
		return
	_last_pick[event] = pick
	_last_time[event] = _clock
	_order += 1
	_busy[player] = [event, e[4], _order]
	var force := clampf(strength, 0.0, 1.0)
	player.stream = sound
	player.volume_db = e[2] + lerpf(-9.0, 0.0, force) + randf_range(-1.0, 1.0) * (1.0 if e[5] > 0.0 else 0.0)
	player.pitch_scale = 1.0 + randf_range(-e[5], e[5]) + (1.0 - force) * e[5]
	if in_world:
		player.unit_size = e[6]
		player.global_position = at
	player.play()


## A long noise that belongs to something in the world: fire, water, a rolling wheel. Call it
## whenever the level or pitch changes; 0 stops it, and it goes when the node goes.
## Loops are in SoundBank.OBJECT_LOOPS.
func loop_on(node: Node3D, id: StringName, level := 1.0, pitch := 1.0) -> void:
	if silent or not is_instance_valid(node):
		return
	var title := "Loop_" + id
	var p := node.get_node_or_null(title) as AudioStreamPlayer3D
	if level <= 0.001:
		if p:
			p.stop()
		return
	if p == null:
		if not SoundBank.OBJECT_LOOPS.has(id):
			push_warning("No loop called %s" % id)
			return
		p = AudioStreamPlayer3D.new()
		p.name = title
		p.bus = &"Effects"
		p.stream = bank.stream(SoundBank.loop_file(id))
		place_in_world(p, 40.0)
		node.add_child(p)
	p.volume_db = linear_to_db(minf(level, 1.0))
	p.pitch_scale = clampf(pitch, 0.25, 4.0)
	if not p.playing:
		p.play(randf() * p.stream.get_length() if p.stream else 0.0)


## Engine, tyre and scrape loops follow the car until it leaves the tree.
func attach_car(car: Car) -> void:
	if voices.is_empty():
		_new_match()
	var voice := CarVoice.new()
	voice.setup(car, bank, not silent)
	voices.append(voice)
	voice.tree_exiting.connect(func() -> void: voices.erase(voice))
	car.add_child(voice)


## Loads every sound a match on this map may need, so that none is read from disk mid-race.
func prepare(map: GameMap) -> void:
	if silent:
		return
	for file in _files_for(map):
		bank.stream(file)


## 0 calm, 1 everything is falling down. The match already drives this by itself; what is
## set here is a floor under that, for menus and special moments.
func set_music_intensity(level: float) -> void:
	_asked = clampf(level, 0.0, 1.0)


## Starts by itself with a round. Menus may call these. With no name the map picks the track,
## and with no map it is the menu track.
func play_music(track := &"") -> void:
	_named_track = track if SoundBank.TRACKS.has(track) else &""
	_music_on = true


func stop_music() -> void:
	_music_on = false


func music_intensity() -> float:
	var own := 0.12
	for piece: int in _charges:
		own += 0.22 if _charges[piece] >= MatchRules.CHARGES_TO_FALL else 0.07 * _charges[piece]
	if _overtime:
		own += 0.28
	if _decider:
		own += 0.2
	if _racing and _alive <= 2:
		own += 0.16
	elif _racing and _alive == 3:
		own += 0.05
	if not _racing:
		own *= 0.45
	return clampf(maxf(own, _asked), 0.0, 1.0)


## How many copies of an event are sounding.
func count(event: StringName) -> int:
	var n := 0
	for p: Node in _busy:
		if _busy[p][0] == event and p.playing:
			n += 1
	return n


## Settings shared by every sound in the world. The camera hangs 17 to 60 m from the cars,
## so sounds keep their level a long way out and are not dulled by distance.
static func place_in_world(p: AudioStreamPlayer3D, metres: float) -> void:
	p.unit_size = metres
	p.max_db = 3.0
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.attenuation_filter_cutoff_hz = 20500.0
	p.panning_strength = 1.4
	p.area_mask = 0


# Buses and settings


func _make_buses() -> void:
	for pair: Array in [[&"Music", &"Master"], [&"Effects", &"Master"], [&"Engines", &"Effects"]]:
		if AudioServer.get_bus_index(pair[0]) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, pair[0])
			AudioServer.set_bus_send(i, pair[1])
	# Heard through a wall while the game is paused.
	_muffle.cutoff_hz = 700.0
	var music := AudioServer.get_bus_index(&"Music")
	AudioServer.add_bus_effect(music, _muffle)
	AudioServer.set_bus_effect_enabled(music, AudioServer.get_bus_effect_count(music) - 1, false)
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) is AudioEffectHardLimiter:
			return
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -1.0
	limiter.release = 0.15
	AudioServer.add_bus_effect(0, limiter)


func _apply_settings() -> void:
	for pair: Array in [[&"Master", "master"], [&"Music", "music"], [&"Effects", "effects"]]:
		var i := AudioServer.get_bus_index(pair[0])
		var level := clampf(float(Saves.setting(pair[1])), 0.0, 1.0)
		AudioServer.set_bus_mute(i, level <= 0.0)
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(level, 0.001)))


func _flat_player(to_bus: StringName) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = to_bus
	add_child(p)
	return p


# Voices


## A free player, or the one that matters least. Null when everything playing matters more.
func _claim(event: StringName, e: Array, pool: Array) -> Node:
	var free: Node = null
	var oldest: Node = null
	var weakest: Node = null
	var same := 0
	for p: Node in pool:
		if not p.playing:
			_busy.erase(p)
			free = p
			continue
		var b: Array = _busy.get(p, [&"", 0, 0])
		if b[0] == event:
			same += 1
			if oldest == null or b[2] < _busy[oldest][2]:
				oldest = p
		if weakest == null or b[1] < _busy[weakest][1] or (b[1] == _busy[weakest][1] and b[2] < _busy[weakest][2]):
			weakest = p
	if same >= e[3]:
		return oldest
	if free:
		return free
	return weakest if weakest and _busy[weakest][1] <= e[4] else null


func _after(seconds: float, event: StringName, at := Vector3.INF, strength := 1.0) -> void:
	if not silent:
		_later.append([_clock + seconds, event, at, strength])


func _hush(event: StringName, seconds: float) -> void:
	for p: Node in _busy:
		if _busy[p][0] == event and p.playing:
			var t := create_tween()
			t.tween_property(p, "volume_db", -50.0, seconds)
			t.tween_callback(p.stop)
			_busy[p][0] = &""


## Push `who` down by `db` for a while, then let it back up.
func _duck(who: StringName, db: float, hold: float, back := 6.0) -> void:
	var d: Array = _ducks[who]
	if db >= d[1]:
		d[1] = db
		d[2] = maxf(d[2], hold)
		d[3] = back


# Every frame


func _process(dt: float) -> void:
	if silent:
		return
	if not get_tree().paused:
		_clock += dt
		for i in range(_later.size() - 1, -1, -1):
			if _later[i][0] <= _clock:
				var due: Array = _later.pop_at(i)
				play(due[1], due[2], due[3])
	for who: StringName in _ducks:
		var d: Array = _ducks[who]
		d[2] -= dt
		if d[2] <= 0.0:
			d[1] = maxf(d[1] - d[3] * dt, 0.0)
		d[0] = move_toward(d[0], d[1], dt * 240.0)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(&"Engines"), ENGINES_DB - _ducks[&"engines"][0])
	_update_music(dt)
	_update_ambience(dt)


func _update_music(dt: float) -> void:
	# With the cars gone the match is over, unless a menu asked for music.
	var wanted := _music_on and (not voices.is_empty() or _asked > 0.0 or _named_track != &"")
	var next := _wanted_track()
	if _music.playing and next != _track:
		wanted = false
	_music_fade = move_toward(_music_fade, 1.0 if wanted else 0.0, dt / (0.4 if wanted else (0.7 if _music_on else 2.0)))
	if _music_fade <= 0.0:
		if _music.playing:
			_music.stop()
		return
	if not _music.playing:
		_start_music(next)
	var music := AudioServer.get_bus_index(&"Music")
	var paused := get_tree().paused and not voices.is_empty()
	if AudioServer.is_bus_effect_enabled(music, 0) != paused:
		AudioServer.set_bus_effect_enabled(music, 0, paused)
	var level := music_intensity()
	for i: int in SoundBank.TRACKS[_track].size():
		var span := STEM_RANGE[i]
		var want := smoothstep(span.x, span.y, level)
		_stem_level[i] = move_toward(_stem_level[i], want, dt / (0.7 if want > _stem_level[i] else 2.5))
		_stems.set_sync_stream_volume(i, linear_to_db(maxf(_stem_level[i], 0.0001)))
	_music.volume_db = MUSIC_DB + linear_to_db(_music_fade) - _ducks[&"music"][0]


func _wanted_track() -> StringName:
	if _named_track != &"":
		return _named_track
	var map := _map()
	return SoundBank.MENU_TRACK if map == null else SoundBank.MAPS.get(map.id, {}).get("track", &"notice")


func _start_music(track: StringName) -> void:
	_track = track
	var stems: Array = SoundBank.TRACKS[track]
	_stems = AudioStreamSynchronized.new()
	_stems.stream_count = stems.size()
	for i in stems.size():
		_stems.set_sync_stream(i, bank.stream(SoundBank.stem_file(track, stems[i])))
	_music.stream = _stems
	_music.play()


func _update_ambience(dt: float) -> void:
	var pace := 0.0
	var danger := 0.0
	for v in voices:
		if v.car.out:
			continue
		pace = maxf(pace, absf(v.car.forward_speed) / v.car.spec.top_speed)
		var runner := v.car.get_parent() as MatchRunner
		if runner and runner.line and runner.line.active:
			danger = maxf(danger, 1.0 - clampf((v.car.race_s - runner.line.race_s - 3.0) / 13.0, 0.0, 1.0))
	_loop(_wind, &"wind", 0.0 if voices.is_empty() else lerpf(0.35, 0.8, clampf(pace, 0.0, 1.0)))
	var map := _map()
	_loop(_place, &"", 0.0 if map == null else 0.9, SoundBank.place_file(map.id) if map else "")
	_alarm_level = move_toward(_alarm_level, danger, dt * 4.0)
	_loop(_alarm, &"line_alarm", _alarm_level * 0.7)
	var manned := not get_tree().get_nodes_in_group(Gunner.GROUP).is_empty()
	_rotor_level = move_toward(_rotor_level, 1.0 if manned else 0.0, dt * 0.8)
	_loop(_rotor, &"rotor", _rotor_level * 0.55)


func _loop(p: AudioStreamPlayer, id: StringName, level: float, path := "") -> void:
	if level <= 0.001:
		if p.playing:
			p.stop()
		return
	p.volume_db = linear_to_db(level)
	if not p.playing:
		p.stream = bank.stream(path if path != "" else SoundBank.loop_file(id))
		p.play()


# What the game tells us


func _listen() -> void:
	Bus.round_started.connect(_on_round_started)
	Bus.countdown.connect(func(_n: int) -> void: play(&"countdown"))
	Bus.racing_started.connect(_on_racing_started)
	Bus.overtime_started.connect(_on_overtime)
	Bus.car_hit.connect(_on_car_hit)
	Bus.panel_lost.connect(func(car: Car, _zone: int) -> void: play(&"panel_rip", car.global_position))
	Bus.car_out.connect(_on_car_out)
	Bus.car_reset.connect(_on_car_reset)
	Bus.choice_opened.connect(func(_p: int, _k: int, _o: Array, _s: float) -> void: play(&"ui_choose"))
	Bus.choice_moved.connect(func(_p: int, _o: int) -> void: play(&"ui_move"))
	Bus.choice_made.connect(_on_choice_made)
	Bus.piece_cracked.connect(_on_piece_cracked)
	Bus.piece_warning.connect(_on_piece_warning)
	Bus.piece_falling.connect(func(piece: int) -> void: play(_moment(piece, &"fall"), _piece_at(piece)))
	Bus.piece_impact.connect(_on_piece_impact)
	Bus.piece_down.connect(_on_piece_down)
	Bus.small_drop_warning.connect(func(at: Vector3, _s: float) -> void: play(&"small_warning", at + Vector3.UP * 5.0))
	Bus.small_drop_landed.connect(_on_small_drop_landed)
	Bus.weapon_picked.connect(func(car: Car, _w: StringName) -> void: play(&"pickup", car.global_position))
	Bus.weapon_fired.connect(_on_weapon_fired)
	Bus.weapon_moment.connect(_on_weapon_moment)
	Bus.explosion.connect(_on_explosion)
	Bus.round_ended.connect(_on_round_ended)
	Bus.match_ended.connect(_on_match_ended)


func _new_match() -> void:
	_charges.clear()
	_later.clear()
	_overtime = false
	_racing = false
	_decider = false
	_alive = 4
	_named_track = &""


func _on_round_started(_number: int, is_decider: bool) -> void:
	_racing = false
	_overtime = false
	_decider = is_decider
	_alive = 0
	for v in voices:
		_alive += 0 if v.car.out else 1
	var map := _map()
	if map:
		# A match can start on a map that is already in pieces.
		for i in map.pieces.size():
			_charges[i] = map.pieces[i].charges
			if map.pieces[i].state == DemolitionPiece.State.DOWN:
				_leave_running(i)
			elif _piece_sound(i)[2] != &"":
				# Practice can stand a piece up again.
				loop_on(map.pieces[i], _piece_sound(i)[2], 0.0)
	play_music()


func _on_racing_started() -> void:
	_racing = true
	play(&"go")


func _on_overtime() -> void:
	_overtime = true
	play(&"overtime_siren")
	_duck(&"music", 4.0, 1.5)


func _on_car_hit(_car: Car, at: Vector3, strength: float) -> void:
	# Both cars report the same bump; sound it once, unless the second is far harder.
	var near: bool = _clock - _last_hit.time < 0.07 and at.distance_to(_last_hit.at) < 3.0
	if strength < 0.1 or (near and strength < _last_hit.strength + 0.3):
		return
	_last_hit = {"time": _clock, "at": at, "strength": strength}
	if strength < 0.32:
		play(&"metal_light", at, strength / 0.32)
	elif strength < 0.62:
		play(&"metal_medium", at, strength / 0.62)
	else:
		play(&"metal_heavy", at, strength)
		play(&"glass", at, strength)
		_duck(&"music", 3.0, 0.15, 10.0)


func _on_car_out(_player: int, cause: StringName, at: Vector3) -> void:
	_alive -= 1
	play(&"knocked_out")
	_duck(&"music", 5.0, 0.9)
	if cause == &"fell":
		_after(0.5, &"metal_heavy", at, 0.6)
	else:
		play(&"metal_heavy", at)
		play(&"glass", at)


func _on_car_reset(player: int) -> void:
	for v in voices:
		if v.car.player == player:
			play(&"respawn", v.car.global_position)


func _on_choice_made(_player: int, kind: int, option: int, _was_auto: bool) -> void:
	play(&"ui_accept")
	if kind == MatchRules.Choice.BIG:
		play(&"charge_planted", _piece_at(option))


func _on_piece_cracked(piece: int, charges: int) -> void:
	_charges[piece] = charges
	# Time for the clamp and its two beeps first.
	_after(0.75, _moment(piece, &"crack"), _piece_at(piece), 0.75 + 0.25 * charges / 2.0)


func _on_piece_warning(piece: int, _seconds: float) -> void:
	_charges[piece] = MatchRules.CHARGES_TO_FALL
	play(_moment(piece, &"groan"), _piece_at(piece))
	_duck(&"music", 6.0, 2.8)
	_duck(&"engines", 3.0, 2.8)


func _on_piece_impact(piece: int, at: Vector3, strength: float) -> void:
	_hush(_moment(piece, &"fall"), 0.35)
	var collapse := _moment(piece, &"collapse")
	if _clock - _last_time.get(collapse, -10.0) < 0.6:
		# The rest of the same landing.
		play(_moment(piece, &"crack"), at, strength)
		return
	play(collapse, at, strength)
	for extra: StringName in _piece_sound(piece)[1]:
		# Only the blast itself bangs, not what it throws when that comes down.
		if extra != &"explosion" or strength > 0.9:
			play(extra, at, strength)
	_duck(&"music", 14.0, 1.8, 5.0)
	_duck(&"engines", 8.0, 1.3, 5.0)


func _on_piece_down(piece: int) -> void:
	_charges[piece] = MatchRules.CHARGES_TO_FALL
	_hush(_moment(piece, &"fall"), 0.5)
	_leave_running(piece)
	if _piece_sound(piece)[0] in [&"snow", &"ice"]:
		return
	_after(4.5, &"rattle", _piece_at(piece))
	_after(randf_range(9.0, 14.0), &"rattle", _piece_at(piece), 0.5)


func _on_small_drop_landed(at: Vector3) -> void:
	play(&"metal_heavy", at, 0.9)
	play(&"debris", at)


func _on_weapon_fired(car: Car, weapon: StringName) -> void:
	match weapon:
		&"rivet_gun":
			play(&"rivet_shot", car.global_position)
		&"dynamite":
			play(&"dynamite_fuse", car.global_position - car.forward() * 3.2)
		_:
			# The rest speak through weapon_moment.
			pass


func _on_weapon_moment(weapon: StringName, what: StringName, at: Vector3, strength: float) -> void:
	var event: StringName = MOMENTS.get("%s %s" % [weapon, what], &"")
	if event == &"":
		push_warning("No sound for %s %s" % [weapon, what])
		return
	play(event, at, strength)
	if event in [&"chain_hit", &"breaker_hit"]:
		_duck(&"music", 5.0 * strength, 0.25, 10.0)


func _on_explosion(at: Vector3, strength: float) -> void:
	play(&"explosion", at, strength)
	_after(0.45, &"debris", at, strength)
	_duck(&"music", 7.0 * strength, 0.35, 9.0)
	_duck(&"engines", 3.0 * strength, 0.25, 9.0)


func _on_round_ended(_winner: int, _points: PackedInt32Array) -> void:
	_racing = false
	_overtime = false
	# Let the last knockout land first.
	_after(0.75, &"round_win")


func _on_match_ended(_winner: int, _points: PackedInt32Array) -> void:
	stop_music()
	play(&"match_win")


func _map() -> GameMap:
	for v in voices:
		var runner := v.car.get_parent() as MatchRunner
		if runner:
			return runner.map
	return null


## Bus names pieces by number only; the map knows where they stand.
func _piece_at(piece: int) -> Vector3:
	var map := _map()
	if map and piece >= 0 and piece < map.pieces.size():
		return map.pieces[piece].badge_position()
	return Vector3.INF


## [material, extra events at the landing, loop left behind] of a piece on this map.
func _piece_sound(piece: int) -> Array:
	return _sound_of(_map(), piece)


func _sound_of(map: GameMap, piece: int) -> Array:
	var all: Array = SoundBank.MAPS.get(map.id, {}).get("pieces", []) if map else []
	return all[piece] if piece >= 0 and piece < all.size() else [&"brick", [], &""]


func _moment(piece: int, what: StringName) -> StringName:
	return _moment_of(_map(), piece, what)


func _moment_of(map: GameMap, piece: int, what: StringName) -> StringName:
	return SoundBank.fall_event(_sound_of(map, piece)[0], what)


## Water keeps pouring and fire keeps burning until the match ends.
func _leave_running(piece: int) -> void:
	var loop: StringName = _piece_sound(piece)[2]
	var map := _map()
	if loop == &"" or map == null or silent:
		return
	var p := map.pieces[piece]
	loop_on(p, loop, 0.5)
	(p.get_node("Loop_" + loop) as Node3D).global_position = p.badge_down


func _files_for(map: GameMap) -> PackedStringArray:
	var out := PackedStringArray([SoundBank.loop_file(&"wind"), SoundBank.loop_file(&"line_alarm")])
	out.append(SoundBank.place_file(map.id))
	for id in SoundBank.CAR_LOOPS + SoundBank.OBJECT_LOOPS:
		out.append(SoundBank.loop_file(id))
	var track: StringName = SoundBank.MAPS.get(map.id, {}).get("track", &"notice")
	for stem: StringName in SoundBank.TRACKS[track]:
		out.append(SoundBank.stem_file(track, stem))
	for event: StringName in SoundBank.EVENTS:
		if not String(SoundBank.EVENTS[event][0]).begins_with("demolition/"):
			out.append_array(SoundBank.files_of(event))
	out.append_array(SoundBank.files_of(&"rattle"))
	for i in map.pieces.size():
		for what: StringName in [&"collapse", &"fall", &"groan", &"crack"]:
			out.append_array(SoundBank.files_of(_moment_of(map, i, what)))
		for extra: StringName in _sound_of(map, i)[1]:
			out.append_array(SoundBank.files_of(extra))
	return out
