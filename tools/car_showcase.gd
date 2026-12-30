extends Node3D
## Renders cars for looking at. Usage: tools/car_showcase.sh DIR CAR:COLOUR:VIEW[:STATE] ...
## COLOUR red blue yellow green. VIEW game rear front side top close. STATE fresh worn hurt
## burning wreck braking open.
## Set LIGHT=plain for the grey-box maps' weak high sun, DRIVE=1 to move at 25 m/s (smoke trails).
## Set LOOK=stripes,brass to try a paint and an armour from Looks.
## "all" as CAR lines up the first three cars, "new" the other three; "four" shows all colours.

const COLOURS := {
	"red": Color("e8261c"), "blue": Color("1f66ff"), "yellow": Color("ffc414"), "green": Color("1fae62")
}
## Camera place and target, for a car at the origin facing -z.
const VIEWS := {
	"game": [Vector3(5.5, 11.0, 14.5), Vector3(0, 0.5, 0), 22.0],
	"rear": [Vector3(3.6, 2.9, 5.2), Vector3(0, 0.75, 0.1), 32.0],
	"front": [Vector3(-3.4, 1.9, -5.4), Vector3(0, 0.72, -0.1), 30.0],
	"side": [Vector3(9.0, 1.6, 0.3), Vector3(0, 0.85, 0), 21.0],
	"top": [Vector3(0.01, 8.5, 3.0), Vector3(0, 0.5, 0), 38.0],
	"close": [Vector3(2.1, 1.7, -3.2), Vector3(0.2, 0.75, -1.2), 45.0],
	"behind": [Vector3(0, 2.6, 6.0), Vector3(0, 0.8, 0), 38.0],
	"engine": [Vector3(1.6, 2.6, -3.6), Vector3(0, 0.75, -1.2), 34.0],
	"far": [Vector3(3, 17.0, 26.0), Vector3(0, 0.6, 0), 24.0],
	"distant": [Vector3(8, 45.0, 78.0), Vector3(0, 0.6, 0), 8.0],
	"line": [Vector3(0, 6.5, 13.5), Vector3(0, 0.6, 0), 34.0],
	"lowfront": [Vector3(-2.2, 1.0, -4.6), Vector3(0, 0.7, -1.0), 42.0],
}

var _cam := Camera3D.new()
var _models: Array[CarModel] = []


func _ready() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 118, 0)
	sun.light_color = Color(1.0, 0.9, 0.76)
	sun.light_energy = 2.0
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	if OS.get_environment("LIGHT") == "plain":
		sun.rotation_degrees = Vector3(-48, 40, 0)
		sun.light_color = Color.WHITE
		sun.light_energy = 1.0
	add_child(sun)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_horizon_color = Color(0.78, 0.74, 0.68)
	sky.sky_top_color = Color(0.36, 0.48, 0.66)
	sky.ground_horizon_color = Color(0.6, 0.55, 0.48)
	sky.ground_bottom_color = Color(0.26, 0.23, 0.2)
	e.sky = Sky.new()
	e.sky.sky_material = sky
	e.background_mode = Environment.BG_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.ssao_enabled = true
	env.environment = e
	add_child(env)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(120, 120)
	ground.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.23, 0.22, 0.21)
	mat.roughness = 0.93
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3.ONE * 0.35
	ground.material_override = mat
	add_child(ground)
	add_child(_cam)
	_cam.make_current()
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var dir := args[0]
	DirAccess.make_dir_recursive_absolute(dir)
	for job in args.slice(1):
		var j := job.split(":")
		await _shoot(j[0], j[1], j[2], j[3] if j.size() > 3 else "fresh", "%s/%s.png" % [dir, job.replace(":", "_")])
	get_tree().quit()


func _shoot(car: String, colour: String, view: String, state: String, file: String) -> void:
	for m in _models:
		m.free()
	_models.clear()
	var ids: Array = [car]
	var colours: Array = [colour]
	if car == "all":
		ids = ["buggy", "muscle", "pickup"]
		colours = [colour, colour, colour]
	elif car == "new":
		ids = ["hatch", "van", "rod"]
		colours = ["blue", "green", "yellow"]
	elif car == "four":
		ids = [colour, colour, colour, colour]
		colours = COLOURS.keys()
	elif car == "grid":
		ids = ["muscle", "pickup", "buggy", "muscle"]
		colours = COLOURS.keys()
	for i in ids.size():
		var m := CarVisual.create(CarSpec.get_spec(ids[i]), COLOURS[colours[i]]) as CarModel
		add_child(m)
		m.position.x = (i - (ids.size() - 1) * 0.5) * 3.1
		var look := OS.get_environment("LOOK").split(",")
		if look.size() == 2:
			Looks.apply(m, {"paint": look[0], "armour": look[1]})
		_apply(m, state)
		_models.append(m)
	var v: Array = VIEWS[view]
	_cam.fov = v[2]
	_cam.look_at_from_position(v[0], v[1])
	var speed := 25.0 if OS.get_environment("DRIVE") == "1" else 0.0
	for i in 30 if state in ["burning", "wreck", "hurt"] else 3:
		_cam.position.z -= speed / 24.0
		for m in _models:
			m.position.z -= speed / 24.0
			m.pose(0.0 if view == "game" else 0.32, i * 0.4, PackedFloat32Array([0, 0, 0, 0]), Vector2.ZERO)
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(file)
	print("saved ", file)


func _apply(m: CarModel, state: String) -> void:
	var h := m.spec.half
	var y := m.spec.box_height
	match state:
		"braking":
			m.set_brake_lights(true)
		"worn":
			m.dent(Vector3(h.x, y, 0.6), Vector3.LEFT, 0.5)
			m.dent(Vector3(-0.4, y, h.z), Vector3.FORWARD, 0.4)
			m.set_damage(PackedFloat32Array([0.2, 0.25, 0.1, 0.25]), 0.3)
		"hurt":
			m.dent(Vector3(h.x, y, 0.7), Vector3.LEFT, 0.9)
			m.dent(Vector3(h.x, y + 0.1, -1.3), Vector3(-1, -0.2, 0.3), 0.7)
			m.dent(Vector3(0.5, y, h.z), Vector3.FORWARD, 0.9)
			m.dent(Vector3(-0.3, y, -h.z), Vector3.BACK, 0.8)
			m.dent(Vector3(-0.3, y + 0.8, 0.2), Vector3.DOWN, 0.6)
			m.set_damage(PackedFloat32Array([0.34, 0.3, 0.2, 0.5]), 0.55)
			_drop(m, CarDamage.Zone.RIGHT)
		"burning", "wreck":
			_apply(m, "hurt")
			m.set_damage(PackedFloat32Array([0.9, 0.5, 0.35, 0.6]), 0.85)
			_drop(m, CarDamage.Zone.FRONT)
			if state == "wreck":
				_drop(m, CarDamage.Zone.REAR)
				m.set_wreck(true)
		"open":
			for z in 4:
				_drop(m, z)


func _drop(m: CarModel, zone: int) -> void:
	var loose := m.detach_panel(zone)
	loose.position += [Vector3(0.6, 0.0, -2.2), Vector3(-0.6, 0.0, 2.0), Vector3(-1.4, 0, 0), Vector3(1.4, 0, 0)][zone]
	loose.position.y = 0.12
	m.add_child(loose)
