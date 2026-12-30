extends Node
## Moves between the menus and a match. Menus call play(); MatchScene reads `config`.

const MATCH := "res://src/match/match_scene.tscn"
const GAME_NAME := "Slabfall"
const MENUS := "res://src/ui/menus.tscn"

## What MatchScene plays next. Null means it reads the command line.
var config: GameConfig
## The cup being played, or null. Holds the running standings between maps.
var cup: Cup
## Screen the menus open on.
var screen: StringName = &"title"

## Set by tests: remember where to go, but stay.
var held := false
var heading := ""
## Why the last networked session ended, for the online page.
var net_words := ""

var _going := false
## Asked for while a change was under way.
var _then := ""
var _display: Array = []


## Start a match. While hosting, everyone who joined starts it too.
func play(what: GameConfig) -> void:
	if what:
		Net.announce(what, cup)
	show_match(what)


func show_match(what: GameConfig) -> void:
	config = what
	_go(MATCH)


## Back to the menus. A host takes everyone back to the lobby; a guest goes alone.
func to_menus(on_screen: StringName = &"title") -> void:
	if Net.hosting():
		Net.end_match()
		on_screen = &"lobby_maps" if on_screen == &"maps" else &"lobby"
	elif Net.is_guest():
		Net.leave()
	show_menus(on_screen)


func show_menus(on_screen: StringName) -> void:
	screen = on_screen
	_go(MENUS)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_apply_display()
	Saves.changed.connect(_apply_display)
	Net.closed.connect(_on_net_closed)


func _apply_display() -> void:
	var now := [Saves.setting("fullscreen"), Saves.setting("quality")]
	if now != _display:
		_display = now
		Display.apply(get_tree().root)


## The session ended under us: say why on the page for online play.
func _on_net_closed(why: String) -> void:
	net_words = why
	if why != "" and heading == MATCH:
		cup = null
		show_menus(&"online")


## Building a map takes a moment, so a card with its name covers the change.
func _go(scene: String) -> void:
	heading = scene
	if held:
		return
	if _going:
		_then = scene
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
	while get_tree().current_scene and get_tree().current_scene.get(&"is_ready") == false:
		await get_tree().process_frame
	for i in 3:
		await get_tree().process_frame
	cover.queue_free()
	_going = false
	if _then != "":
		var next := _then
		_then = ""
		_go(next)
