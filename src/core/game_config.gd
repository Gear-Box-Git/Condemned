class_name GameConfig
extends RefCounted
## What a match was asked to be. Menus build one; MatchScene plays it.

const PLAYER_COLOURS: Array[Color] = [
	Color("e8261c"), Color("1f66ff"), Color("ffc414"), Color("1fae62")
]
const PLAYER_TAGS: Array[String] = ["P1", "P2", "P3", "P4"]

var map_id: StringName = &"old_town"
var points_target := 8
## 0 easy, 1 normal, 2 hard
var bot_skill := 1
## Per player: input device id, or DEVICE_BOT.
var devices: Array[int] = [HumanDriver.DEVICE_KEYBOARD, -99, -99, -99]
var cars: Array[StringName] = [&"muscle", &"pickup", &"buggy", &"muscle"]
var weapons_enabled := true
var match_seed := 1

const DEVICE_BOT := -99


func is_bot(player: int) -> bool:
	return devices[player] == DEVICE_BOT
