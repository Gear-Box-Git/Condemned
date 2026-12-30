class_name WeaponRig
extends Node3D
## The held weapon bolted to its car, so everyone can see who carries what. Child of the
## car; goes when the car lets go of the weapon, after `linger` seconds if one is set.

var weapon: Weapon
var linger := 0.0
## 1 just after a shot, eases to 0. Kicks a gun back.
var recoil := 0.0
var parts := {}

var _rest := {}


func _ready() -> void:
	var car := weapon.car
	var roof := car.visual.weapon_mount()
	var h := car.spec.half
	var y := car.spec.box_height
	match weapon.id:
		&"rivet_gun":
			_bolt(&"rivet_gun", roof)
			LaneWarning.attach(self, car, 20.0)
		&"dynamite":
			_bolt(&"dynamite_rack", roof)
			for i in weapon.ammo:
				_bolt(&"stick", roof + Vector3(0, 0.22, -0.2 + 0.42 * i), PI / 2, StringName("stick%d" % i))
		&"ball_and_chain":
			_bolt(&"winch", Vector3(0, y - 0.18, h.z + 0.02))
			_bolt(&"ball", Vector3(0, y + 0.2, h.z + 0.75))
		&"magnet":
			_bolt(&"magnet", roof)
		&"wet_cement":
			_bolt(&"mixer", roof)
		&"breaker":
			_bolt(&"breaker_frame", Vector3(0, y - 0.18, -h.z - 0.02))
			_bolt(&"breaker_ram", Vector3(0, y - 0.18, -h.z - 0.02))
			_bolt(&"breaker_rod", Vector3(0, y - 0.18, -h.z - 0.22))
			extend_ram(0.0)
			LaneWarning.attach(self, car, 14.0)


func _bolt(id: StringName, at: Vector3, turn := 0.0, called := &"") -> void:
	var m := WeaponArt.part(id)
	m.position = at
	m.rotation.y = turn
	add_child(m)
	parts[called if called != &"" else id] = m
	_rest[m] = at


func rest_of(id: StringName) -> Vector3:
	return _rest[parts[id]]


## Push the breaker's head this far out of its frame.
func extend_ram(out: float) -> void:
	parts[&"breaker_ram"].position = rest_of(&"breaker_ram") + Vector3(0, 0, -out)
	parts[&"breaker_rod"].scale.z = maxf(out + 0.2, 0.05)


func _physics_process(dt: float) -> void:
	recoil = maxf(recoil - dt * 9.0, 0.0)
	if weapon.id == &"rivet_gun":
		parts[&"rivet_gun"].position = rest_of(&"rivet_gun") + Vector3(0, 0, recoil * 0.12)
	elif weapon.id == &"dynamite":
		for i in 2:
			parts[StringName("stick%d" % i)].visible = i < weapon.ammo
	if weapon.car.weapon == weapon:
		return
	for w in find_children("*", "LaneWarning", false, false):
		w.queue_free()
	linger -= dt
	if linger <= 0.0 or weapon.car.out:
		queue_free()
