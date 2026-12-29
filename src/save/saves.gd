extends Node
## Settings, bindings, medals and unlocks in one JSON file. Writes go to a temporary file
## that then replaces the old one, with a backup kept, so a crash never loses a save.

signal changed

const VERSION := 1
const DEFAULTS := {
	"version": VERSION,
	"settings": {
		"master": 0.9, "music": 0.7, "effects": 0.9, "shake": 1.0, "rumble": 1.0,
		"colour_mode": "standard", "fullscreen": true, "quality": "high"
	},
	"bindings": {},
	"medals": {},
	"looks": {}
}

var path := "user://save.json"
var data := {}


func _ready() -> void:
	load_file()


func load_file() -> void:
	data = DEFAULTS.duplicate(true)
	for candidate: String in [path, path + ".bak"]:
		var found: Variant = _read(candidate)
		if found is Dictionary:
			_merge(data, found)
			data["version"] = VERSION
			return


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
