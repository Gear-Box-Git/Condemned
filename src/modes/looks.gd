class_name Looks
extends RefCounted
## Paint patterns and armour finishes. Medals unlock these and nothing else, and they change
## nothing but looks. Paint always keeps the player's colour on most of the car, so the four
## stay easy to tell apart.

const PLAIN := &"plain"

## Medals count one for bronze, two for silver, three for gold: 24 in all.
## id, title, medals needed, pattern number in car_paint.gdshader, second colour
const PAINTS := [
	[&"plain", "Plain", 0, 0, "ffffff"],
	[&"primer", "Primer patches", 1, 1, "6b6660"],
	[&"two_tone", "Two-tone", 4, 2, "e6dfcf"],
	[&"stripes", "Twin stripes", 8, 3, "ece7dc"],
	[&"hazard", "Hazard bars", 13, 4, "17171a"],
	[&"checks", "Checks", 19, 5, "e9e4d8"],
]
## id, title, medals needed, then per steel: tint, rubbed tint, roughness, metallic, rust
const ARMOURS := [
	[&"plain", "Raw steel", 0, {}],
	[&"rusted", "Rusted", 2, {
		"steel_raw": ["6b3a20", "8d6a50", 0.85, 0.25, 1.0], "steel_dark": ["3a2318", "6d4a35", 0.8, 0.3, 0.9]
	}],
	[&"olive", "Army surplus", 6, {
		"steel_raw": ["474d30", "8b8a78", 0.75, 0.05, 0.25], "steel_dark": ["2b2f20", "6a6a5c", 0.7, 0.2, 0.2]
	}],
	[&"galvanised", "Galvanised", 10, {
		"steel_raw": ["aeb4b8", "d6dadc", 0.42, 0.85, 0.05], "steel_dark": ["7e8488", "b9bec1", 0.45, 0.8, 0.08]
	}],
	[&"blackened", "Blackened", 16, {
		"steel_raw": ["1b1b1d", "77736c", 0.4, 0.5, 0.05], "steel_dark": ["101011", "5c5953", 0.42, 0.5, 0.05]
	}],
	[&"brass", "Brass", 24, {
		"steel_raw": ["a87b2e", "e0bd6c", 0.32, 0.95, 0.0], "steel_dark": ["6d4c1c", "c29a4e", 0.36, 0.9, 0.0]
	}],
]


## [{id, title, medals}, ...], easiest first.
static func paints() -> Array[Dictionary]:
	return _list(PAINTS)


static func armours() -> Array[Dictionary]:
	return _list(ARMOURS)


static func _list(from: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for row: Array in from:
		out.append({"id": row[0], "title": row[1], "medals": row[2]})
	return out


static func _row(from: Array, id: StringName) -> Array:
	for row: Array in from:
		if row[0] == id:
			return row
	return from[0]


static func is_paint_unlocked(id: StringName, medals := Saves.medal_total()) -> bool:
	return _row(PAINTS, id)[2] <= medals


static func is_armour_unlocked(id: StringName, medals := Saves.medal_total()) -> bool:
	return _row(ARMOURS, id)[2] <= medals


## The name to show for a paint or armour id.
static func title(id: StringName) -> String:
	for row: Array in PAINTS + ARMOURS:
		if row[0] == id:
			return row[1]
	return ""


## Ids of everything that opens between two medal counts, for the results screen.
static func unlocked_between(before: int, now: int) -> Array[StringName]:
	var out: Array[StringName] = []
	for row: Array in PAINTS + ARMOURS:
		if row[2] > before and row[2] <= now:
			out.append(row[0])
	return out


## Dresses a car. `look` is {"paint": id, "armour": id}; anything missing or unknown is plain.
static func apply(visual: CarVisual, look: Dictionary) -> void:
	var model := visual as CarModel
	if model == null:
		return
	var paint := _row(PAINTS, look.get("paint", PLAIN))
	var coat: ShaderMaterial = model.materials["paint"]
	coat.set_shader_parameter(&"pattern", paint[3])
	coat.set_shader_parameter(&"trim", Color(paint[4]))
	var finish: Dictionary = _row(ARMOURS, look.get("armour", PLAIN))[3]
	for id: String in ["steel_raw", "steel_dark"]:
		var m: ShaderMaterial = model.materials.get(id)
		if m == null:
			continue
		# Plain puts the model's own numbers back.
		var own: Array = CarModel.LOOKS[id]
		var f: Array = finish.get(id, [own[0], own[1], own[2], own[3], own[4]])
		m.set_shader_parameter(&"tint", Color(f[0]))
		m.set_shader_parameter(&"worn_tint", Color(f[1]))
		m.set_shader_parameter(&"roughness", f[2])
		m.set_shader_parameter(&"metallic", f[3])
		m.set_shader_parameter(&"rust", f[4])
