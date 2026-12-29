class_name CarDamage
extends RefCounted
## Where a car is hurt and what that costs. There is no health number on screen: the
## visual reads these zones and shows dents, bare metal, lost panels, smoke and fire.

enum Zone { FRONT, REAR, LEFT, RIGHT }

## Fully wrecked at 1.0.
const PANEL_OFF := 0.38
const SMOKE := 0.45
const FIRE := 0.75
## Worst handling cost. The brief asks for about 5%, never above 8%.
const MAX_PENALTY := 0.06

var zones := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var total := 0.0
var panels_off := [false, false, false, false]


func reset() -> void:
	zones.fill(0.0)
	total = 0.0
	panels_off.fill(false)


static func zone_of(local_point: Vector3, half: Vector3) -> Zone:
	var fx := local_point.x / half.x
	var fz := local_point.z / half.z
	if absf(fz) > absf(fx) * 0.8:
		return Zone.FRONT if fz < 0.0 else Zone.REAR
	return Zone.LEFT if fx < 0.0 else Zone.RIGHT


## `amount` is a share of a whole car. True if this hit knocked the panel off.
func hit(zone: Zone, amount: float) -> bool:
	zones[zone] = minf(zones[zone] + amount * 1.6, 1.0)
	total = minf(total + amount, 1.0)
	if zones[zone] >= PANEL_OFF and not panels_off[zone]:
		panels_off[zone] = true
		return true
	return false


func wrecked() -> bool:
	return total >= 1.0


func speed_factor() -> float:
	return 1.0 - MAX_PENALTY * zones[Zone.FRONT]


func grip_factor() -> float:
	return 1.0 - MAX_PENALTY * zones[Zone.REAR]


## Added to steering; positive pulls right. A hurt left side drags left.
func steer_pull() -> float:
	return MAX_PENALTY * (zones[Zone.RIGHT] - zones[Zone.LEFT])
