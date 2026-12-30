class_name SoundBank
extends RefCounted
## What each sound event is made of. Files come from tools/audio and are already level;
## `db` here is the mix. To add an event, add a line and its files.

const DIR := "res://assets/audio/"
## Tyres on each kind of ground. Tarmac has none; the engine covers it.
const GROUNDS: Array[StringName] = [&"rubble", &"snow", &"ice", &"sand", &"plates", &"boards", &"wet"]
const CAR_LOOPS: Array[StringName] = [
	&"skid", &"scrape", &"car_fire", &"rubble", &"snow", &"ice", &"sand", &"plates", &"boards", &"wet"
]
## Long noises for Sfx.loop_on().
const OBJECT_LOOPS: Array[StringName] = [
	&"fire", &"gas_flame", &"water", &"slide", &"steel_roll", &"jet", &"rotor"
]
const LAYERS: Array[StringName] = [&"idle", &"on_low", &"on_mid", &"on_high", &"off_low", &"off_high"]
const STEMS: Array[StringName] = [&"drums", &"bass", &"guitar", &"high"]
## Music: track and its stems, in the order they join.
const TRACKS := {
	&"notice": STEMS, &"orders": STEMS, &"snap": STEMS, &"load": STEMS, &"vacant": [&"all"]
}
const MENU_TRACK := &"vacant"

## What each map sounds like. `road` and `rough` are the ground on and off the road (empty is
## tarmac); a body with meta `surface` overrides both. For pieces A, B, C: what it is made of,
## events added to the first landing, and a loop that stays at the wreck.
const MAPS := {
	&"old_town": {"track": &"notice", "road": &"", "rough": &"rubble", "pieces": [
		[&"brick", [], &""], [&"brick", [&"steel_crack"], &""], [&"gas", [], &"gas_flame"]]},
	&"spillway": {"track": &"load", "road": &"", "rough": &"rubble", "pieces": [
		[&"concrete", [&"metal_heavy"], &"water"], [&"steel", [], &""], [&"concrete", [&"explosion"], &"fire"]]},
	&"breakers_beach": {"track": &"orders", "road": &"sand", "rough": &"sand", "pieces": [
		[&"steel", [&"glass"], &""], [&"steel", [], &""], [&"steel", [&"metal_heavy"], &""]]},
	&"last_ride": {"track": &"orders", "road": &"", "rough": &"rubble", "pieces": [
		[&"steel", [&"glass"], &""], [&"timber", [], &""], [&"timber", [&"glass"], &""]]},
	&"blast_pit": {"track": &"notice", "road": &"sand", "rough": &"rubble", "pieces": [
		[&"rock", [], &""], [&"steel", [&"rock_crack"], &""], [&"steel", [&"rock_crack"], &""]]},
	&"top_deck": {"track": &"load", "road": &"", "rough": &"", "pieces": [
		[&"concrete", [&"metal_heavy"], &""], [&"steel", [&"cement_splash"], &"water"], [&"concrete", [], &""]]},
	&"whiteout": {"track": &"snap", "road": &"snow", "rough": &"snow", "pieces": [
		[&"snow", [], &""], [&"steel", [&"glass"], &""], [&"ice", [], &""]]},
	&"final_call": {"track": &"snap", "road": &"", "rough": &"rubble", "pieces": [
		[&"concrete", [&"glass"], &""], [&"steel", [&"glass"], &""], [&"gas", [], &"fire"]]},
}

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
	&"chip": ["weapons/chip", 3, -4.0, 4, 1, 0.10, 26.0, 0.05],
	&"dynamite_land": ["weapons/dynamite_land", 0, -3.0, 3, 2, 0.06, 26.0, 0.05],
	&"chain_drop": ["weapons/chain_drop", 0, -2.0, 3, 5, 0.04, 28.0, 0.05],
	&"chain_hit": ["weapons/chain_hit", 3, -1.0, 3, 7, 0.05, 36.0, 0.10],
	&"chain_clang": ["weapons/chain_clang", 2, -2.0, 3, 5, 0.07, 32.0, 0.12],
	&"chain_release": ["weapons/chain_release", 0, -3.0, 3, 3, 0.04, 28.0, 0.05],
	&"magnet_hum": ["weapons/magnet_hum", 0, -2.0, 3, 5, 0.0, 28.0, 0.10],
	&"magnet_grab": ["weapons/magnet_grab", 2, -2.0, 3, 4, 0.08, 28.0, 0.05],
	&"magnet_throw": ["weapons/magnet_throw", 0, -1.0, 3, 6, 0.04, 30.0, 0.05],
	&"cement_pour": ["weapons/cement_pour", 0, -2.0, 3, 5, 0.04, 28.0, 0.05],
	&"cement_splash": ["weapons/cement_splash", 2, -2.0, 3, 4, 0.08, 28.0, 0.15],
	&"cement_set": ["weapons/cement_set", 0, -3.0, 2, 2, 0.06, 28.0, 0.10],
	&"saw_launch": ["weapons/saw_launch", 0, -1.0, 3, 5, 0.04, 32.0, 0.05],
	&"saw_bounce": ["weapons/saw_bounce", 2, -2.0, 3, 4, 0.06, 30.0, 0.05],
	&"saw_bite": ["weapons/saw_bite", 2, 0.0, 3, 6, 0.05, 36.0, 0.05],
	&"hook_fire": ["weapons/hook_fire", 0, -1.0, 3, 5, 0.04, 30.0, 0.05],
	&"hook_snap": ["weapons/hook_snap", 0, -1.0, 3, 5, 0.05, 32.0, 0.05],
	&"thumper_slam": ["weapons/thumper_slam", 2, 0.0, 3, 8, 0.04, 42.0, 0.05],
	&"blocks_dump": ["weapons/blocks_dump", 0, -2.0, 2, 4, 0.05, 30.0, 0.05],
	&"block_knock": ["weapons/block_knock", 2, -2.0, 4, 3, 0.08, 28.0, 0.05],
	&"cage_deploy": ["weapons/cage_deploy", 0, -2.0, 3, 4, 0.05, 28.0, 0.05],
	&"cage_block": ["weapons/cage_block", 2, -1.0, 3, 5, 0.06, 32.0, 0.06],
	&"girder_hit": ["weapons/girder_hit", 2, 0.0, 3, 7, 0.05, 38.0, 0.05],
	&"rocket_ready": ["weapons/rocket_ready", 0, -4.0, 2, 5, 0.0, 0.0, 0.10],
	&"rocket_launch": ["weapons/rocket_launch", 0, -1.0, 3, 7, 0.03, 0.0, 0.05],
	&"breaker_charge": ["weapons/breaker_charge", 0, -1.0, 3, 6, 0.0, 30.0, 0.05],
	&"breaker_hit": ["weapons/breaker_hit", 2, 0.0, 3, 8, 0.04, 40.0, 0.05],
	&"breaker_miss": ["weapons/breaker_miss", 0, -2.0, 3, 4, 0.04, 28.0, 0.05],
	&"misfire": ["cars/misfire", 3, -3.0, 3, 2, 0.08, 28.0, 0.10],
	&"landing": ["cars/landing", 3, -2.0, 4, 3, 0.07, 28.0, 0.08],
	&"steel_crack": ["demolition/steel_crack", 2, -1.0, 3, 8, 0.04, 60.0, 0.05],
	&"steel_groan": ["demolition/steel_groan", 0, -1.0, 2, 9, 0.0, 70.0, 0.20],
	&"steel_fall": ["demolition/steel_fall", 0, 0.0, 2, 9, 0.0, 70.0, 0.20],
	&"steel_collapse": ["demolition/steel_collapse", 2, 1.0, 2, 10, 0.04, 80.0, 0.30],
	&"timber_crack": ["demolition/timber_crack", 2, -1.0, 3, 8, 0.04, 60.0, 0.05],
	&"timber_groan": ["demolition/timber_groan", 0, -1.0, 2, 9, 0.0, 70.0, 0.20],
	&"timber_fall": ["demolition/timber_fall", 0, 0.0, 2, 9, 0.0, 70.0, 0.20],
	&"timber_collapse": ["demolition/timber_collapse", 2, 1.0, 2, 10, 0.04, 80.0, 0.30],
	&"concrete_crack": ["demolition/concrete_crack", 2, -1.0, 3, 8, 0.04, 60.0, 0.05],
	&"concrete_groan": ["demolition/concrete_groan", 0, -1.0, 2, 9, 0.0, 70.0, 0.20],
	&"concrete_fall": ["demolition/concrete_fall", 0, 0.0, 2, 9, 0.0, 70.0, 0.20],
	&"concrete_collapse": ["demolition/concrete_collapse", 2, 1.0, 2, 10, 0.04, 80.0, 0.30],
	&"rock_crack": ["demolition/rock_crack", 2, -1.0, 3, 8, 0.04, 60.0, 0.05],
	&"rock_groan": ["demolition/rock_groan", 0, -1.0, 2, 9, 0.0, 70.0, 0.20],
	&"rock_fall": ["demolition/rock_fall", 0, 0.0, 2, 9, 0.0, 70.0, 0.20],
	&"rock_collapse": ["demolition/rock_collapse", 2, 1.0, 2, 10, 0.04, 80.0, 0.30],
	&"snow_crack": ["demolition/snow_crack", 2, -1.0, 3, 8, 0.04, 60.0, 0.05],
	&"snow_groan": ["demolition/snow_groan", 0, -1.0, 2, 9, 0.0, 70.0, 0.20],
	&"snow_fall": ["demolition/snow_fall", 0, 0.0, 2, 9, 0.0, 70.0, 0.20],
	&"snow_collapse": ["demolition/snow_collapse", 2, 1.0, 2, 10, 0.04, 80.0, 0.30],
	&"ice_crack": ["demolition/ice_crack", 2, -1.0, 3, 8, 0.04, 60.0, 0.05],
	&"ice_groan": ["demolition/ice_groan", 0, -1.0, 2, 9, 0.0, 70.0, 0.20],
	&"ice_fall": ["demolition/ice_fall", 0, 0.0, 2, 9, 0.0, 70.0, 0.20],
	&"ice_collapse": ["demolition/ice_collapse", 2, 1.0, 2, 10, 0.04, 80.0, 0.30],
	&"gas_crack": ["demolition/gas_crack", 2, -1.0, 3, 8, 0.04, 60.0, 0.05],
	&"gas_groan": ["demolition/gas_groan", 0, -1.0, 2, 9, 0.0, 70.0, 0.20],
	&"gas_fall": ["demolition/gas_fall", 0, 0.0, 2, 9, 0.0, 70.0, 0.20],
	&"gas_collapse": ["demolition/gas_collapse", 2, 1.0, 2, 10, 0.04, 80.0, 0.30],
	&"small_warning": ["demolition/small_warning", 0, -2.0, 2, 6, 0.05, 40.0, 0.10],
	&"respawn": ["match/respawn", 0, -5.0, 2, 3, 0.02, 28.0, 0.10],
	&"countdown": ["match/countdown", 0, -4.0, 1, 9, 0.0, 0.0, 0.0],
	&"go": ["match/go", 0, -3.0, 1, 9, 0.0, 0.0, 0.0],
	&"overtime_siren": ["match/overtime_siren", 0, -4.0, 1, 9, 0.0, 0.0, 0.5],
	&"knocked_out": ["match/knocked_out", 0, -4.0, 2, 8, 0.02, 0.0, 0.10],
	&"round_win": ["match/round_win", 0, -3.0, 1, 9, 0.0, 0.0, 0.5],
	&"match_win": ["match/match_win", 0, -2.0, 1, 10, 0.0, 0.0, 0.5],
	&"tick": ["match/tick", 0, -3.0, 1, 7, 0.0, 0.0, 0.10],
	&"checkpoint": ["match/checkpoint", 0, -3.0, 2, 8, 0.0, 0.0, 0.10],
	&"tip": ["match/tip", 0, -3.0, 1, 6, 0.0, 0.0, 0.20],
	&"medal": ["match/medal", 0, -2.0, 1, 10, 0.0, 0.0, 0.50],
	&"job_failed": ["match/job_failed", 0, -3.0, 1, 10, 0.0, 0.0, 0.50],
	&"ui_move": ["ui/move", 0, -1.0, 2, 5, 0.03, 0.0, 0.03],
	&"ui_accept": ["ui/accept", 0, -2.0, 2, 6, 0.0, 0.0, 0.03],
	&"ui_back": ["ui/back", 0, -2.0, 2, 6, 0.0, 0.0, 0.03],
	&"ui_choose": ["ui/choose", 0, -4.0, 2, 7, 0.0, 0.0, 0.10],
	&"ui_error": ["ui/error", 0, -2.0, 1, 6, 0.0, 0.0, 0.10],
	&"ui_slider": ["ui/slider", 0, -1.0, 2, 5, 0.02, 0.0, 0.03],
	&"ui_pause": ["ui/pause", 0, -2.0, 1, 7, 0.0, 0.0, 0.10],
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


static func stem_file(track: StringName, stem: StringName) -> String:
	return "%smusic/%s_%s.ogg" % [DIR, track, stem]


static func place_file(map_id: StringName) -> String:
	return "%splaces/%s.ogg" % [DIR, map_id]


## The event for one moment of a fall: crack, groan, fall or collapse.
static func fall_event(kind: StringName, moment: StringName) -> StringName:
	if kind == &"brick":
		return &"masonry_crack" if moment == &"crack" else moment
	return StringName("%s_%s" % [kind, moment])


static func loops() -> PackedStringArray:
	var out := PackedStringArray([loop_file(&"wind"), loop_file(&"line_alarm")])
	for id in CAR_LOOPS + OBJECT_LOOPS:
		out.append(loop_file(id))
	for map_id: StringName in MAPS:
		out.append(place_file(map_id))
	for track: StringName in TRACKS:
		for stem: StringName in TRACKS[track]:
			out.append(stem_file(track, stem))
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
