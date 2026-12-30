extends TestSuite


func _all_files() -> PackedStringArray:
	var out := SoundBank.loops()
	for event: StringName in SoundBank.EVENTS:
		out.append_array(SoundBank.files_of(event))
	return out


func test_every_event_has_files() -> void:
	for path in _all_files():
		check(ResourceLoader.exists(path), "%s exists" % path)
	# And nothing lies about unused.
	var used := _all_files()
	for folder in DirAccess.get_directories_at(SoundBank.DIR):
		for file in DirAccess.get_files_at(SoundBank.DIR + folder):
			if file.ends_with(".ogg"):
				check(used.has(SoundBank.DIR + folder + "/" + file), "%s/%s is played by something" % [folder, file])


func test_only_loops_loop() -> void:
	var loops := SoundBank.loops()
	for path in _all_files():
		var s: AudioStreamOggVorbis = load(path)
		equal(s.loop, loops.has(path), "%s loops" % path)


func test_stems_line_up() -> void:
	for track: StringName in SoundBank.TRACKS:
		var stems: Array = SoundBank.TRACKS[track]
		var want: float = load(SoundBank.stem_file(track, stems[0])).get_length()
		check(want >= 30.0 and want <= 60.0, "%s is %.1f s long" % [track, want])
		for id: StringName in stems:
			var got: float = load(SoundBank.stem_file(track, id)).get_length()
			check(absf(got - want) < 0.0001, "%s stem %s has the same length" % [track, id])


func test_every_map_has_its_sound() -> void:
	for id in GameMap.IDS:
		var m: Dictionary = SoundBank.MAPS.get(id, {})
		check(not m.is_empty(), "%s is in the table" % id)
		check(SoundBank.TRACKS.has(m.track) and m.track != SoundBank.MENU_TRACK, "%s has a race track" % id)
		for ground: StringName in [m.road, m.rough]:
			check(ground == &"" or SoundBank.GROUNDS.has(ground), "%s: ground %s" % [id, ground])
		equal(m.pieces.size(), MatchRules.PIECES, "%s pieces" % id)
		for piece: Array in m.pieces:
			for what: StringName in [&"crack", &"groan", &"fall", &"collapse"]:
				var event := SoundBank.fall_event(piece[0], what)
				check(SoundBank.EVENTS.has(event), "%s: %s" % [id, event])
			for extra: StringName in piece[1]:
				check(SoundBank.EVENTS.has(extra), "%s: %s" % [id, extra])
			check(piece[2] == &"" or SoundBank.OBJECT_LOOPS.has(piece[2]), "%s: loop %s" % [id, piece[2]])


func test_weapon_moments_have_events() -> void:
	for moment: String in Sfx.MOMENTS:
		check(SoundBank.EVENTS.has(Sfx.MOMENTS[moment]), moment)


func test_loop_on_follows_its_node() -> void:
	var was: bool = Sfx.silent
	Sfx.silent = false
	var node := Node3D.new()
	add_child(node)
	Sfx.loop_on(node, &"fire", 0.5)
	Sfx.loop_on(node, &"fire", 0.25)
	equal(node.get_child_count(), 1, "one player however often it is called")
	var p := node.get_child(0) as AudioStreamPlayer3D
	check(p.playing and absf(p.volume_db - linear_to_db(0.25)) < 0.01, "it plays at the last level")
	Sfx.loop_on(node, &"fire", 0.0)
	check(not p.playing, "zero stops it")
	Sfx.silent = was
	node.queue_free()
	OS.delay_msec(150)
	await get_tree().process_frame


func test_wreck_keeps_burning() -> void:
	var m := await make_match(1)
	var was: bool = Sfx.silent
	Sfx.silent = false
	Bus.piece_down.emit(2)
	var p := m.map.pieces[2].get_node_or_null("Loop_gas_flame") as AudioStreamPlayer3D
	check(p != null and p.playing, "the gas main burns on")
	Bus.round_started.emit(1, false)
	check(p != null and not p.playing, "a piece that stands again is quiet")
	Sfx.silent = was
	await drop_match(m)
	Sfx._to_load.clear()
	Sfx._new_match()
	Sfx.stop_music()
	OS.delay_msec(150)
	await get_tree().process_frame


func test_music_picks_its_track() -> void:
	Sfx._new_match()
	equal(Sfx._wanted_track(), SoundBank.MENU_TRACK, "no map, menu track")
	Sfx.play_music(&"load")
	equal(Sfx._wanted_track(), &"load", "a track can be asked for")
	var m := await make_match(1)
	Sfx.play_music()
	equal(Sfx._wanted_track(), SoundBank.MAPS[&"old_town"].track, "the map picks")
	await drop_match(m)
	Sfx.stop_music()
	Sfx._new_match()


## Decodes everything faster than real time and looks at the samples.
func test_no_clipping_and_no_silence() -> void:
	for path in _all_files():
		var s: AudioStream = load(path)
		var playback := s.instantiate_playback()
		playback.start()
		var rate := AudioServer.get_mix_rate()
		var frames := playback.mix_audio(1.0, int(minf(s.get_length(), 12.0) * rate))
		var top := 0.0
		var power := 0.0
		var sum := 0.0
		for f in frames:
			top = maxf(top, maxf(absf(f.x), absf(f.y)))
			power += f.x * f.x
			sum += f.x
		check(top < 1.0, "%s peaks at %.2f" % [path, top])
		check(top > 0.1 and sqrt(power / frames.size()) > 0.004, "%s is audible, peak %.2f" % [path, top])
		check(absf(sum / frames.size()) < 0.005, "%s has no DC offset" % path)


func test_polyphony_cap() -> void:
	var was: bool = Sfx.silent
	Sfx.silent = false
	# Sounds play in real time. Hold the mixer, or a short one ends before a busy machine counts it.
	AudioServer.lock()
	for event: StringName in [&"metal_light", &"explosion", &"ui_move"]:
		var cap: int = SoundBank.EVENTS[event][3]
		for i in cap + 5:
			Sfx._last_time.erase(event)
			Sfx.play(event, Vector3(i, 0, 0))
		equal(Sfx.count(event), cap, "copies of %s" % event)
	# A full pool still finds room for what matters.
	for i in 6:
		for event: StringName in SoundBank.EVENTS:
			if SoundBank.EVENTS[event][4] < 10:
				Sfx._last_time.erase(event)
				Sfx.play(event, Vector3.ZERO)
	Sfx.play(&"collapse", Vector3.ZERO)
	equal(Sfx.count(&"collapse"), 1, "collapse gets a player")
	AudioServer.unlock()
	Sfx.play(&"no_such_sound")
	for p: Node in Sfx._flat + Sfx._world:
		p.stop()
		p.stream = null
	Sfx._busy.clear()
	Sfx.silent = was
	# The mixing thread lets go of stopped sounds a moment later, in real time.
	OS.delay_msec(150)
	await get_tree().process_frame


func test_volume_settings() -> void:
	var settings: Dictionary = Saves.data["settings"]
	var was := settings.duplicate()
	for pair: Array in [["master", &"Master"], ["music", &"Music"], ["effects", &"Effects"]]:
		var bus := AudioServer.get_bus_index(pair[1])
		check(bus >= 0, "bus %s exists" % pair[1])
		settings[pair[0]] = 0.5
		Saves.changed.emit()
		check(absf(AudioServer.get_bus_volume_db(bus) - linear_to_db(0.5)) < 0.01, "%s follows its setting" % pair[1])
		settings[pair[0]] = 0.0
		Saves.changed.emit()
		check(AudioServer.is_bus_mute(bus), "%s at zero is off" % pair[1])
	Saves.data["settings"] = was
	Saves.changed.emit()
	check(not AudioServer.is_bus_mute(0), "sound is back")
	equal(AudioServer.get_bus_send(AudioServer.get_bus_index(&"Engines")), &"Effects", "engines go through effects")


func test_engine_follows_the_car() -> void:
	for id in CarSpec.ids():
		var car := Car.create(id, 0, Color.WHITE)
		car.freeze = true
		add_child(car)
		car.set_physics_process(false)
		var voice := CarVoice.new()
		voice.setup(car, Sfx.bank, false)
		car.controls_locked = false
		car.grounded = 4
		car.input.throttle = 1.0
		var gears := {}
		var drops := 0
		var last := 0.0
		for i in 240:
			car.forward_speed = car.spec.top_speed * i / 240.0
			voice.update_engine(1.0 / 60.0)
			gears[voice.gear] = true
			drops += 1 if voice.rpm < last - 1.0 and gears.size() > 1 else 0
			last = voice.rpm
			var power := 0.0
			for layer in SoundBank.LAYERS:
				power += voice.levels[layer] ** 2
			check(power > 0.1 and power < 1.2, "%s stays at an even level (%.2f)" % [id, power])
		check(gears.size() >= 4, "%s goes up through its gears" % id)
		check(drops > 0, "%s revs drop on a shift" % id)
		check(voice.levels[&"on_high"] > voice.levels[&"off_high"], "%s pulls at speed" % id)
		car.input.throttle = 0.0
		for i in 30:
			voice.update_engine(1.0 / 60.0)
		check(voice.levels[&"off_high"] > voice.levels[&"on_high"], "%s sounds different off the gas" % id)
		voice.free()
		car.queue_free()


func test_hurt_engine_misfires() -> void:
	var car := Car.create(&"muscle", 0, Color.WHITE)
	car.freeze = true
	add_child(car)
	car.set_physics_process(false)
	var voice := CarVoice.new()
	voice.setup(car, Sfx.bank, false)
	car.controls_locked = false
	car.input.throttle = 1.0
	for hurt: float in [0.0, 0.9]:
		car.damage.total = hurt
		var coughs := 0
		var was := 0.0
		for i in 600:
			voice.update_engine(1.0 / 60.0)
			coughs += 1 if voice._miss > was else 0
			was = voice._miss
		check(coughs == 0 if hurt == 0.0 else coughs >= 4 and coughs <= 25, "%d misfires at damage %.1f" % [coughs, hurt])
	for i in 60:
		voice._update_tyres(1.0 / 60.0)
	check(voice.levels[&"car_fire"] > 0.5, "a burning engine is heard")
	voice.free()
	car.queue_free()


func test_music_builds() -> void:
	Sfx._new_match()
	Sfx._asked = 0.0
	Sfx._racing = true
	var calm: float = Sfx.music_intensity()
	check(calm < 0.25, "a new map is calm")
	Bus.piece_cracked.emit(0, 1)
	var cracked: float = Sfx.music_intensity()
	check(cracked > calm, "a crack raises it")
	Bus.piece_down.emit(0)
	check(Sfx.music_intensity() > cracked, "a fall raises it more")
	Bus.piece_down.emit(1)
	Bus.overtime_started.emit()
	check(Sfx.music_intensity() > 0.78, "two down and overtime brings everything in")
	Sfx._new_match()
