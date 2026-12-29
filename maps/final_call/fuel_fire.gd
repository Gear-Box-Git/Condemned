class_name FuelFire
extends Node3D
## Burning fuel on the road. Drive through it and the car is alight for a couple of
## seconds: it costs about a fifth of a car, never more from one crossing.

## Seconds a car burns after leaving the fire, seconds between bites, and what one costs.
const ALIGHT := 1.6
const BITE_EVERY := 0.25
const BITE := 0.03
## Wheels higher than this over the road are clear of it.
const CLEAR := 1.1

var routes: RouteMap
var patches: Array = []
## 0 out, 1 the whole of every patch burning.
var reach := 0.0

## [node, share of the fire's spread at which it lights]
var _flames: Array[Array] = []
var _lights: Array[OmniLight3D] = []
## car -> [seconds left, seconds to the next bite, flames on it, bites so far]
var _alight := {}


func setup(on: RouteMap, where: Array) -> void:
	routes = on
	patches = where
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for p: Array in patches:
		for i in 18:
			# Fires gather in clumps, tall in the middle and low round the edge.
			var c := (i % 3) * 2.1 + float(p[0])
			var a := i * 2.4
			var near := sqrt(floorf(i / 3.0) / 6.0) * 0.36
			var mid := Vector2(cos(c), sin(c)) * 0.52
			var at_unit := mid + Vector2(cos(a), sin(a)) * near
			var s: float = p[0] + at_unit.x * p[2]
			var lat: float = p[1] + at_unit.y * p[3]
			var tall := lerpf(2.7, 0.8, near / 0.36) * rng.randf_range(0.75, 1.2)
			var at := on.main.point(s, lat) + Vector3.UP * 0.04
			var m := TownKit.flame(self, at, Vector2(tall * rng.randf_range(1.0, 1.6), tall), rng.randf())
			# Lit from the tanks outward.
			_flames.append([m, clampf(inverse_lerp(-7.0, -0.5, lat) * 0.85, 0.0, 0.95), m.transform])
		var glow := OmniLight3D.new()
		glow.light_color = Color(1.0, 0.5, 0.18)
		glow.omni_range = 11.0
		glow.omni_attenuation = 1.2
		glow.light_specular = 0.1
		add_child(glow)
		glow.position = on.main.point(p[0], p[1]) + Vector3.UP * 2.2
		_lights.append(glow)
	set_reach(0.0)


func set_reach(k: float) -> void:
	reach = k
	visible = k > 0.0
	for f in _flames:
		var up := smoothstep(float(f[1]), float(f[1]) + 0.05, k * 1.001)
		(f[0] as Node3D).visible = up > 0.0
		var home: Transform3D = f[2]
		(f[0] as Node3D).transform = Transform3D(home.basis.scaled(Vector3.ONE * maxf(up, 0.05)), home.origin)
	for l in _lights:
		l.light_energy = 2.0 * k
	if k <= 0.0:
		put_out()


func put_out() -> void:
	for car: Car in _alight.keys():
		_drop(car)


func burns_at(at: Vector3, hint_s: float) -> bool:
	var on := routes.main.project(at, hint_s)
	for p: Array in patches:
		var d := Vector2(routes.main.delta(p[0], on.x) / float(p[2]), (on.y - float(p[1])) / float(p[3]))
		if d.length() < 1.0 and inverse_lerp(-7.0, -0.5, on.y) * 0.85 <= reach:
			return at.y - routes.main.point(on.x).y < CLEAR
	return false


func is_alight(car: Car) -> bool:
	return _alight.has(car)


func _physics_process(dt: float) -> void:
	if reach <= 0.0:
		return
	for car: Car in get_tree().get_nodes_in_group(&"cars"):
		if car.out or car.shield > 0.0:
			_drop(car)
			continue
		if car.spot.s > 480.0 and burns_at(car.global_position, car.spot.s):
			if not _alight.has(car):
				_alight[car] = [ALIGHT, 0.0, _dress(car), 0]
			_alight[car][0] = ALIGHT
		if _alight.has(car):
			_burn(car, dt)


func _burn(car: Car, dt: float) -> void:
	var a: Array = _alight[car]
	a[0] -= dt
	a[1] -= dt
	if a[1] <= 0.0:
		a[1] = BITE_EVERY
		# Licks round the car, one side after another.
		var h := car.spec.half
		var spots := [Vector3(0, 0.6, -h.z), Vector3(h.x, 0.6, 0), Vector3(0, 0.6, h.z), Vector3(-h.x, 0.6, 0)]
		var at: Vector3 = spots[int(a[3]) % 4]
		a[3] += 1
		car.take_hit(car.global_transform * at, car.global_basis * -at.normalized(), BITE, -1)
	if a[0] <= 0.0:
		_drop(car)


static func _dress(car: Car) -> Node3D:
	var root := Node3D.new()
	car.add_child(root)
	var h := car.spec.half
	for k: Array in [
		[Vector3(-0.5, 0.5, -h.z * 0.5), 1.0], [Vector3(0.55, 0.5, 0.2), 1.2], [Vector3(-0.3, 0.5, h.z * 0.7), 1.3]
	]:
		TownKit.flame(root, k[0], Vector2(k[1] * 0.9, k[1]), k[1])
	return root


func _drop(car: Car) -> void:
	if _alight.has(car):
		var flames: Node3D = _alight[car][2]
		if is_instance_valid(flames):
			flames.queue_free()
		_alight.erase(car)


func _exit_tree() -> void:
	_alight.clear()
