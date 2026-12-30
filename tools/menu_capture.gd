extends Node
## Pictures of the menus. Usage: tools/menu_capture.sh DIR name=press,press,... ...
## Each name starts from the title and plays its presses on keyboard 1; "p2:accept" uses the
## other keyboard. Without names it makes the usual set. "match=" does the HUD prompts, pause,
## lost controller and results instead.
##
## Drawing is off between pictures: this needs a fixed frame rate and no GPU particles.

const USUAL := {
	"title": "", "modes": "accept", "players": "accept,top,accept,p2:accept,p2:right,accept",
	"maps": "accept,top,accept,accept,accept", "job": "accept,top,down,down,accept,accept",
	"practice": "accept,top,down,down,down,accept,accept,accept,up",
	"settings": "accept,top,down,down,down,down,down,down,accept,down,down,down",
	"controls": "accept,top,down,down,down,down,down,down,accept,up,accept,down", "credits": "accept,top,up,up,accept"
}


func _ready() -> void:
	Saves.path = "user://menu_capture.json"
	var args := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(args[0])
	var jobs := {}
	for a in args.slice(1):
		var kv := a.split("=")
		jobs[kv[0]] = kv[1] if kv.size() > 1 else USUAL[kv[0]]
	if jobs.is_empty():
		jobs = USUAL
	if jobs.has("match"):
		await _match_pages(args[0])
		_done()
		return
	var menus := Menus.new()
	add_child(menus)
	for title: String in jobs:
		RenderingServer.render_loop_enabled = false
		menus.host.clear()
		menus.seats.device.fill(GameConfig.DEVICE_BOT)
		menus.host.push(TitleScreen.new())
		await get_tree().process_frame
		for press: String in String(jobs[title]).split(",", false):
			if press == "friends":
				_friends()
			elif press == "top":
				menus.host.top().list.select(0)
			elif press.begins_with("p2:"):
				menus.host.input.pressed.emit(StringName(press.substr(3)), HumanDriver.DEVICE_KEYBOARD_2)
			else:
				menus.host.input.pressed.emit(StringName(press), HumanDriver.DEVICE_KEYBOARD)
			await get_tree().process_frame
		menus.stage.look_from(menus.host.top().view, true)
		RenderingServer.render_loop_enabled = true
		for i in 4:
			await RenderingServer.frame_post_draw
		var file := "%s/%s.png" % [args[0], title]
		get_viewport().get_texture().get_image().save_png(file)
		print("saved ", file)
	_done()


## Two made-up people in the lobby, and a made-up game on the network.
func _friends() -> void:
	Net.finder.games[7] = {
		"id": 7, "version": Net.VERSION, "build": Net.build_mark(), "name": "Robin", "ip": "10.0.0.7", "port": 27860,
		"people": 2, "seats": 4, "map": "whiteout", "status": "lobby", "seen": INF
	}
	Net.finder.changed.emit()
	if Net.hosting():
		Net.names.merge({2: "Robin", 3: "Alex and Jo"})
		Net.seats.join(Net.remote(2, 0))
		Net.seats.join(Net.remote(3, -1))
		Net.seats.ready[1] = true
		Net.lobby_changed.emit()


## A normal quit can hang for minutes with software Vulkan. Everything is saved by now.
func _done() -> void:
	OS.kill(OS.get_process_id())


func _shoot(file: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 4:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(file)
	RenderingServer.render_loop_enabled = false
	print("saved ", file)


func _match_pages(dir: String) -> void:
	RenderingServer.render_loop_enabled = false
	var bot := GameConfig.DEVICE_BOT
	var c := GameConfig.new()
	c.mode = Modes.CUP
	c.devices = [HumanDriver.DEVICE_KEYBOARD, 0, bot, bot] as Array[int]
	Flow.cup = Cup.new([&"old_town", &"old_town", &"old_town", &"old_town"] as Array[StringName], c)
	Flow.config = Flow.cup.next_config()
	var scene: Node = (load(Flow.MATCH) as PackedScene).instantiate()
	add_child(scene)
	var runner: MatchRunner = scene.runner
	while runner.phase != MatchRunner.Phase.RACING or runner.clock < 3.0:
		await get_tree().physics_frame
	runner.rules.knock_out({0: 0.0})
	runner._take_out(runner.cars[0], &"wrecked")
	runner._open_choice(0)
	runner.rules.knock_out({1: 0.0})
	runner._take_out(runner.cars[1], &"line")
	runner._open_choice(1)
	for i in 20:
		await get_tree().physics_frame
	await _shoot(dir + "/hud.png")
	var pause: PauseMenu = scene.get_node("PauseMenu")
	pause.open(PauseScreen.new())
	await _shoot(dir + "/pause.png")
	pause._on_pad(0, false)
	await _shoot(dir + "/lost.png")
	pause.lost.clear()
	pause.resume()
	runner.finished.emit({
		"mode": Modes.CUP, "map_id": &"old_town", "winner": 1, "points": PackedInt32Array([5, 9, 7, 3]),
		"seats": [0, 1, 2, 3]
	})
	while not pause.host.top() is ResultsScreen:
		await get_tree().process_frame
	await _shoot(dir + "/results.png")
