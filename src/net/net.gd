# gdlint: disable=max-public-methods
extends Node
## One networked session: who hosts, who joined, the shared lobby, and the messages of a
## match. One computer hosts and decides everything; up to three others join it. Each
## computer may seat several people. Autoload `Net`. Nothing here runs until somebody hosts
## or joins.

## Seats, names, map or status are new.
signal lobby_changed
## A guest: we are in. The lobby follows.
signal joined
## The session is over for us. `why` is a sentence to show, or empty when we left ourselves.
signal closed(why: String)
## Something to tell people during a match, such as who left.
signal notice(text: String)
## Someone paused or resumed. `who` is their name.
signal paused(on: bool, who: String)
## Match traffic, for HostLink and GuestRunner.
signal events_came(tick: int, events: Array)
signal snapshot_came(data: PackedByteArray)
signal input_came(from: int, data: PackedByteArray)
## A person's computer is gone.
signal person_gone(id: int)

enum Role { NONE, HOST, GUEST }

## Raise it whenever messages change shape. Different numbers cannot play together.
const VERSION := 1
const FIRST_PORT := 27860
const PORT_TRIES := 10
const GUESTS := 3
const HOST_ID := 1
const JOIN_SECONDS := 10.0
const TRY_SECONDS := 2.5
const LOAD_SECONDS := 60.0
## Milliseconds without an answer before a computer counts as gone. Loading a map can keep
## a slow one busy for a while.
const PATIENCE_MATCH := 7000
const PATIENCE_LOAD := 60000
const MOST_BYTES := 60000
const MOST_FROM_GUEST := 4000
const CHANNELS := 2
const RELIABLE := 0
const QUICK := 1

## Devices of people on other computers, as seen in GameConfig.devices: far below any own one.
const REMOTE := -1000


## A computer in the session, as the host sees it.
class Person:
	extends RefCounted
	var id := 0
	var name := ""
	var peer: ENetPacketPeer
	var welcome := false
	var in_match := false
	var loaded := false
	var since := 0.0


var role := Role.NONE
var me := 0
## Host: id -> Person, guests only.
var people := {}
## id -> name, everyone, host included.
var names := {}
## Shared with the menus while a session is on.
var seats := Seats.new()
## "lobby", "map" while the host picks one, "match" while racing.
var status := "lobby"
var map_id: StringName = &"old_town"
var port := 0
var finder := LanFinder.new()
## Set while hosting for the internet, or while looking for a host there.
var room: Room
var match_id := 0
## People we are waiting for before a match can start, for the notice on screen.
var waiting_for := ""
## Tests make the line worse: seconds of delay, extra random delay, share of quick packets lost.
var lag := 0.0
var jitter := 0.0
var loss := 0.0

var _link: ENetConnection
var _to_host: ENetPacketPeer
## Addresses still to try, the port to do it from, and when to give up on the present one.
var _tries: Array = []
var _from_port := 0
var _next_try := 0.0
var _clock := 0.0
var _join_by := 0.0
var _game_id := 0
var _go := false
var _build := ""
var _late: Array[Array] = []
var _late_until := 0.0
var _secret := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = -100
	finder.advert = advert
	add_child(finder)
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		if kv.size() == 2 and kv[0] in ["net-lag", "net-jitter", "net-loss"]:
			set(kv[0].trim_prefix("net-"), float(kv[1]) * 0.001 if kv[0] != "net-loss" else float(kv[1]) * 0.01)


func active() -> bool:
	return role != Role.NONE


func hosting() -> bool:
	return role == Role.HOST


func is_guest() -> bool:
	return role == Role.GUEST


static func my_name() -> String:
	var kept := Wire.clean(str(Saves.progress("net_name", "")))
	return kept if kept != "" else "Player"


## Names every rule and every map in this copy. Falls are worked out on each computer, so
## copies that differ must not meet.
func build_mark() -> String:
	if _build == "":
		var marks := PackedStringArray()
		for folder: String in ["res://src", "res://maps"]:
			_mark(folder, marks)
		_build = "\n".join(marks).md5_text().left(12)
	return _build


func _mark(folder: String, into: PackedStringArray) -> void:
	var files := Array(DirAccess.get_files_at(folder))
	files.sort()
	for file: String in files:
		if file.get_extension() in ["gd", "gdc"]:
			into.append(file.get_basename() + FileAccess.get_md5(folder.path_join(file)))
	var below := Array(DirAccess.get_directories_at(folder))
	below.sort()
	for d: String in below:
		_mark(folder.path_join(d), into)


# Remote devices


static func remote(id: int, device: int) -> int:
	return REMOTE - id * 100 - (device + 2)


static func owner_of(device: int) -> int:
	return (REMOTE - device) / 100 if device <= REMOTE else 0


static func device_of(device: int) -> int:
	return (REMOTE - device) % 100 - 2


## Who sits here, for menus and results: "Sam", or the device for people at this computer.
func seat_name(device: int) -> String:
	return names.get(owner_of(device), "Player") if device <= REMOTE else KeyNames.device_name(device)


# Hosting and joining


## Host for this network, and with `online` for anyone who has the room code.
func host_game(online := false) -> bool:
	leave()
	var asked: Room = null
	if online:
		asked = Room.new()
		add_child(asked)
		room = asked
		var ok: bool = await asked.prepare(FIRST_PORT + randi() % 1000 + PORT_TRIES)
		if room != asked:
			return false
		if not ok:
			_end_room()
			return false
	_link = ENetConnection.new()
	if online and _link.create_host_bound("*", room.port, GUESTS + 2, CHANNELS) == OK:
		port = room.port
	for i in PORT_TRIES:
		if port > 0:
			break
		if _link.create_host_bound("*", FIRST_PORT + i, GUESTS + 2, CHANNELS) == OK:
			port = FIRST_PORT + i
			break
	if port == 0:
		_link = null
		_end_room()
		return false
	role = Role.HOST
	me = HOST_ID
	names = {HOST_ID: my_name()}
	seats = Seats.new()
	status = "lobby"
	_game_id = randi() << 20 ^ randi()
	finder.listen()
	if online:
		room.open_room()
	return true


## Join a game anywhere by its room code.
func join_code(code: String) -> void:
	leave()
	room = Room.new()
	room.failed.connect(func(why: String) -> void:
		_end_room()
		closed.emit(why))
	room.answered.connect(_on_answered)
	add_child(room)
	room.enter(code)


func _on_answered(addresses: Array, secret: String) -> void:
	var from := room.port
	_end_room()
	# From the same port that the host now expects us on.
	if addresses.is_empty() or not join(addresses, secret, from):
		closed.emit("Could not reach that game.")


func _end_room() -> void:
	if room:
		room.queue_free()
	room = null


## A packet that is no message, only there to open routers.
func send_raw(ip: String, to_port: int, data: PackedByteArray) -> void:
	if _link:
		_link.socket_send(ip, to_port, data)


## Try these addresses, [ip, port] each, one after the other until one answers.
func join(addresses: Array, secret := "", from_port := 0) -> bool:
	leave()
	_tries = addresses.duplicate()
	_from_port = from_port
	if not _try_next():
		return false
	role = Role.GUEST
	me = 0
	names = {}
	seats = Seats.new()
	status = "lobby"
	_secret = secret
	_join_by = _clock + maxf(JOIN_SECONDS, TRY_SECONDS * addresses.size())
	return true


## A link can only ever reach out once, so every try gets a new one.
func _try_next() -> bool:
	while not _tries.is_empty():
		var a: Array = _tries.pop_front()
		if _link:
			_link.destroy()
		_link = ENetConnection.new()
		var made := (
			_link.create_host_bound("*", _from_port, 1, CHANNELS) if _from_port
			else _link.create_host(1, CHANNELS)
		)
		if made == OK and _link.connect_to_host(a[0], a[1], CHANNELS):
			_next_try = _clock + TRY_SECONDS
			return true
	return false


## Leave quietly. The others are told.
func leave() -> void:
	_close("")


func _close(why: String) -> void:
	var was := role
	_hang_up()
	if was != Role.NONE:
		closed.emit(why)


func _hang_up() -> void:
	_end_room()
	if _link:
		for p: ENetPacketPeer in _link.get_peers():
			if p.is_active():
				p.peer_disconnect_now()
		_link.flush()
		_link.destroy()
	_link = null
	_to_host = null
	_tries.clear()
	_late.clear()
	people.clear()
	role = Role.NONE
	me = 0
	port = 0
	waiting_for = ""
	finder.hush()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_EXIT_TREE:
		_hang_up()


## What a computer looking for games is told.
func advert() -> Array:
	return [
		_game_id, VERSION, build_mark(), my_name(), port, seats.people(),
		seats.device.size(), String(map_id), status if people.size() < GUESTS else "full"
	]


# Sending


## To every guest, or as a guest to the host.
func tell_all(message: Array) -> void:
	if is_guest():
		if _to_host:
			_send(_to_host, message)
		return
	for p: Person in people.values():
		if p.welcome:
			_send(p.peer, message)


func _send(peer: ENetPacketPeer, message: Array) -> void:
	peer.send(RELIABLE, var_to_bytes(message), ENetPacketPeer.FLAG_RELIABLE)


func send_events(tick: int, events: Array) -> void:
	for p: Person in people.values():
		if p.loaded:
			_send(p.peer, ["ev", match_id, tick, events])


func send_quick(id: int, data: PackedByteArray) -> void:
	if not active():
		return
	var peer: ENetPacketPeer = _to_host if is_guest() else people[id].peer
	if peer and peer.get_state() == ENetPacketPeer.STATE_CONNECTED:
		peer.send(QUICK, data, 0)


## Do not wait for the next frame to put packets on the wire.
func flush() -> void:
	if _link:
		_link.flush()


## Seconds there and back.
func round_trip() -> float:
	if _to_host == null:
		return 0.0
	return _to_host.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME) * 0.001 + lag * 2.0


# Receiving


func _process(dt: float) -> void:
	_clock += dt
	_poll()
	if is_guest() and _to_host == null and not _tries.is_empty() and _clock > _next_try:
		_try_next()
	if is_guest() and me == 0 and _clock > _join_by:
		_close(
			"Found the game, but its network or yours does not allow direct connections. Try another connection."
			if _secret != "" else "No answer from that game. Its host may have closed it, or a firewall is in the way."
		)


func _physics_process(_dt: float) -> void:
	_poll()


func _poll() -> void:
	while _link:
		var e := _link.service(0)
		var peer: ENetPacketPeer = e[1]
		match e[0]:
			ENetConnection.EVENT_CONNECT:
				_on_connect(peer)
			ENetConnection.EVENT_DISCONNECT:
				_on_gone(peer)
			ENetConnection.EVENT_RECEIVE:
				_on_packet(peer, peer.get_packet(), e[3])
			_:
				break
	while not _late.is_empty() and _late[0][0] <= _now():
		var l: Array = _late.pop_front()
		_read(l[1], l[2], l[3])


static func _now() -> float:
	return Time.get_ticks_usec() * 0.000001


func _on_connect(peer: ENetPacketPeer) -> void:
	peer.set_timeout(0, PATIENCE_LOAD, PATIENCE_LOAD)
	if hosting():
		var p := Person.new()
		p.peer = peer
		p.id = 2
		while people.has(p.id):
			p.id += 1
		p.since = _clock
		peer.set_meta(&"id", p.id)
		people[p.id] = p
		return
	if _to_host:
		peer.peer_disconnect_now()
		return
	_to_host = peer
	_tries.clear()
	_send(peer, ["hello", VERSION, build_mark(), my_name(), _secret])


func _on_gone(peer: ENetPacketPeer) -> void:
	if is_guest():
		if peer == _to_host:
			_close("Lost the connection to the host." if me > 0 else "The host closed the game.")
		elif _to_host == null and not _try_next():
			_close(
				"Could not reach that game. Its network or yours does not allow direct connections."
				if _secret != "" else "Could not reach that game."
			)
		return
	var id: int = peer.get_meta(&"id", 0)
	if people.has(id):
		_drop(id)


## Forget a guest. Bots take over its cars.
func _drop(id: int) -> void:
	var p: Person = people[id]
	people.erase(id)
	if p.peer.is_active():
		p.peer.peer_disconnect_later()
	if not p.welcome:
		return
	names.erase(id)
	for s in 4:
		if owner_of(seats.device[s]) == id:
			seats.device[s] = GameConfig.DEVICE_BOT
			seats.ready[s] = false
	person_gone.emit(id)
	var words := "%s left" % p.name
	notice.emit(words)
	tell_all(["notice", words])
	share_lobby()


func _on_packet(peer: ENetPacketPeer, data: PackedByteArray, channel: int) -> void:
	if lag + jitter + loss <= 0.0:
		_read(peer, data, channel)
		return
	if channel == QUICK and randf() < loss:
		return
	# A made-up bad line. It never swaps packets round: ENet would not either.
	_late_until = maxf(_late_until, _now() + lag + randf() * jitter)
	_late.append([_late_until, peer, data, channel])


func _read(peer: ENetPacketPeer, data: PackedByteArray, channel: int) -> void:
	if hosting():
		var id: int = peer.get_meta(&"id", 0)
		if not people.has(id) or data.size() > MOST_FROM_GUEST:
			return
		var p: Person = people[id]
		if channel == QUICK:
			if p.loaded:
				input_came.emit(id, data)
			return
		var m: Variant = bytes_to_var(data)
		if m is Array and not m.is_empty() and m[0] is String:
			_from_guest(p, m)
		return
	if peer != _to_host or data.size() > MOST_BYTES:
		return
	if channel == QUICK:
		snapshot_came.emit(data)
		return
	var told: Variant = bytes_to_var(data)
	if told is Array and not told.is_empty() and told[0] is String:
		_from_host(told)


func _from_guest(p: Person, m: Array) -> void:
	if not p.welcome:
		if Wire.fits(m, [TYPE_STRING, TYPE_INT, TYPE_STRING, TYPE_STRING, TYPE_STRING]) and m[0] == "hello":
			_greet(p, m)
		return
	match m[0]:
		"join":
			if Wire.fits(m, [TYPE_STRING, TYPE_INT]) and m[1] >= -2 and m[1] < 90 and status == "lobby":
				if seats.seat_of(remote(p.id, m[1])) < 0:
					seats.join(remote(p.id, m[1]))
				share_lobby()
		"stand":
			if Wire.fits(m, [TYPE_STRING, TYPE_INT]) and _owns(p.id, m[1]):
				seats.device[m[1]] = GameConfig.DEVICE_BOT
				seats.ready[m[1]] = false
				share_lobby()
		"set":
			if Wire.fits(m, [TYPE_STRING, TYPE_INT, TYPE_STRING_NAME, TYPE_DICTIONARY, TYPE_BOOL]) and _owns(p.id, m[1]):
				if status == "lobby" and m[2] in CarSpec.ids():
					seats.car[m[1]] = m[2]
					seats.look[m[1]] = _clean_look(m[3])
					seats.ready[m[1]] = m[4]
				share_lobby()
		"loaded":
			p.loaded = Wire.fits(m, [TYPE_STRING, TYPE_INT]) and m[1] == match_id and p.in_match
		"pause":
			if Wire.fits(m, [TYPE_STRING, TYPE_BOOL]) and p.in_match:
				paused.emit(m[1], p.name)
				for other: Person in people.values():
					if other != p and other.welcome:
						_send(other.peer, ["pause", m[1], p.name])


func _owns(id: int, seat: int) -> bool:
	return seat >= 0 and seat < 4 and owner_of(seats.device[seat]) == id


static func _clean_look(look: Dictionary) -> Dictionary:
	var out := {}
	for key: String in ["paint", "armour"]:
		if look.has(key) and Looks.title(StringName(str(look[key]))) != "":
			out[key] = StringName(str(look[key]))
	return out


func _greet(p: Person, m: Array) -> void:
	var no := ""
	if m[1] != VERSION or m[2] != build_mark():
		no = "That game runs a different version of %s. Everyone needs the same one." % Flow.GAME_NAME
	elif people.size() > GUESTS:
		no = "That game is full."
	elif not LanFinder.is_local(p.peer.get_remote_address()) and not _may_enter(m[4]):
		no = "That code is no longer valid."
	if no != "":
		_send(p.peer, ["no", no])
		p.peer.peer_disconnect_later()
		return
	p.name = _free_name(Wire.clean(m[3]))
	p.welcome = true
	names[p.id] = p.name
	_send(p.peer, ["welcome", p.id])
	share_lobby()


## From outside this network only with the word that the room code leads to.
func _may_enter(word: String) -> bool:
	return room != null and room.secret != "" and word == room.secret


func _free_name(wanted: String) -> String:
	if wanted == "":
		wanted = "Player"
	var name := wanted
	var n := 2
	while names.values().has(name):
		name = "%s %d" % [wanted, n]
		n += 1
	return name


func _from_host(m: Array) -> void:
	match m[0]:
		"no":
			if Wire.fits(m, [TYPE_STRING, TYPE_STRING]):
				_close(m[1])
		"welcome":
			if Wire.fits(m, [TYPE_STRING, TYPE_INT]):
				me = m[1]
				joined.emit()
		"lobby":
			if Wire.fits(m, [TYPE_STRING, TYPE_ARRAY, TYPE_DICTIONARY, TYPE_STRING_NAME, TYPE_STRING]):
				_take_lobby(m)
		"play":
			if Wire.fits(m, [TYPE_STRING, TYPE_INT, TYPE_DICTIONARY]):
				_take_match(m[1], m[2])
		"go":
			_go = true
		"unready":
			seats.ready.fill(false)
			lobby_changed.emit()
		"menus":
			_go = false
			seats.ready.fill(false)
			Flow.show_menus(&"lobby")
		"ev":
			if Wire.fits(m, [TYPE_STRING, TYPE_INT, TYPE_INT, TYPE_ARRAY]) and m[1] == match_id:
				events_came.emit(m[2], m[3])
		"notice":
			if Wire.fits(m, [TYPE_STRING, TYPE_STRING]):
				notice.emit(Wire.clean(m[1], 60))
		"pause":
			if Wire.fits(m, [TYPE_STRING, TYPE_BOOL, TYPE_STRING]):
				paused.emit(m[1], Wire.clean(m[2]))


# The lobby


## Host: tell everyone who sits where.
func share_lobby() -> void:
	if not hosting():
		return
	var rows := []
	for s in 4:
		var d := seats.device[s]
		if d > GameConfig.DEVICE_EMPTY:
			d = remote(HOST_ID, d)
		rows.append([d, seats.car[s], seats.look[s], seats.ready[s]])
	tell_all(["lobby", rows, names, map_id, status])
	lobby_changed.emit()


func set_status(now: String) -> void:
	if status != now:
		status = now
		share_lobby()


func _take_lobby(m: Array) -> void:
	if m[1].size() != 4:
		return
	names = {}
	for id: Variant in m[2]:
		if id is int and m[2][id] is String:
			names[id] = Wire.clean(m[2][id])
	map_id = m[3]
	status = m[4]
	for s in 4:
		var row: Variant = m[1][s]
		if not Wire.fits(row, [TYPE_INT, TYPE_STRING_NAME, TYPE_DICTIONARY, TYPE_BOOL]) or not row[1] in CarSpec.ids():
			continue
		var mine := owner_of(row[0]) == me
		var device: int = device_of(row[0]) if mine else row[0]
		var fresh := mine and seats.device[s] != device
		if mine and not fresh:
			# We know our own choices best; the echo may be old.
			continue
		seats.device[s] = device
		seats.car[s] = row[1]
		seats.look[s] = _clean_look(row[2])
		seats.ready[s] = row[3]
		if fresh:
			seats.row[s] = Seats.Row.CAR
			seats.look[s] = Saves.look(s, row[1]).duplicate()
			send_seat(s)
	lobby_changed.emit()


func send_seat(s: int) -> void:
	tell_all(["set", s, seats.car[s], seats.look[s], seats.ready[s]])


# Starting and ending a match


## Host: called by Flow for every match it starts.
func announce(config: GameConfig, cup: Cup) -> void:
	if not hosting():
		return
	replace_missing(config)
	if cup:
		replace_missing(cup.base)
	config.names = _names_for(config)
	match_id += 1
	_go = false
	status = "match"
	map_id = config.map_id
	for p: Person in people.values():
		if p.welcome:
			p.in_match = true
			p.loaded = false
			p.peer.set_timeout(0, PATIENCE_LOAD, PATIENCE_LOAD)
	tell_all(["play", match_id, _pack_config(config, cup)])
	share_lobby()


## Bots for people who are no longer connected.
func replace_missing(config: GameConfig) -> void:
	for s in 4:
		var id := owner_of(config.devices[s])
		if id > 0 and not names.has(id):
			config.devices[s] = GameConfig.DEVICE_BOT


func _names_for(config: GameConfig) -> Array[String]:
	var out: Array[String] = []
	for d in config.devices:
		var empty := d in [GameConfig.DEVICE_BOT, GameConfig.DEVICE_EMPTY]
		out.append("" if empty else names.get(maxi(owner_of(d), HOST_ID), ""))
	return out


func _pack_config(c: GameConfig, cup: Cup) -> Dictionary:
	var devices := []
	for d in c.devices:
		devices.append(remote(HOST_ID, d) if d > GameConfig.DEVICE_EMPTY else d)
	var out := {
		"mode": c.mode, "map": c.map_id, "points": c.points_target, "skill": c.bot_skill, "devices": devices,
		"cars": c.cars, "looks": c.looks, "weapons": c.weapons_enabled, "seed": c.match_seed, "names": c.names
	}
	if cup:
		out["cup"] = [cup.maps, cup.table, cup.wins, cup.round_points, cup.played.size()]
	return out


func _take_match(id: int, d: Dictionary) -> void:
	var c := GameConfig.new()
	if not d.get("map") in GameMap.IDS or not d.get("devices") is Array or not d.get("cars") is Array:
		_close("The host sent something this version does not understand.")
		return
	c.mode = Modes.CUP if d.get("mode") == Modes.CUP else Modes.PARTY
	c.map_id = d.map
	c.points_target = int(d.get("points", 8))
	c.bot_skill = int(d.get("skill", 1))
	c.weapons_enabled = d.get("weapons", true)
	c.match_seed = int(d.get("seed", 1))
	for s in 4:
		var device := int(d.devices[s])
		c.devices[s] = device_of(device) if owner_of(device) == me else device
		if d.cars[s] in CarSpec.ids():
			c.cars[s] = d.cars[s]
		c.looks[s] = _clean_look(d.looks[s])
		c.names[s] = Wire.clean(str(d.names[s]))
	Flow.cup = null
	if d.has("cup"):
		Flow.cup = Cup.new(Array(d.cup[0], TYPE_STRING_NAME, &"", null), c)
		Flow.cup.table = d.cup[1]
		Flow.cup.wins = d.cup[2]
		Flow.cup.round_points = d.cup[3]
		for i in int(d.cup[4]):
			Flow.cup.played.append({})
	match_id = id
	_go = false
	Flow.show_match(c)


## The match is built here. Wait until it is built everywhere, or for so long that somebody
## must be stuck; the host then goes on without them.
func everyone_ready() -> void:
	var id := match_id
	if is_guest():
		tell_all(["loaded", id])
		waiting_for = "the others"
		while is_guest() and id == match_id and not _go:
			await get_tree().process_frame
	elif hosting():
		var until := _clock + LOAD_SECONDS
		while hosting() and id == match_id:
			var slow: Array = people.values().filter(func(p: Person) -> bool: return p.in_match and not p.loaded)
			if slow.is_empty():
				break
			waiting_for = " and ".join(PackedStringArray(slow.map(func(p: Person) -> String: return p.name)))
			if _clock > until:
				for p: Person in slow:
					_drop(p.id)
			await get_tree().process_frame
		tell_all(["go"])
		for p: Person in people.values():
			p.peer.set_timeout(0, PATIENCE_MATCH, PATIENCE_MATCH)
	if _to_host:
		_to_host.set_timeout(0, PATIENCE_MATCH, PATIENCE_MATCH)
	waiting_for = ""


## Host: the match is over or was left; everybody back to the lobby.
func end_match() -> void:
	if not hosting():
		return
	for p: Person in people.values():
		p.in_match = false
		p.loaded = false
	seats.ready.fill(false)
	status = "lobby"
	tell_all(["menus"])
	share_lobby()


## Pause or resume for everyone.
func set_paused(on: bool) -> void:
	if hosting():
		tell_all(["pause", on, names[HOST_ID]])
	else:
		tell_all(["pause", on])
