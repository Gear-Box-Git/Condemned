extends Node
## Finds hitches: plays a bot match in which everything goes off, and lists the frames that
## cost too much and the ones that had to build a shader pipeline, with what happened then.
## Options after "--": --map=ID, --over=MS (frames worth listing), --seconds=N,
## --mode=job to play its solo job, --mirror to try a look-back mirror instead.
## Run with tools/stutter.sh.

const KINDS := {
	"mesh": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH,
	"surface": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE,
	"draw": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW,
	"special": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION,
	"canvas": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS,
}

const GIVE_UP_SECONDS := 90

var args := {"map": "old_town", "over": "8", "seconds": "30"}
var scene: Node
var runner: MatchRunner
var _started := false
var _clock := 0.0
var _last := 0
var _happened: Array[String] = []
var _built := {}
var _all := PackedFloat32Array()
var _slow := 0
var _late := {}
var _todo: Array = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var config := GameConfig.new()
	config.map_id = args.map
	config.mode = args.get("mode", "party")
	config.devices[0] = 0 if args.has("mirror") else GameConfig.DEVICE_BOT
	Flow.config = config
	# Small shadows keep a run without a GPU short. The same pipelines are needed at any size.
	RenderingServer.directional_shadow_atlas_set_size(256, true)
	for s in Bus.get_signal_list():
		var id: String = s.name
		var note := func() -> void: _happened.append(id)
		if s.args.size() > 0:
			note = note.unbind(s.args.size())
		Bus.connect(id, note)
	var from := Time.get_ticks_usec()
	scene = load("res://src/match/match_scene.tscn").instantiate()
	add_child(scene)
	runner = scene.runner
	print("built %s in %d ms" % [args.map, (Time.get_ticks_usec() - from) / 1000])
	if args.has("mirror"):
		_todo = [[2.0, _look_back]]
	if config.mode != &"party" or args.has("mirror"):
		return
	# One of everything, spread out so that each cost shows by itself.
	_todo = [[4.0, _fall.bind(0)], [9.0, _fall.bind(1)], [14.0, _fall.bind(2)]]
	for i in runner.map.small_drops.size():
		_todo.append([5.0 + i, runner.map.small_drops[i].drop])
	for i in Weapon.ids().size():
		_todo.append([3.6 + i * 1.3, _arm.bind(i)])
		_todo.append([4.0 + i * 1.3, _fire.bind(i)])
	for z in 4:
		_todo.append([12.0 + z * 0.4, _wreck_zone.bind(z)])


## What holding "look back" does.
func _look_back() -> void:
	_happened.append("MIRROR")
	var mirrors: LookBack = scene.find_children("*", "LookBack", false, false)[0]
	mirrors._mirror(0).view.render_target_update_mode = SubViewport.UPDATE_ALWAYS


func _fall(i: int) -> void:
	_happened.append("DROP %s" % "ABC"[i])
	runner.rules.charges[i] = MatchRules.CHARGES_TO_FALL
	runner.map.pieces[i].set_charges(1, true)
	runner.map.pieces[i].set_charges(2, true)
	runner.map.pieces[i].set_charges(3, true)


func _arm(i: int) -> void:
	_happened.append("ARM %s" % Weapon.ids()[i])
	runner.cars[i % 4].weapon = Weapon.create(Weapon.ids()[i], runner.cars[i % 4], runner.world)


func _fire(i: int) -> void:
	var w := runner.cars[i % 4].weapon
	if w:
		w.tick(0.0, false)
		w.tick(0.02, true)


func _wreck_zone(z: int) -> void:
	_happened.append("DAMAGE %d" % z)
	var car := runner.cars[z]
	var side: Vector3 = [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT][z]
	for i in 3:
		car.take_hit(car.to_global(side * 1.5 + Vector3.UP * 0.6), -(car.global_basis * side), 0.6, -1)


func _process(dt: float) -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - _last) / 1000.0
	_last = now
	var built := {}
	for kind: String in KINDS:
		var n := RenderingServer.get_rendering_info(KINDS[kind])
		if n > _built.get(kind, 0):
			built[kind] = n - _built.get(kind, 0)
		_built[kind] = n
	if not _started:
		if runner.phase == MatchRunner.Phase.IDLE:
			_happened.clear()
			if now > GIVE_UP_SECONDS * 1000000:
				printerr("the race never started")
				get_tree().quit(1)
			return
		_started = true
		print("pipelines before the start: ", _built)
	else:
		_all.append(ms)
		for kind: String in built:
			_late[kind] = _late.get(kind, 0) + built[kind]
		if ms > float(args.over) or built.has("draw") or built.has("mesh") or built.has("surface"):
			_slow += 1
			print("%6.2f s %7.1f ms  %s  %s" % [_clock, ms, built if built else "", ", ".join(_happened)])
	_happened.clear()
	_clock += dt
	for job: Array in _todo.duplicate():
		if _clock >= job[0]:
			_todo.erase(job)
			job[1].call()
	if _clock > float(args.seconds):
		_all.sort()
		var n := _all.size()
		print("%s: middle %.1f ms, 99%% %.1f, worst %.1f; %d frames listed; pipelines built late: %s" % [
			args.map, _all[n / 2], _all[n * 99 / 100], _all[n - 1], _slow, _late])
		get_tree().quit()
