class_name CarSpec
extends RefCounted
## Handling numbers for one car. Differences are small on purpose: a few per cent each.

var id: StringName
var title: String
var mass := 1200.0
## m/s
var top_speed := 30.0
## m/s^2 from standstill
var accel := 15.0
var brake := 30.0
## Sideways m/s^2 the tyres hold before sliding
var grip := 24.0
## Share of grip kept off the road and on rubble
var rough_grip := 0.8
## Turn rate at low speed, rad/s
var turn_rate := 2.7
## Half size of the collision box
var half := Vector3(0.98, 0.42, 2.25)
## Height of the box centre above the wheel contact plane
var box_height := 0.78
var wheel_radius := 0.36
## Wheel hub positions: half track, front axle z, rear axle z (forward is -z)
var half_track := 0.82
var front_z := -1.38
var rear_z := 1.38
var travel := 0.34
## The engine stands in the open instead of under a bonnet.
var bare_engine := false


static func ids() -> Array[StringName]:
	return [&"muscle", &"pickup", &"buggy", &"hatch", &"van", &"rod"]


static func get_spec(car_id: StringName) -> CarSpec:
	var c := CarSpec.new()
	c.id = car_id
	match car_id:
		&"muscle":
			c.title = "Muscle car"
			c.top_speed = 31.8
			c.accel = 15.5
		&"pickup":
			c.title = "Pickup"
			c.mass = 1550.0
			c.top_speed = 31.0
			c.accel = 15.2
			c.grip = 24.6
			c.half = Vector3(1.0, 0.5, 2.35)
			c.box_height = 0.92
			c.wheel_radius = 0.42
			c.half_track = 0.84
			c.front_z = -1.5
			c.rear_z = 1.42
			c.rough_grip = 0.84
		&"buggy":
			c.title = "Buggy"
			c.mass = 1050.0
			c.top_speed = 30.1
			c.accel = 15.0
			c.grip = 25.5
			c.rough_grip = 0.95
			c.half = Vector3(0.95, 0.4, 1.95)
			c.box_height = 0.9
			c.wheel_radius = 0.48
			c.half_track = 0.95
			c.front_z = -1.3
			c.rear_z = 1.25
			c.travel = 0.45
			c.bare_engine = true
		&"hatch":
			c.title = "Hatchback"
			c.mass = 1080.0
			c.top_speed = 30.5
			c.accel = 15.5
			c.grip = 25.0
			c.turn_rate = 2.95
			c.half = Vector3(0.95, 0.44, 1.98)
			c.box_height = 0.8
			c.wheel_radius = 0.35
			c.half_track = 0.8
			c.front_z = -1.22
			c.rear_z = 1.2
		&"van":
			c.title = "Van"
			c.mass = 1420.0
			c.top_speed = 31.15
			c.accel = 15.1
			c.brake = 36.0
			c.grip = 24.8
			c.half = Vector3(0.99, 0.54, 2.32)
			c.box_height = 0.96
			c.wheel_radius = 0.39
			c.half_track = 0.84
			c.front_z = -1.42
			c.rear_z = 1.38
			c.rough_grip = 0.82
		&"rod":
			c.title = "Hot rod"
			c.mass = 1120.0
			c.top_speed = 31.2
			c.accel = 16.6
			c.grip = 23.6
			c.half = Vector3(0.96, 0.42, 2.05)
			c.box_height = 0.82
			c.wheel_radius = 0.43
			c.half_track = 0.86
			c.front_z = -1.5
			c.rear_z = 1.3
			c.bare_engine = true
		_:
			push_error("unknown car %s" % car_id)
	return c


## Hub position at rest. Order is front left, front right, rear left, rear right.
func wheel_position(i: int) -> Vector3:
	var x := -half_track if i % 2 == 0 else half_track
	return Vector3(x, wheel_radius, front_z if i < 2 else rear_z)
