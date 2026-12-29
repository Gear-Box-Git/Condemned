extends Weapon
## Fire drops a wrecking ball on a chain behind the car. It carries its own momentum, so
## turning swings it out and braking sends it past. Fire again lets it go. Counter: stay
## tight behind, where it has no swing, or well clear.

const SECONDS := 9.0

var ball: WreckingBall
var left := 0.0


func _use() -> bool:
	ball = WreckingBall.new()
	ball.owner_car = car
	world.add_child(ball)
	ball.hang()
	left = SECONDS
	active = true
	rig.parts[&"ball"].hide()
	Bus.weapon_fired.emit(car, id)
	Bus.weapon_moment.emit(id, &"drop", ball.global_position, 0.6)
	# Kept until the ball is let go.
	return false


func _running(dt: float, pressed: bool) -> void:
	left -= dt
	if pressed or left <= 0.0 or not is_instance_valid(ball):
		if is_instance_valid(ball):
			ball.let_go()
		active = false
		ammo = 0


func bot_wants_fire(rivals: Array[Car]) -> bool:
	for r in rivals:
		var to := r.global_position - car.global_position
		if not active:
			if to.length() < 13.0 and absf(r.spot.lateral - car.spot.lateral) < 6.0:
				return true
		elif is_instance_valid(ball):
			# Let go when it is already flying at someone.
			var way := ball.velocity - r.linear_velocity
			var gap := r.global_position - ball.global_position
			if gap.length() < 12.0 and way.length() > 9.0 and way.normalized().dot(gap.normalized()) > 0.97:
				return true
	return false
