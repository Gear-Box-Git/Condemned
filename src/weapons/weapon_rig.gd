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
		&"road_saw":
			_bolt(&"saw_frame", roof)
			for i in weapon.ammo:
				_bolt(&"saw_disc", roof + Vector3(0.11 * i, 0.42, -0.5), 0.0, StringName("disc%d" % i))
			LaneWarning.attach(self, car, 20.0)
		&"tow_hook":
			_bolt(&"hook_gun", roof)
			_bolt(&"hook", roof + Vector3(0, 0.36, -0.36))
			LaneWarning.attach(self, car, 20.0)
		&"thumper":
			_bolt(&"thumper", roof)
			_bolt(&"thumper_foot", Vector3(0, 0.3, 0))
		&"tipper":
			_bolt(&"tipper", roof)
			for i in weapon.ammo * 2:
				var at := roof + Vector3(-0.2 + 0.4 * (i % 2), 0.42 + 0.2 * (i / 2), -0.1)
				_bolt(&"block", at, 0.4 * i, StringName("block%d" % i))
		&"crash_cage":
			for i in 3:
				_bolt(&"cage_hoop", Vector3.ZERO, 0.0, StringName("hoop%d" % i))
			for i in 2:
				_bolt(&"cage_rail", Vector3.ZERO, 0.0, StringName("rail%d" % i))
			raise_cage(-1.0)
		&"girder":
			_bolt(&"girder_mount", Vector3(0, y, 0))
			parts[&"girder_mount"].scale.x = h.x
			_bolt(&"girder", Vector3(0, y, 0), PI, &"arm0")
			_bolt(&"girder", Vector3(0, y, 0), 0.0, &"arm1")
			slide_girder(0.0, true, true)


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


## Fold the cage on the roof (below 0) or stand it round the car with this much of it left.
func raise_cage(left: float) -> void:
	var car := weapon.car
	var roof := car.visual.weapon_mount().y
	var h := car.spec.half
	for i in 3:
		var hoop: Node3D = parts[StringName("hoop%d" % i)]
		if left < 0.0:
			hoop.transform = Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, roof + 0.06 + 0.1 * i, 0.55))
			hoop.scale = Vector3(0.8, 1.1, 1.0)
			continue
		hoop.position = Vector3(0, 0.35, (i - 1) * h.z * 0.62)
		hoop.rotation = Vector3.ZERO
		hoop.scale = Vector3(h.x + 0.16, roof - 0.2, 1.0)
		hoop.visible = left > [0.67, 0.0, 0.34][i]
	for i in 2:
		var rail: Node3D = parts[StringName("rail%d" % i)]
		rail.visible = left > 0.34
		rail.position = Vector3((i * 2 - 1) * 0.62 * (h.x + 0.16), roof + 0.15, 0)
		rail.scale.z = h.z * 1.24


func slide_girder(out: float, left_arm: bool, right_arm: bool) -> void:
	var h := weapon.car.spec.half
	for i in 2:
		var arm: Node3D = parts[StringName("arm%d" % i)]
		arm.position.x = (h.x - 1.75 + 1.75 * out) * (i * 2 - 1)
		arm.visible = left_arm if i == 0 else right_arm


func _physics_process(dt: float) -> void:
	recoil = maxf(recoil - dt * 9.0, 0.0)
	if weapon.id == &"rivet_gun":
		parts[&"rivet_gun"].position = rest_of(&"rivet_gun") + Vector3(0, 0, recoil * 0.12)
	elif weapon.id == &"dynamite":
		for i in 2:
			parts[StringName("stick%d" % i)].visible = i < weapon.ammo
	elif weapon.id == &"road_saw":
		for i in 2:
			parts[StringName("disc%d" % i)].visible = i < weapon.ammo
			parts[StringName("disc%d" % i)].rotate_x(-dt * 16.0)
	elif weapon.id == &"tipper":
		for i in 4:
			parts[StringName("block%d" % i)].visible = i < weapon.ammo * 2
		parts[&"tipper"].rotation.x = recoil * 0.35
	elif weapon.id == &"tow_hook":
		# Away on its cable.
		parts[&"hook"].visible = not weapon.active and weapon.ammo > 0
	if weapon.car.weapon == weapon:
		return
	for w in find_children("*", "LaneWarning", false, false):
		w.queue_free()
	linger -= dt
	if linger <= 0.0 or weapon.car.out:
		queue_free()
