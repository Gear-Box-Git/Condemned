class_name WarmUp
extends Node3D
## Shows everything a match can throw up, once, while the loading card still covers the
## screen: every effect, weapon, wreck and flame. The first time anything is drawn the
## graphics driver has to build it, which stops the game for a moment. Better here than in
## the middle of a race.

## Drawn frames needed: one to build, one for particles to have something to show, one spare.
const FRAMES := 3
const ALWAYS_DRAWN := 16000.0

## The materials of the effects shown. Effects make new ones each time, and the renderer drops
## what it built for a kind of material when the last of that kind goes.
static var _kept: Array[Material] = []

var runner: MatchRunner
var mirrors: LookBack

## [node, its cull margin], [node], and [particles] to put back afterwards.
var _margins: Array[Array] = []
var _hidden: Array[Node3D] = []
var _idle: Array[GPUParticles3D] = []


## Call with the match set up and not yet started. Everything is as it was once this
## returns; then free it at once, so that no patch is on the road when the race starts.
func run() -> void:
	Sfx.prepare(runner.map)
	for car in runner.cars:
		# Not placed on the grid yet, so hold them where they are.
		car.freeze = true
	global_transform = runner.map.road_transform(runner.map.start_s, 0.0, 0.0)
	_effects()
	_keep_all()
	_weapons()
	runner.line.start(0.0)
	if mirrors:
		mirrors.warm_up()
	for root: Node in [runner.map, runner.line, self] + runner.cars:
		_reveal(root)
	for i in FRAMES:
		await get_tree().process_frame
		# Without a screen there is nothing to wait for but the frame itself.
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
	_put_back()


func _effects() -> void:
	var at := global_position + Vector3.UP
	Fx.explosion(self, at, 1.0)
	Fx.flash(self, at, 0.5)
	Fx.crumbs(self, at, Vector3.UP, 4, 0.08)
	Fx.splash(self, at, CementPatch.DROP, 8)
	Fx.scorch(self, global_position, 1.0)
	Tracer.spawn(self, at, at + Vector3.FORWARD, false)
	Chips.spawn(self, at, Vector3.UP, 0.3)
	RoadDent.blast(self, at)
	CementPatch.pour(self, at, Vector3.FORWARD)
	for look in CameraRocket.looks():
		add_child(look)
	for shape: Mesh in [TowLine.cable_shape(), ThumperSlam.ring_shape()]:
		var m := MeshInstance3D.new()
		m.mesh = shape
		add_child(m)
	var marker := LandingMarker.new()
	var here := Vector2(at.x, at.z)
	marker.outline = PackedVector2Array([here, here + Vector2(2, 0), here + Vector2(0, 2)])
	add_child(marker)


func _weapons() -> void:
	for id in Weapon.ids():
		Weapon.script_of(id)
	for id in WeaponArt.ids():
		add_child(WeaponArt.part(id))


func _reveal(node: Node) -> void:
	if node is Node3D and not node.visible:
		_hidden.append(node)
		node.visible = true
	if node is GeometryInstance3D:
		_margins.append([node, node.extra_cull_margin])
		node.extra_cull_margin = ALWAYS_DRAWN
	if node is GPUParticles3D:
		if not node.emitting:
			_idle.append(node)
			node.emitting = true
	for child in node.get_children():
		_reveal(child)


func _keep_all() -> void:
	_kept.clear()
	for p: GPUParticles3D in find_children("*", "GPUParticles3D", true, false):
		_keep(p.process_material)
		_keep_mesh(p.draw_pass_1)
	for m: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		_keep(m.material_override)
		_keep_mesh(m.mesh)


func _keep_mesh(mesh: Mesh) -> void:
	if mesh:
		for i in mesh.get_surface_count():
			_keep(mesh.surface_get_material(i))


func _keep(material: Material) -> void:
	if material:
		_kept.append(material)


func _put_back() -> void:
	for m in _margins:
		if is_instance_valid(m[0]):
			m[0].extra_cull_margin = m[1]
	for p in _idle:
		if is_instance_valid(p):
			p.emitting = false
	for n in _hidden:
		if is_instance_valid(n):
			n.visible = false
	runner.line.active = false
	for car in runner.cars:
		car.freeze = false
