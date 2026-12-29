extends Node
## Saves screenshots while bots race. --shots=DIR --at=4,8,12 (race seconds since start)
## --view=x,y,z,tx,ty,tz for a fixed camera, --fall=I to drop piece I at --fallat.

const WARM_UP := 0.35

var args := {}
var runner: MatchRunner
var _t := 0.0
var _times: Array = []
var _busy := false
var _dropped := false
var _cam: Camera3D


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(args.shots)
	for t: String in String(args.get("at", "6")).split(","):
		_times.append(float(t))
	if args.has("view"):
		var v: PackedFloat64Array = String(args.view).split_floats(",")
		_cam = Camera3D.new()
		_cam.fov = float(args.get("fov", "42"))
		_cam.far = 800.0
		_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(_cam)
		_cam.look_at_from_position(Vector3(v[0], v[1], v[2]), Vector3(v[3], v[4], v[5]))
		_cam.make_current()


func _process(dt: float) -> void:
	_t += dt
	# Only draw the last moments before a shot: enough for particles, far less work.
	# Skipping the 3D view works under Vulkan, where render_loop_enabled = false does not.
	get_viewport().disable_3d = not (_busy or _times.is_empty() or _t > _times[0] - WARM_UP)
	if args.has("fall") and not _dropped and _t >= float(args.get("fallat", "1")):
		_dropped = true
		var i := int(args.fall)
		runner.rules.charges[i] = 3
		runner.map.pieces[i].set_charges(3, true)
	if _times.is_empty():
		get_tree().quit()
	elif _t >= _times[0] and not _busy:
		_busy = true
		var at: float = _times.pop_front()
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var file := "%s/%s_%05.1f.png" % [args.shots, args.get("name", "shot"), at]
		img.save_png(file)
		print("saved ", file)
		_busy = false
