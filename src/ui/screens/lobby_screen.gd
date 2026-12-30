class_name LobbyScreen
extends PlayersScreen
## The players page of a networked game: the same four cars, shared by every computer in
## it. Each computer can seat several people. The host starts once everyone is ready.

var _status: Label
var _wired := false
var _was_open := false


func menu_title() -> String:
	return "%s's game" % Net.names.get(Net.HOST_ID, "")


func build() -> void:
	if not _wired:
		_wired = true
		Net.lobby_changed.connect(_on_change)
		Net.closed.connect(_on_closed)
	back_hint = "Leave"
	_status = null
	super()
	if Net.hosting():
		Net.set_status("lobby")
	# Opening the page starts from nobody ready, for everyone.
	if Net.hosting():
		Net.tell_all(["unready"])
		Net.share_lobby()
	else:
		for p in 4:
			if menus().seats.device[p] > GameConfig.DEVICE_EMPTY:
				Net.send_seat(p)
	var box := UiStyle.panel(UiStyle.SLAB, 22, 10)
	box.position = Vector2(110, 196)
	_status = UiStyle.label("", 27)
	box.add_child(_status)
	add_child(box)
	_tell()


func _tell() -> void:
	if not is_instance_valid(_status):
		return
	var words := ""
	var others := Net.names.size() - 1
	if Net.is_guest():
		words = "The host is choosing a map" if Net.status == "map" else "Press ready. The host starts the game"
		if Net.status == "match":
			words = "They are racing now. You join when this match is over"
		elif not menus().seats.any_here():
			words = "Press Space, Enter or A to take a seat"
	elif Net.room and Net.room.code != "":
		words = "Room code   %s" % Room.pretty(Net.room.code)
		if not Net.room.is_open():
			words += "      Not ready yet: waiting for ntfy.sh, where friends look it up"
		elif others > 0:
			words += "      %d here" % (others + 1)
		elif Net.room.strict_router:
			words += "      Your router is strict. If friends cannot get in, let one of them host"
		else:
			words += "      Send it to your friends. It is on your clipboard"
	elif others == 0:
		words = "Players on your network will find this game under Play online"
	else:
		words = "%d other %s here. Start when everyone is ready" % [others, "computer" if others == 1 else "computers"]
	_status.text = words


func _process(dt: float) -> void:
	super(dt)
	if Net.room and Net.room.is_open() != _was_open:
		_was_open = Net.room.is_open()
		_tell()


func _on_change() -> void:
	if host == null or host.top() != self:
		return
	menus().show_cars()
	for p in 4:
		_fill(p)
	_tell()


func _on_closed(why: String) -> void:
	Flow.net_words = why
	if host == null or not host.stack.has(self):
		return
	menus().leave_lobby()
	while host.stack.has(self):
		host.pop()


func nav(action: StringName, device: int) -> bool:
	var seats := menus().seats
	var p := seats.seat_of(device)
	if action == &"back" and p < 0 and not seats.any_here():
		Net.leave()
		return true
	if Net.is_guest():
		return _guest_nav(action, device, p)
	# The last person at the host's own computer closes the game by leaving.
	if action == &"back" and p >= 0 and not seats.ready[p] and _people_here() == 1:
		Net.leave()
		return true
	super(action, device)
	Net.share_lobby()
	return true


func _guest_nav(action: StringName, device: int, p: int) -> bool:
	if Net.status != "lobby":
		if action == &"back":
			Net.leave()
		return true
	if p < 0:
		if action == &"accept":
			UiStyle.sound(&"ui_accept")
			Net.tell_all(["join", device])
		elif action == &"back":
			Net.leave()
		return true
	if menus().seats.ready[p] and action == &"accept":
		return true
	if action == &"back" and not menus().seats.ready[p] and _people_here() == 1:
		Net.leave()
		return true
	super.nav(action, device)
	if menus().seats.seat_of(device) == p:
		Net.send_seat(p)
	else:
		Net.tell_all(["stand", p])
	return true


func _people_here() -> int:
	return menus().seats.device.filter(func(d: int) -> bool: return d > GameConfig.DEVICE_EMPTY).size()
