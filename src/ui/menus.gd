class_name Menus
extends Node
## The main menus: a stage in 3D and a stack of pages over it. `draft` is the match being
## put together; Flow.play() starts it.

var stage: MenuStage
var host := MenuHost.new()
var draft := GameConfig.new()
var seats := Seats.new()


func _ready() -> void:
	if _wants_match():
		Flow.play(null)
		return
	stage = MenuStage.new()
	add_child(stage)
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(host)
	host.shown.connect(_on_shown)
	host.emptied.connect(func() -> void: host.push(TitleScreen.new()))
	Saves.changed.connect(show_cars)
	_restore()
	Sfx.set_music_intensity(0.3)
	Sfx.play_music()
	_open(Flow.screen)


## Command lines that ask for a match, such as tools/capture.sh, skip the menus.
static func _wants_match() -> bool:
	for a in OS.get_cmdline_user_args():
		if a.trim_prefix("--").split("=")[0] in ["bots", "map", "mask", "shots"]:
			return true
	return false


func _restore() -> void:
	if Flow.config:
		draft = Flow.config.copy()
		draft.start_mask = 0
	else:
		draft.devices.fill(GameConfig.DEVICE_BOT)
		var saved: Dictionary = Saves.data["setup"]
		draft.bot_skill = clampi(int(saved.get("bot_skill", 1)), 0, 2)
		draft.points_target = int(saved.get("points", 8))
		if not draft.points_target in Modes.POINT_TARGETS:
			draft.points_target = 8
		var map_id := StringName(str(saved.get("map", "old_town")))
		draft.map_id = MapInfo.playable(map_id if map_id in GameMap.IDS else &"old_town")
		var car := StringName(str(saved.get("car", "muscle")))
		draft.cars[0] = car if car in CarSpec.ids() else &"muscle"
	if Net.active():
		seats = Net.seats
		if Net.hosting():
			seats.load_from(draft)
	else:
		seats.load_from(draft)
	show_cars()


func remember() -> void:
	Saves.data["setup"] = {
		"bot_skill": draft.bot_skill, "points": draft.points_target,
		"map": String(draft.map_id), "car": String(seats.car[0])
	}
	Saves.save_file()


func _open(name: StringName) -> void:
	host.push(TitleScreen.new(), name != &"title")
	if name == &"title":
		return
	host.push(ModeScreen.new(), name != &"modes")
	if name in [&"online", &"lobby", &"lobby_maps"]:
		host.push(OnlineScreen.new(), name != &"online")
		# The session may have ended while this was loading.
		if name != &"online" and Net.active():
			host.push(LobbyScreen.new(), name == &"lobby_maps")
			if name == &"lobby_maps":
				host.push(MapScreen.new())
		elif name != &"online":
			host.top().rebuild()
			host.top().show()
		return
	if name == &"maps":
		host.push(PlayersScreen.new(), true)
		host.push(MapScreen.new())


func show_cars() -> void:
	for p in 4:
		stage.set_car(p, seats.car[p], seats.look[p])


func _on_shown(screen: MenuScreen) -> void:
	stage.look_from(screen.view)


## The page before this one is chosen by mode: job and tutorial seat one person.
func pick_mode(mode: StringName) -> void:
	draft.mode = mode
	seats.limit = 1 if mode in [&"job", &"tutorial"] else 4
	for p in range(seats.limit, 4):
		seats.device[p] = GameConfig.DEVICE_BOT
	seats.ready.fill(false)
	if seats.people() == 0:
		seats.join(host.input.last_device)
	seats.deal_bot_cars(_dice())
	show_cars()
	host.push(PlayersScreen.new())


## Host or join done: the lobby's seats become ours.
func enter_lobby() -> void:
	seats = Net.seats
	draft.mode = &"party"
	show_cars()
	host.push(LobbyScreen.new())


## The session is over: back to people at this computer only.
func leave_lobby() -> void:
	seats = Seats.new()
	seats.load_from(draft)
	for p in 4:
		if seats.device[p] <= Net.REMOTE:
			seats.device[p] = GameConfig.DEVICE_BOT
	show_cars()


func seats_done() -> void:
	seats.write_to(draft)
	if Net.hosting():
		Net.set_status("map")
	if draft.mode == &"tutorial":
		draft.map_id = Modes.TUTORIAL_MAP
		launch()
	else:
		host.push(MapScreen.new())


func launch(cup_maps: Array[StringName] = []) -> void:
	remember()
	draft.match_seed = _dice().randi() % 100000 + 1
	Flow.cup = null
	if draft.mode == &"cup":
		Flow.cup = Cup.new(cup_maps, draft)
		Flow.play(Flow.cup.next_config())
		return
	Flow.play(draft.copy())


func _dice() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return rng
