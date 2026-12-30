class_name Seats
extends RefCounted
## Who sits where before a match: joining, choosing a car and look, ready. No nodes, so
## tests can drive it.

enum Row { CAR, PAINT, ARMOUR }
## What a press did.
enum Did { NOTHING, JOINED, CHANGED, READY, UNREADY, LEFT, GO, CLOSE }

## Most people who may join.
var limit := 4
var device: Array[int] = [-99, -99, -99, -99]
var car: Array[StringName] = [&"muscle", &"pickup", &"buggy", &"muscle"]
var ready: Array[bool] = [false, false, false, false]
var row: Array[int] = [0, 0, 0, 0]
var look: Array[Dictionary] = [{}, {}, {}, {}]
## Unlocked look ids per row kind; empty lists hide that row.
var paints: Array = []
var armours: Array = []


func seat_of(dev: int) -> int:
	return device.find(dev)


func people() -> int:
	return device.filter(func(d: int) -> bool: return d != GameConfig.DEVICE_BOT).size()


func all_ready() -> bool:
	for p in 4:
		if device[p] != GameConfig.DEVICE_BOT and not ready[p]:
			return false
	return people() > 0


func rows() -> Array[int]:
	var out: Array[int] = [Row.CAR]
	if paints.size() > 1:
		out.append(Row.PAINT)
	if armours.size() > 1:
		out.append(Row.ARMOUR)
	return out


func press(action: StringName, dev: int) -> Did:
	var p := seat_of(dev)
	if p < 0:
		if action == &"back" and people() == 0:
			return Did.CLOSE
		return join(dev) if action == &"accept" else Did.NOTHING
	if action == &"accept":
		return _accept(p)
	if action == &"back":
		return _back(p)
	if ready[p]:
		return Did.NOTHING
	var by := 1 if action in [&"down", &"right"] else -1
	if action in [&"left", &"right"]:
		_change(p, by)
	else:
		var open := rows()
		row[p] = open[posmod(open.find(row[p]) + by, open.size())]
	return Did.CHANGED


func _accept(p: int) -> Did:
	if ready[p]:
		return Did.GO if all_ready() else Did.NOTHING
	ready[p] = true
	# Alone there is nobody to wait for.
	return Did.GO if limit == 1 else Did.READY


func _back(p: int) -> Did:
	if ready[p]:
		ready[p] = false
		return Did.UNREADY
	device[p] = GameConfig.DEVICE_BOT
	return Did.CLOSE if people() == 0 else Did.LEFT


func join(dev: int) -> Did:
	if people() >= limit:
		return Did.NOTHING
	var p := device.find(GameConfig.DEVICE_BOT)
	device[p] = dev
	ready[p] = false
	row[p] = Row.CAR
	look[p] = {} if dev <= Net.REMOTE else Saves.look(p, car[p]).duplicate()
	return Did.JOINED


func _change(p: int, by: int) -> void:
	if row[p] == Row.CAR:
		var ids := CarSpec.ids()
		car[p] = ids[posmod(ids.find(car[p]) + by, ids.size())]
		look[p] = Saves.look(p, car[p]).duplicate()
		return
	var key := "paint" if row[p] == Row.PAINT else "armour"
	var from: Array = paints if row[p] == Row.PAINT else armours
	var at := maxi(from.find(look[p].get(key, from[0])), 0)
	look[p][key] = from[posmod(at + by, from.size())]
	Saves.set_look(p, car[p], look[p])


## Someone at this computer has a seat.
func any_here() -> bool:
	return device.any(func(d: int) -> bool: return d > GameConfig.DEVICE_EMPTY)


## Bots take cars nobody else has while there are any left, so a grid is always a mix.
func deal_bot_cars(rng: RandomNumberGenerator) -> void:
	var bag: Array[StringName] = []
	for p in 4:
		if device[p] != GameConfig.DEVICE_BOT:
			continue
		if bag.is_empty():
			bag = CarSpec.ids().filter(func(id: StringName) -> bool: return not _driven(id))
		car[p] = bag.pop_at(rng.randi() % bag.size())
		look[p] = {}


func _driven(id: StringName) -> bool:
	for p in 4:
		if device[p] != GameConfig.DEVICE_BOT and car[p] == id:
			return true
	return false


func load_from(config: GameConfig) -> void:
	device = config.devices.duplicate()
	car = config.cars.duplicate()
	look = config.looks.duplicate(true)
	for p in 4:
		if device[p] == GameConfig.DEVICE_EMPTY:
			device[p] = GameConfig.DEVICE_BOT


func write_to(config: GameConfig) -> void:
	config.devices = device.duplicate()
	config.cars = car.duplicate()
	config.looks = look.duplicate(true)
