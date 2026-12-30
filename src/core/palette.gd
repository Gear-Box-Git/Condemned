class_name Palette
extends RefCounted
## Player and signal colours for the chosen colour mode. Each set was picked by simulating
## the matching kind of colour vision and keeping every pair well apart; see
## tests/test_menus.gd.

const MODES: Array[String] = ["standard", "red_green", "blue_yellow"]
const TITLES := {"standard": "Standard", "red_green": "Red-green safe", "blue_yellow": "Blue-yellow safe"}
const SETS := {
	"standard": ["e8261c", "1f66ff", "ffc414", "1fae62"],
	"red_green": ["c8321e", "1f66ff", "ffc414", "e4f1ff"],
	"blue_yellow": ["e8261c", "1b4fd0", "ffd9a0", "14b8a0"],
}


static func player(p: int) -> Color:
	var mode := String(Saves.setting("colour_mode"))
	return Color(String(SETS.get(mode, SETS.standard)[p]))


## Danger: landing markers, planted charges.
static func warning() -> Color:
	return Color("ff0d05") if Saves.setting("colour_mode") == "standard" else Color("ff7a00")
