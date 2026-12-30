class_name GameConfig
extends RefCounted
## What a match was asked to be. Menus build one; MatchScene plays it.

const PLAYER_COLOURS: Array[Color] = [
	Color("e8261c"), Color("1f66ff"), Color("ffc414"), Color("1fae62")
]
const PLAYER_TAGS: Array[String] = ["P1", "P2", "P3", "P4"]

## party, cup, job, practice or tutorial.
var mode: StringName = &"party"
## Pieces already down when the match starts, one bit each.
var start_mask := 0
var map_id: StringName = &"old_town"
var points_target := 8
## 0 easy, 1 normal, 2 hard
var bot_skill := 1
## Per player: input device id, DEVICE_BOT, or DEVICE_EMPTY for nobody.
var devices: Array[int] = [HumanDriver.DEVICE_KEYBOARD, -99, -99, -99]
var cars: Array[StringName] = [&"muscle", &"pickup", &"buggy", &"muscle"]
## Per player {"paint": id, "armour": id}, missing keys mean the standard look.
var looks: Array[Dictionary] = [{}, {}, {}, {}]
var weapons_enabled := true
var match_seed := 1

const DEVICE_BOT := -99
const DEVICE_EMPTY := -98


func is_bot(player: int) -> bool:
	return devices[player] == DEVICE_BOT


## Independent copy, so a mode may change its config without spoiling "play again".
func copy() -> GameConfig:
	var c := GameConfig.new()
	c.mode = mode
	c.start_mask = start_mask
	c.map_id = map_id
	c.points_target = points_target
	c.bot_skill = bot_skill
	c.devices = devices.duplicate()
	c.cars = cars.duplicate()
	c.looks = looks.duplicate(true)
	c.weapons_enabled = weapons_enabled
	c.match_seed = match_seed
	return c
