class_name Jobs
extends RefCounted
## Finds each map's solo job.


static func path(map_id: StringName) -> String:
	return "res://maps/%s/job.gd" % map_id


static func exists(map_id: StringName) -> bool:
	return ResourceLoader.exists(path(map_id))


## A fresh job to read or play, or null if the map has none yet.
static func for_map(map_id: StringName) -> SoloJob:
	return (load(path(map_id)) as GDScript).new() if exists(map_id) else null


static func all() -> Array[StringName]:
	return GameMap.IDS.filter(exists)
