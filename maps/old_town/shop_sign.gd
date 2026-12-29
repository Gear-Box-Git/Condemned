class_name ShopSign
extends SmallDrop
## A board on a gallows post beside the road. Its chains give, it swings out, turns over
## and lies flat on the asphalt, thin enough to drive across.

const HANG_HEIGHT := 5.3
const HANG_OUT := 2.0

## Another map may bring its own, with the same node names.
var model := "res://maps/old_town/models/drops.glb"
var _board: MeshInstance3D
var _from := Transform3D.IDENTITY
var _to := Transform3D.IDENTITY


## `side` is -1 for the infield kerb, 1 for the outer one; `lateral` is where it lands.
func setup(map: GameMap, sign_name: String, label: String, s: float, side: float, lateral: float) -> void:
	title = label
	radius = 1.7
	fall_seconds = 0.85
	var line := map.routes.main
	var out := line.right(s) * side
	var foot := line.point(s, 10.4 * side)
	foot.y = 0.0
	at = line.point(s, lateral)
	at.y = 0.1
	var facing := Basis.looking_at(-out)
	var root := (load(model) as PackedScene).instantiate()
	MatLib.apply(root)
	for part: String in ["sign_post", sign_name]:
		var m := root.find_child(part) as MeshInstance3D
		m.owner = null
		m.get_parent().remove_child(m)
		add_child(m)
		if part == "sign_post":
			m.transform = Transform3D(facing, foot)
		else:
			_board = m
	root.free()
	# The board hangs square to the road, so approaching drivers can read it.
	var square := facing * Basis(Vector3.UP, PI * 0.5)
	_from = Transform3D(square, foot - out * HANG_OUT + Vector3.UP * HANG_HEIGHT)
	_to = Transform3D(Basis(Vector3.UP, 0.35 * side) * square * Basis(Vector3.RIGHT, -PI * 0.5), at)
	_pose(0.0)


func _pose(t: float) -> void:
	# One chain goes first: it dips and swings, then the other lets go.
	var swing := smoothstep(0.0, 0.3, t)
	var fall := clampf((t - 0.22) / 0.78, 0.0, 1.0)
	var spot := _from.origin.lerp(_to.origin, fall)
	spot.y = lerpf(_from.origin.y - swing * 0.35, _to.origin.y, fall * fall)
	var tilt := Basis(_from.basis.z, sin(PI * minf(t * 1.25, 1.0)) * 0.55)
	var turn := _from.basis.get_rotation_quaternion().slerp(
		_to.basis.get_rotation_quaternion(), smoothstep(0.0, 1.0, fall)
	)
	_board.transform = Transform3D(tilt * Basis(turn), spot)


func _land() -> void:
	Fx.dust(get_parent(), at, 0.8, Color(0.55, 0.5, 0.44, 0.45), 12)
	Fx.sparks(get_parent(), at, 14)
