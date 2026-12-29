extends Node
## Moves between the menus and a match. Menus call play(); MatchScene reads `config`.

const MATCH := "res://src/match/match_scene.tscn"
const MENUS := "res://src/ui/menus.tscn"

## What MatchScene plays next. Null means it reads the command line.
var config: GameConfig
## The cup being played, or null. Holds the running standings between maps.
var cup: RefCounted
## Screen the menus open on.
var screen: StringName = &"title"


func play(what: GameConfig) -> void:
	config = what
	_go(MATCH)


func to_menus(on_screen: StringName = &"title") -> void:
	screen = on_screen
	_go(MENUS)


func _go(scene: String) -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file.call_deferred(scene)
