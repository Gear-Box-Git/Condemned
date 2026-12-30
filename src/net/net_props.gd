class_name NetProps
extends RefCounted
## Things on the road that every computer in a networked match must show: sticks, balls,
## scraps, panels, dents. The host simulates them. A joining computer builds copies with
## `net_make` and only places them.
##
## A node takes part by being in the group `net_prop` and having net_kind(), net_args() and
## a static net_make(runner, args). See docs/INTERFACES.md.

const GROUP := &"net_prop"
## kind -> script with a static net_make(runner: MatchRunner, args: Array) -> Node3D
const KINDS := {
	&"dynamite": "res://src/weapons/dynamite_stick.gd",
	&"litter": "res://src/weapons/litter.gd",
	&"panel": "res://src/match/loose_panel.gd",
	&"ball": "res://src/weapons/wrecking_ball.gd",
	&"cement": "res://src/weapons/cement_patch.gd",
	&"dent": "res://src/weapons/road_dent.gd",
	&"breaker": "res://src/weapons/breaker_strike.gd",
	&"saw": "res://src/weapons/saw_disc.gd",
	&"tow": "res://src/weapons/tow_line.gd",
	&"thumper": "res://src/weapons/thumper_slam.gd",
	&"gunner": "res://src/match/gunner.gd",
	&"rocket": "res://src/match/camera_rocket.gd",
}
## Set on a body while a car carries it: the player it rides with.
const CARRIER := &"carrier"


static func make(kind: StringName, runner: MatchRunner, args: Array) -> Node3D:
	if not KINDS.has(kind):
		return null
	var script: GDScript = load(KINDS[kind])
	return script.call(&"net_make", runner, args)


## The player whose car `prop` moves with, or -1. Its place is then sent relative to that
## car, so nothing stretches between a car and what it tows when the two are drawn a moment
## apart.
static func anchor(prop: Node3D) -> int:
	if prop.has_meta(CARRIER):
		return prop.get_meta(CARRIER)
	return prop.call(&"net_anchor") if prop.has_method(&"net_anchor") else -1


static func state(prop: Object) -> Array:
	return prop.call(&"net_state") if prop.has_method(&"net_state") else []


## A body nobody simulates: it goes where it is put and touches nothing.
static func still(body: RigidBody3D) -> void:
	body.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	body.freeze = true
	body.collision_layer = 0
	body.collision_mask = 0
