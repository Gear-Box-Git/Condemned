class_name SeeThrough
extends Node
## The road runs inside a ship and under a crane, and one camera follows it from above. So
## anything overhead that comes between the lens and the pack, or that the lens is about to
## fly through, dissolves. Its shadow stays, and with it the feeling of being inside.

const FADE_OUT := 3.6
const FADE_IN := 2.0
## Metres of road beyond the leader that must be visible too.
const AHEAD := 15.0
## Room round the lens.
const MARGIN := 3.5

var map: GameMap
## Each is {node, boxes: Array[AABB] in the node's own space, amount}.
var _things: Array[Dictionary] = []


func watch(node: GeometryInstance3D, boxes: Array[AABB]) -> void:
	_things.append({"node": node, "boxes": boxes, "amount": 0.0})


func _process(dt: float) -> void:
	var lens := get_viewport().get_camera_3d() as ChaseCamera
	var eye := Vector3.INF
	var targets := PackedVector3Array()
	if lens and lens.map == map:
		eye = lens.global_position
		var lead := -INF
		for c in lens.live():
			targets.append(c.global_position + Vector3.UP * 0.9)
			lead = maxf(lead, c.race_s)
		if lead > -INF:
			targets.append(map.routes.main.point(map.start_s + lead + AHEAD) + Vector3.UP * 0.5)
	for thing in _things:
		var node: GeometryInstance3D = thing.node
		var hide := not targets.is_empty() and node.is_visible_in_tree() and _blocks(node, thing.boxes, eye, targets)
		var amount := move_toward(thing.amount, 1.0 if hide else 0.0, dt * (FADE_OUT if hide else FADE_IN))
		if amount == thing.amount:
			continue
		thing.amount = amount
		var gone := amount >= 1.0
		node.transparency = 0.0 if gone else amount
		node.cast_shadow = (
			GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			if gone
			else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		)


func _blocks(node: Node3D, boxes: Array[AABB], eye: Vector3, targets: PackedVector3Array) -> bool:
	var inside := node.global_transform.affine_inverse()
	var lens := inside * eye
	for box in boxes:
		if box.grow(MARGIN).has_point(lens):
			return true
		for t in targets:
			if box.intersects_segment(lens, inside * t):
				return true
	return false
