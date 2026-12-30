class_name RemoteDriver
extends RefCounted
## Someone at another computer. Their input arrives a little early, each piece marked with
## the tick it is for, so it takes effect here exactly when it did on their own screen.

## Ticks without news before the car lets go of the pedals.
const PATIENCE := 40

var clock: HostLink

var _waiting := {}
var _last := CarInput.new()
var _missed := 0


func _init(on: HostLink) -> void:
	clock = on


func put(tick: int, input: CarInput) -> void:
	if tick >= clock.tick and tick < clock.tick + 240:
		_waiting[tick] = input


func poll(into: CarInput) -> void:
	if _waiting.has(clock.tick):
		_last = _waiting[clock.tick]
		_missed = 0
	else:
		_missed += 1
		if _missed > PATIENCE:
			_last.clear()
	for t: int in _waiting.keys():
		if t <= clock.tick:
			_waiting.erase(t)
	Wire.copy_input(_last, into)
