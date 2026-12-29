extends Node
## All sound goes through here. The rest of the game emits Bus events or calls play();
## it never touches players or buses. This is the silent base version.


func play(_event: StringName, _at := Vector3.INF, _strength := 1.0) -> void:
	pass


## Engine, tyre and scrape loops follow the car until it leaves the tree.
func attach_car(_car: Car) -> void:
	pass


## 0 calm, 1 everything is falling down.
func set_music_intensity(_level: float) -> void:
	pass
