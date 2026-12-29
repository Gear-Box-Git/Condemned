class_name HunterDriver
extends BotDriver
## A rival in a solo job. It races like any bot until the player is near, then rams them.
## Ahead of the player it waits for them. Same car, same grip, no extra speed.

const SEES := 24.0
const WAITS_FROM := 18.0
## After a hit it drops back and lets the player breathe, by skill.
const CALM_SECONDS: Array[float] = [8.0, 5.0, 3.0]
const TOUCH := 4.2

var prey: Car

var _calm := 0.0


func poll(into: CarInput, rivals: Array[Car], dt: float) -> void:
	super(into, rivals, dt)
	if prey == null or prey.out or car.controls_locked:
		return
	_calm -= dt
	if _calm <= 0.0 and car.global_position.distance_to(prey.global_position) < TOUCH:
		_calm = CALM_SECONDS[skill]
	var ahead := car.race_s - prey.race_s
	if ahead > 2.0:
		if ahead > WAITS_FROM and car.forward_speed > 6.0:
			into.throttle = 0.0
			into.brake = 0.4
		return
	if _calm > 0.0 or ahead < -SEES or prey.spot.branch != car.spot.branch:
		return
	var lead := prey.global_position + prey.linear_velocity * 0.3
	var to := car.global_transform.affine_inverse() * lead
	var angle := atan2(to.x, -to.z)
	if absf(angle) < 0.9:
		into.steer = clampf(angle * 2.4, -1.0, 1.0)
		into.throttle = [0.7, 0.85, 1.0][skill]
		into.brake = 0.0
		into.handbrake = false
