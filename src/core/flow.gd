extends Node
## Moves between the menus and a match. Menus call play(); MatchScene reads `config`.

const MATCH := "res://src/match/match_scene.tscn"
const GAME_NAME := "Condemned"
const MENUS := "res://src/ui/menus.tscn"

## What MatchScene plays next. Null means it reads the command line.
var config: GameConfig
## The cup being played, or null. Holds the running standings between maps.
var cup: RefCounted
## Screen the menus open on.
var screen: StringName = &"title"

## Set by tests: remember where to go, but stay.
var held := false
var heading := ""

var _going := false
var _display: Array = []


func play(what: GameConfig) -> void:
	config = what
	_go(MATCH)


func to_menus(on_screen: StringName = &"title") -> void:
	screen = on_screen
	_go(MENUS)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_apply_display()
	Saves.changed.connect(_apply_display)


func _apply_display() -> void:
	var now := [Saves.setting("fullscreen"), Saves.setting("quality")]
	if now != _display:
		_display = now
		Display.apply(get_tree().root)


## Building a map takes a moment, so a card with its name covers the change.
func _go(scene: String) -> void:
	heading = scene
	if _going or held:
		return
	_going = true
	var cover := CanvasLayer.new()
	cover.layer = 100
	var back := ColorRect.new()
	back.color = UiStyle.INK
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.add_child(back)
	if scene == MATCH and config:
		var words := UiStyle.label(MapInfo.title(config.map_id), 96, UiStyle.PAPER, UiStyle.heavy())
		words.set_anchors_preset(Control.PRESET_FULL_RECT)
		words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cover.add_child(words)
	add_child(cover)
	# Two frames, so the card is on screen before the work starts.
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().paused = false
	get_tree().change_scene_to_file(scene)
	await get_tree().scene_changed
	for i in 3:
		await get_tree().process_frame
	cover.queue_free()
	_going = false


# What the modes know. These scripts belong to src/modes and may not exist yet.


static func _modes_script(file: String) -> GDScript:
	var path := "res://src/modes/%s.gd" % file
	return load(path) if ResourceLoader.exists(path) else null


func new_cup(maps: Array[StringName], base: GameConfig) -> RefCounted:
	var script := _modes_script("cup")
	return script.new(maps, base) if script else null


func new_runner(what: GameConfig) -> MatchRunner:
	var script := _modes_script("modes")
	return script.call(&"create_runner", what) if script else MatchRunner.new()


func job(map_id: StringName) -> Dictionary:
	var script := _modes_script("jobs")
	return script.call(&"for_map", map_id) if script else {}


## Unlocked look ids: [paints, armours].
func looks() -> Array:
	var script := _modes_script("looks")
	var out: Array = [[], []]
	if script:
		for i in 2:
			for l: Dictionary in script.call([&"paints", &"armours"][i]):
				if script.call(&"is_unlocked", l.id):
					out[i].append(l.id)
	return out


func look_title(id: StringName, none: String) -> String:
	var script := _modes_script("looks")
	if script:
		for l: Dictionary in script.call(&"paints") + script.call(&"armours"):
			if l.id == id:
				return l.title
	return none
