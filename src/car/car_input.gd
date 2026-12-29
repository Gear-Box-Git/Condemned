class_name CarInput
extends RefCounted
## One frame of driving. Humans, bots, replays and tests all produce this and nothing else.

var throttle := 0.0
var brake := 0.0
## -1 left, 1 right
var steer := 0.0
var handbrake := false
var fire := false
var look_back := false


func clear() -> void:
	throttle = 0.0
	brake = 0.0
	steer = 0.0
	handbrake = false
	fire = false
	look_back = false
