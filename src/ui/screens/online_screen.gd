class_name OnlineScreen
extends MenuScreen
## Host a game, or pick one. Games on the same network appear by themselves.

var _found: MenuList
var _words: Label
var _searching := false


func _init() -> void:
	super()
	view = &"far"


func menus() -> Menus:
	return host.get_parent().get_parent() as Menus


func build() -> void:
	if not _searching:
		_searching = true
		Net.finder.search()
		Net.finder.changed.connect(_refresh)
		Net.joined.connect(_on_joined)
		Net.closed.connect(_on_closed)
	var box := slab("Play online", 860.0)
	list = MenuList.new(860.0, 34)
	box.add_child(list)
	_words = UiStyle.text("", 25, 820.0, UiStyle.SOFT)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 20)
	pad.add_theme_constant_override("margin_top", 10)
	pad.add_child(_words)
	box.add_child(pad)
	_refresh()


func _exit_tree() -> void:
	if _searching and is_queued_for_deletion():
		Net.finder.stop_search()


func _refresh() -> void:
	if list == null or host.top() != self:
		return
	# The list changes under the cursor as games come and go: stay on the same line.
	var kept := list.selected()
	var on: Variant = kept.get_meta(&"key", "") if kept else ""
	list.clear()
	_line("Host for this network", "host", _host.bind(false))
	_line("Host over the internet", "host_online", _host.bind(true))
	_line("Join with a code", "code", func() -> void: host.push(TextScreen.make(
		"Room code", "", 22, "Eight letters and numbers from the host. A network address works too.", _enter)))
	_line("Your name: %s" % Net.my_name(), "name", func() -> void: host.push(TextScreen.make(
		"Your name", Net.my_name(), 16, "Others see it in the lobby.", _set_name)))
	list.heading("Games on this network")
	for id: int in Net.finder.games:
		var g: Dictionary = Net.finder.games[id]
		var about := "%s's game     %d of %d in" % [g.name, g.people, g.seats]
		var ours: bool = g.version == Net.VERSION and g.build == Net.build_mark()
		if not ours:
			about += "     other version"
		elif g.status == "full":
			about += "     full"
		elif g.status == "match":
			about += "     racing now"
		var row := _line(about, id, _join.bind(id))
		row.disabled = not ours or g.status == "full"
		row.select(false)
	for i in list.rows.size():
		if list.rows[i].get_meta(&"key", "") is int == (on is int) and list.rows[i].get_meta(&"key", "") == on:
			list.select(i, true)
	if list.index >= 0:
		list.rows[list.index].select(true)
	_say(Flow.net_words)


func _line(title: String, key: Variant, action: Callable) -> MenuRow:
	var r := list.button(title, action)
	r.set_meta(&"key", key)
	return r


func _say(text: String) -> void:
	if text == "":
		text = "Looking for games. Everyone needs to be on the same network." if Net.finder.games.is_empty() else ""
	_words.text = text


func _set_name(text: String) -> void:
	Saves.set_progress("net_name", Wire.clean(text))


func _host(online: bool) -> void:
	Flow.net_words = ""
	if Net.room or Net.active():
		return
	if online:
		_say("Asking the internet how to reach this computer")
	var ok: bool = await Net.host_game(online)
	if host.top() != self:
		Net.leave()
		return
	if not ok:
		_say(
			"The internet did not answer. Check this computer's connection, or host for this network only." if online
			else "Could not open a game on this computer. Another program may be using its network ports."
		)
		return
	Net.seats.join(host.input.last_device)
	Net.seats.deal_bot_cars(menus()._dice())
	menus().enter_lobby()


func _join(id: int) -> void:
	var g: Dictionary = Net.finder.games.get(id, {})
	if g.is_empty():
		return
	Flow.net_words = ""
	_say("Joining %s" % g.name)
	if Net.room or Net.is_guest() or not Net.join([[g.ip, g.port]]):
		_say("Could not reach that game.")


func _enter(text: String) -> void:
	Flow.net_words = ""
	var ip := text.get_slice(":", 0).strip_edges()
	if ip.count(".") == 3 and ip.is_valid_ip_address():
		var port := int(text.get_slice(":", 1)) if text.contains(":") else Net.FIRST_PORT
		_say("Joining %s" % ip)
		if not Net.join([[ip, port]]):
			_say("Could not reach that address.")
		return
	var code := Room.clean_code(text)
	if code.length() != Room.CODE_LENGTH:
		_say("A room code has eight letters and numbers, such as KQ7M-2XPD.")
		return
	_say("Looking for the host of %s" % Room.pretty(code))
	Net.join_code(code)


func _on_joined() -> void:
	if host.top() == self:
		menus().enter_lobby()


func _on_closed(why: String) -> void:
	Flow.net_words = why
	if host.top() == self:
		_say(why)


func nav(action: StringName, device: int) -> bool:
	if (Net.is_guest() or Net.room) and action == &"back":
		# Still knocking: stop.
		Net.leave()
		_say("")
		return true
	return super(action, device)
