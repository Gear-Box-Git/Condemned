extends Node
## Settings, bindings, medals and unlocks in one JSON file. Writes go to a temporary file
## that then replaces the old one, with a backup kept, so a crash never loses a save.

signal changed

const VERSION := 1
const DEFAULTS := {
	"version": VERSION,
	"settings": {
		"master": 0.9, "music": 0.7, "effects": 0.9, "shake": 1.0, "rumble": 1.0,
		"colour_mode": "standard", "fullscreen": true, "quality": "high",
		"player_shapes": false
	},
	"bindings": {},
	"medals": {},
	"looks": {},
	"progress": {},
	"setup": {}
}

## Godot names the save folder after the game. Test builds had this name.
const OLD_FOLDER := "Condemned (working title)"

var path := "user://save.json"
var data := {}


func _ready() -> void:
	if not load_file():
		take_over(OS.get_user_data_dir().get_base_dir().path_join(OLD_FOLDER).path_join("save.json"))


## Start from a save kept somewhere else, and write it to our own path. The old file stays.
func take_over(old: String) -> void:
	if load_file(old):
		save_file()


## False when there was nothing readable, which leaves the defaults.
func load_file(from := path) -> bool:
	data = DEFAULTS.duplicate(true)
	var files: Array[String] = [from, from + ".bak"]
	# Some systems swap files in two steps. Stopped between them, the new save is still
	# complete under its temporary name.
	if not FileAccess.file_exists(from):
		files.insert(0, from + ".tmp")
	for candidate in files:
		var found: Variant = _read(candidate)
		if found is Dictionary:
			_merge(data, found)
			data["version"] = VERSION
			return true
	return false


func _read(file: String) -> Variant:
	if not FileAccess.file_exists(file):
		return null
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(file)) != OK or not json.data is Dictionary:
		push_warning("Save file %s is damaged, trying the backup" % file)
		return null
	return json.data


## Known keys keep their type; unknown keys inside open dictionaries are carried over.
static func _merge(into: Dictionary, from: Dictionary) -> void:
	for key: Variant in from:
		if into.get(key) is Dictionary and from[key] is Dictionary:
			_merge(into[key], from[key])
		elif not into.has(key) or typeof(into[key]) == typeof(from[key]):
			into[key] = from[key]
		elif into[key] is float and from[key] is int:
			into[key] = float(from[key])


func save_file() -> bool:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("Cannot write %s: %s" % [tmp, error_string(FileAccess.get_open_error())])
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.flush()
	var ok := f.get_error() == OK
	f.close()
	if not ok or not _read(tmp) is Dictionary:
		return false
	# Only a readable save may become the backup.
	if _read(path) is Dictionary:
		DirAccess.copy_absolute(path, path + ".bak")
	return DirAccess.rename_absolute(tmp, path) == OK


func setting(key: String) -> Variant:
	return data["settings"][key]


func set_setting(key: String, value: Variant) -> void:
	data["settings"][key] = value
	save_file()
	changed.emit()


static func _device_key(device: int) -> String:
	return "pad" if device >= 0 else "keys%d" % -device


func bindings_for(device: int) -> Dictionary:
	var out := HumanDriver.default_bindings(device)
	var saved: Dictionary = data["bindings"].get(_device_key(device), {})
	for action: String in saved:
		out[action] = int(saved[action])
	return out


func bind(device: int, action: StringName, code: int) -> void:
	var key := _device_key(device)
	if not data["bindings"].has(key):
		data["bindings"][key] = {}
	data["bindings"][key][String(action)] = code
	save_file()
	changed.emit()


## Like bind(), but when `code` already does something else the two actions swap.
func rebind(device: int, action: StringName, code: int) -> void:
	var now := bindings_for(device)
	for other: String in now:
		if now[other] == code and other != String(action):
			bind(device, StringName(other), now[String(action)])
	bind(device, action, code)


func reset_bindings(device: int) -> void:
	data["bindings"].erase(_device_key(device))
	save_file()
	changed.emit()


# Progress


## Best medal on a map's solo job: 0 none, 1 bronze, 2 silver, 3 gold.
func medal(map_id: StringName) -> int:
	return int(_job(map_id).get("medal", 0))


## Best score on a map's solo job, or `none` if it was never finished.
func best(map_id: StringName, none := -1.0) -> float:
	return float(_job(map_id).get("best", none))


## Keep the better medal and the better score. Returns true when either improved.
func record_job(map_id: StringName, new_medal: int, score: float, lower_is_better: bool) -> bool:
	var old := _job(map_id)
	var better: bool = not old.has("best") or (score < old.best if lower_is_better else score > old.best)
	if not better and new_medal <= medal(map_id):
		return false
	data["medals"][String(map_id)] = {
		"medal": maxi(medal(map_id), clampi(new_medal, 0, 3)), "best": score if better else float(old.best)
	}
	save_file()
	changed.emit()
	return true


func medal_total() -> int:
	var sum := 0
	for map_id: String in data["medals"]:
		sum += medal(map_id)
	return sum


func _job(map_id: StringName) -> Dictionary:
	var found: Variant = data["medals"].get(String(map_id), {})
	return found if found is Dictionary else {}


## Small facts such as "tutorial_done" or "cups_won". Any JSON value; numbers load as float.
func progress(key: String, none: Variant = null) -> Variant:
	return data["progress"].get(key, none)


func set_progress(key: String, value: Variant) -> void:
	data["progress"][key] = value
	save_file()
	changed.emit()


## The look a player last picked for a car: {"paint": id, "armour": id}.
func look(player: int, car: StringName) -> Dictionary:
	var found: Variant = data["looks"].get("%d_%s" % [player, car], {})
	return found if found is Dictionary else {}


func set_look(player: int, car: StringName, picked: Dictionary) -> void:
	data["looks"]["%d_%s" % [player, car]] = picked
	save_file()
	changed.emit()
