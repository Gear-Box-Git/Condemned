class_name SnowLog
extends OilDrum
## A length of trunk off a woodpile. It comes over the snow bank instead of off a kerb.


func _pose(t: float) -> void:
	var k := 1.0 - (1.0 - t) * (1.0 - t)
	var spot := _from.lerp(at, k)
	var over := smoothstep(0.0, 0.3, k) * (1.0 - smoothstep(0.45, 0.75, k))
	spot.y = lerpf(1.35, at.y, smoothstep(0.4, 0.75, k)) + over * 0.35
	var way := Vector2(at.x - _from.x, at.z - _from.z).length()
	_body.transform = Transform3D(Basis(_roll, (k - 1.0) * way / DRUM_RADIUS) * _axis_turn, spot)
