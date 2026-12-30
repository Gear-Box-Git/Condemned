class_name CreditsScreen
extends MenuScreen
## Who made it and what it stands on.

const LINES := [
	["Concept and game plan", "Gear-Box-Git"],
	["Design, code, models, sound and music", "Claude, by Anthropic"],
	["Engine", "Godot Engine, MIT licence, godotengine.org/license"],
	["Physics", "Jolt Physics, MIT licence"],
	["Typeface", "Archivo by The Archivo Project Authors, SIL Open Font License 1.1"],
	["Tools", "Blender, NumPy and SciPy"],
]


func _init() -> void:
	super()
	view = &"far"
	accept_hint = ""


func build() -> void:
	var box := slab("Credits", 1200.0)
	for l: Array in LINES:
		var pad := MarginContainer.new()
		pad.add_theme_constant_override("margin_left", 20)
		pad.add_theme_constant_override("margin_right", 20)
		pad.add_theme_constant_override("margin_bottom", 14)
		var pair := UiStyle.column(0)
		pair.add_child(UiStyle.label(l[0], 23, UiStyle.SOFT))
		pair.add_child(UiStyle.label(l[1], 30))
		pad.add_child(pair)
		box.add_child(pad)
