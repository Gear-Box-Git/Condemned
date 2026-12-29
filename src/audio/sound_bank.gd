class_name SoundBank
extends RefCounted
## What each sound event is made of. Files come from tools/audio and are already level;
## `db` here is the mix. To add an event, add a line and its files.

const DIR := "res://assets/audio/"
const CAR_LOOPS: Array[StringName] = [&"skid", &"rubble", &"scrape"]
const LAYERS: Array[StringName] = [&"idle", &"on_low", &"on_mid", &"on_high", &"off_low", &"off_high"]
const STEMS: Array[StringName] = [&"drums", &"bass", &"guitar", &"high"]

## name: [file, variations (0 = one unnumbered), db, most at once, priority, pitch spread,
## metres heard at full level (0 = not in the world), least seconds between two]
const EVENTS := {
	&"metal_light": ["impacts/metal_light", 5, -3.0, 4, 2, 0.10, 26.0, 0.05],
	&"metal_medium": ["impacts/metal_medium", 5, -2.0, 4, 4, 0.08, 28.0, 0.05],
	&"metal_heavy": ["impacts/metal_heavy", 4, -1.0, 3, 6, 0.06, 34.0, 0.06],
	&"glass": ["impacts/glass", 3, -5.0, 2, 3, 0.08, 26.0, 0.10],
	&"panel_rip": ["impacts/panel_rip", 3, -3.0, 3, 5, 0.06, 28.0, 0.08],
	&"rivet_shot": ["weapons/rivet_shot", 4, -5.0, 6, 3, 0.05, 26.0, 0.02],
	&"dynamite_fuse": ["weapons/dynamite_fuse", 0, -1.0, 4, 5, 0.0, 28.0, 0.0],
	&"explosion": ["weapons/explosion", 3, 0.0, 4, 8, 0.05, 42.0, 0.04],
	&"debris": ["weapons/debris", 3, -4.0, 3, 2, 0.08, 30.0, 0.10],
	&"pickup": ["weapons/pickup", 0, -4.0, 3, 4, 0.02, 28.0, 0.05],
	&"dry_click": ["weapons/dry_click", 0, -1.0, 2, 3, 0.03, 28.0, 0.10],
	&"charge_planted": ["demolition/charge_planted", 0, -1.0, 2, 7, 0.0, 60.0, 0.10],
	&"masonry_crack": ["demolition/masonry_crack", 2, -1.0, 3, 8, 0.04, 60.0, 0.05],
	&"groan": ["demolition/groan", 0, -1.0, 2, 9, 0.0, 70.0, 0.20],
	&"fall": ["demolition/fall", 0, 0.0, 2, 9, 0.0, 70.0, 0.20],
	&"collapse": ["demolition/collapse", 2, 1.0, 2, 10, 0.04, 80.0, 0.30],
	&"rattle": ["demolition/rattle", 2, -3.0, 2, 3, 0.08, 60.0, 0.50],
	&"small_warning": ["demolition/small_warning", 0, -2.0, 2, 6, 0.05, 40.0, 0.10],
	&"respawn": ["match/respawn", 0, -5.0, 2, 3, 0.02, 28.0, 0.10],
	&"countdown": ["match/countdown", 0, -4.0, 1, 9, 0.0, 0.0, 0.0],
	&"go": ["match/go", 0, -3.0, 1, 9, 0.0, 0.0, 0.0],
	&"overtime_siren": ["match/overtime_siren", 0, -4.0, 1, 9, 0.0, 0.0, 0.5],
	&"knocked_out": ["match/knocked_out", 0, -4.0, 2, 8, 0.02, 0.0, 0.10],
	&"round_win": ["match/round_win", 0, -3.0, 1, 9, 0.0, 0.0, 0.5],
	&"match_win": ["match/match_win", 0, -2.0, 1, 10, 0.0, 0.0, 0.5],
	&"ui_move": ["ui/move", 0, -1.0, 2, 5, 0.03, 0.0, 0.03],
	&"ui_accept": ["ui/accept", 0, -2.0, 2, 6, 0.0, 0.0, 0.03],
	&"ui_back": ["ui/back", 0, -2.0, 2, 6, 0.0, 0.0, 0.03],
	&"ui_choose": ["ui/choose", 0, -4.0, 2, 7, 0.0, 0.0, 0.10],
}

var _streams := {}


## Every file an event may play.
static func files_of(event: StringName) -> PackedStringArray:
	var e: Array = EVENTS[event]
	var out := PackedStringArray()
	if e[1] == 0:
		out.append(DIR + e[0] + ".ogg")
	for i: int in e[1]:
		out.append("%s%s_%d.ogg" % [DIR, e[0], i + 1])
	return out


static func engine_file(car_id: StringName, layer: StringName) -> String:
	return "%sengines/%s_%s.ogg" % [DIR, car_id, layer]


static func loop_file(id: StringName) -> String:
	return "%smatch/line_alarm.ogg" % DIR if id == &"line_alarm" else "%sloops/%s.ogg" % [DIR, id]


static func stem_file(id: StringName) -> String:
	return "%smusic/notice_%s.ogg" % [DIR, id]


static func loops() -> PackedStringArray:
	var out := PackedStringArray([loop_file(&"wind"), loop_file(&"line_alarm")])
	for id in CAR_LOOPS:
		out.append(loop_file(id))
	for id in STEMS:
		out.append(stem_file(id))
	for car in CarSpec.ids():
		for layer in LAYERS:
			out.append(engine_file(car, layer))
	return out


## Null when the file is missing, so a half-built checkout still runs, just quieter.
func stream(path: String) -> AudioStream:
	if not _streams.has(path):
		_streams[path] = load(path) if ResourceLoader.exists(path) else null
		if _streams[path] == null:
			push_warning("Sound is missing: " + path)
	return _streams[path]
