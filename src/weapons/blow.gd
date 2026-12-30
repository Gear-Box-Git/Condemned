class_name Blow
extends RefCounted
## What every weapon needs to hit a car: how far a point is from its bodywork, and one way
## to hurt and shove it.

const USUAL_MASS := 1200.0
## Share of the shove that still gets through a crash cage.
const CAGED := 0.35


## The point of the car's hull nearest to `point`, in world space.
static func nearest(car: Car, point: Vector3) -> Vector3:
	var h := car.spec.half
	var mid := Vector3(0, car.spec.box_height, 0)
	var local := car.global_transform.affine_inverse() * point - mid
	return car.global_transform * (local.clamp(-h, h) + mid)


## Metres from the hull; 0 inside it.
static func gap(car: Car, point: Vector3) -> float:
	return nearest(car, point).distance_to(point)


## `shove` is a change of speed for a car of usual weight; heavy cars move less. `spin` is
## a change of yaw rate. A car just set back on the road is left alone.
static func strike(
	car: Car, at: Vector3, dir: Vector3, damage: float, shove: Vector3, spin: float, attacker: int
) -> void:
	if car.out or car.shield > 0.0 or car.replica:
		return
	if car.weapon and car.weapon.absorb(damage):
		car.apply_central_impulse(shove * USUAL_MASS * CAGED)
		return
	car.take_hit(at, dir, damage, attacker)
	car.apply_central_impulse(shove * USUAL_MASS)
	car.apply_torque_impulse(Vector3.UP * spin * car.inertia.y * USUAL_MASS / car.mass)


static func rivals(tree: SceneTree, of: Car) -> Array[Car]:
	var list: Array[Car] = []
	for c: Car in tree.get_nodes_in_group(&"cars"):
		if c != of and not c.out:
			list.append(c)
	return list
