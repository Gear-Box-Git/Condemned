extends "res://tools/car_showcase.gd"
## Renders the weapons for looking at. Usage:
## tools/weapon_showcase.sh DIR [held held2 front front2 pickups road action action2]
## FROM=3 starts the row at the fourth car, to see other pairs.

const SHOTS := {
	"held": [Vector3(0.5, 5.2, 10.5), Vector3(0, 0.6, 0.4), 40.0],
	"held2": [Vector3(0.5, 5.2, 10.5), Vector3(0, 0.6, 0.4), 40.0],
	"front2": [Vector3(-3.0, 3.2, -10.5), Vector3(0, 0.7, 0), 42.0],
	"action2": [Vector3(0, 10.5, 17.0), Vector3(0, 0.5, -0.5), 42.0],
	"front": [Vector3(-3.0, 3.2, -10.5), Vector3(0, 0.7, 0), 42.0],
	"pickups": [Vector3(0, 4.6, 9.0), Vector3(0, 0.8, 0), 36.0],
	"road": [Vector3(0, 7.5, 11.0), Vector3(0, 0, 0), 38.0],
	"action": [Vector3(0, 9.5, 15.0), Vector3(0, 0.5, -1.5), 40.0],
}

var _world := Node3D.new()
var _cars: Array[Car] = []


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_world)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	body.add_child(shape)
	add_child(body)
	super()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var dir := args[0]
	DirAccess.make_dir_recursive_absolute(dir)
	var shots := args.slice(1) if args.size() > 1 else PackedStringArray(SHOTS.keys())
	for shot in shots:
		for n in _world.get_children():
			n.queue_free()
		for c in _cars:
			c.queue_free()
		_cars.clear()
		await get_tree().physics_frame
		await get_tree().physics_frame
		# Nothing is drawn while the scene plays out; particles still get the last few frames.
		RenderingServer.render_loop_enabled = false
		await call("_" + shot)
		RenderingServer.render_loop_enabled = true
		var v: Array = SHOTS[shot]
		_cam.fov = v[2]
		_cam.look_at_from_position(v[0], v[1])
		for i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/weapons_%s.png" % [dir, shot])
		print("saved ", shot)
	get_tree().quit()


func _add_car(player: int, spec: StringName, x: float, z: float, weapon := &"") -> Car:
	var c := Car.create(spec, player % 4, COLOURS[COLOURS.keys()[player % 4]])
	c.add_to_group(&"cars")
	add_child(c)
	c.place(Transform3D(Basis.IDENTITY, Vector3(x, 0.02, z)))
	c.controls_locked = false
	if weapon != &"":
		c.weapon = Weapon.create(weapon, c, _world)
	_cars.append(c)
	return c


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _held(first := 0) -> void:
	var ids := CarSpec.ids()
	var skip := int(OS.get_environment("FROM"))
	for i in 6:
		_add_car(i, ids[(i + skip) % ids.size()], (i - 2.5) * 2.6, 0, Weapon.ids()[first + i])
	await _ticks(20)


func _held2() -> void:
	await _held(6)


func _front2() -> void:
	await _held(6)


func _front() -> void:
	await _held()


func _pickups() -> void:
	for i in 12:
		var p := WeaponPickup.new()
		_world.add_child(p)
		p.position = Vector3((i % 6 - 2.5) * 1.9, 0, -1.5 + (i / 6) * 3.0)
	await _ticks(3)


func _road() -> void:
	RoadDent.blast(_world, Vector3(-4.6, 0.2, 0))
	CementPatch.pour(_world, Vector3(0, 0.2, 0), Vector3.FORWARD)
	var b := CementPatch.pour(_world, Vector3(4.8, 0.2, 0), Vector3.FORWARD)
	await _ticks(30)
	b._harden()


func _action() -> void:
	var swing := _add_car(0, &"muscle", -5.0, 2.0, &"ball_and_chain")
	var pull := _add_car(1, &"pickup", 0.0, 2.0, &"magnet")
	var ram := _add_car(2, &"buggy", 5.0, 2.0, &"breaker")
	_add_car(3, &"muscle", 5.0, -3.4)
	for i in 3:
		var l := Litter.create([&"scrap_c", &"chunk_a", &"chunk_b"][i], 30.0, 0.1)
		_world.add_child(l)
		l.position = Vector3(i - 1.0, 0.4, 6.0)
	await _ticks(5)
	swing.input.fire = true
	pull.input.fire = true
	await _ticks(2)
	swing.weapon.ball.velocity = Vector3(7, 0, 1)
	await _ticks(34)
	ram.input.fire = true
	await _ticks(19)


func _action2() -> void:
	var cage := _add_car(0, &"muscle", -7.5, 0.0, &"crash_cage")
	var beam := _add_car(1, &"pickup", -2.2, 1.0, &"girder")
	var tow := _add_car(2, &"buggy", 2.6, 5.0, &"tow_hook")
	_add_car(3, &"muscle", 2.6, -5.0)
	var slam := _add_car(0, &"pickup", 7.6, -2.0, &"thumper")
	var saw := _add_car(1, &"muscle", -5.0, 7.5, &"road_saw")
	var tip := _add_car(2, &"pickup", 7.5, 4.5, &"tipper")
	await _ticks(5)
	for c: Car in [cage, beam, tow, saw, tip]:
		c.input.fire = true
	await _ticks(14)
	slam.input.fire = true
	await _ticks(20)
