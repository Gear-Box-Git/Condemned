class_name Room
extends Node
## Internet play without a server of our own. The host gets a code to pass on. Both sides
## ask a STUN server how the internet sees them, swap those addresses through a Mailbox,
## and send to each other at the same moment, which opens most home routers in both
## directions. A host whose router speaks UPnP opens a door there too.
##
## Nothing in here runs for a LAN game.

## Host: ready for people; `code` is what to tell them.
signal opened(code: String)
## Guest: try these.
signal answered(addresses: Array, secret: String)
signal failed(why: String)

const STUN := ["stun.l.google.com:19302", "stun.cloudflare.com:3478"]
## No letters that look or sound alike.
const LETTERS := "ABCDEFGHJKMNPQRSTUVWXYZ23456789"
const CODE_LENGTH := 8
const STUN_SECONDS := 3.0
const ANSWER_SECONDS := 15.0
const KNOCKS := 60
const KNOCK_EVERY := 0.2
const FEEL_SECONDS := 4.0
## Routers forget an idle opening after half a minute or more.
const KEEP_OPEN := 12.0
const STUN_COOKIE := 0x2112A442
const MOST_ADDRESSES := 10
const LEASE := 14400

var code := ""
## Whoever knows the code learns this, and shows it at the door.
var secret := ""
var port := 0
var seen_as: Array = []
## The router uses a new door for every address, so the one we know is no use to others.
var strict_router := false

var _box: Mailbox
var _stun_ips: Array = []
var _met := {}
var _knocks: Array = []
var _knock_wait := 0.0
var _keep_wait := KEEP_OPEN
var _nonce := 0
var _answered := false
var _upnp: Thread
var _door: Array = []
var _hosting := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


static func make_code() -> String:
	var bytes := Crypto.new().generate_random_bytes(CODE_LENGTH)
	var out := ""
	for b in bytes:
		out += LETTERS[b % LETTERS.length()]
	return out


## As typed by a person: any case, dashes and spaces.
static func clean_code(text: String) -> String:
	var out := ""
	for c in text.to_upper():
		if LETTERS.contains(c):
			out += c
	return out


static func pretty(text: String) -> String:
	return text.left(CODE_LENGTH / 2) + "-" + text.substr(CODE_LENGTH / 2)


# Host


## Find out how we are seen from port `on`. Call before opening the game on that port.
func prepare(on: int) -> bool:
	port = on
	await _ask_stun()
	return not seen_as.is_empty() or not _own_six().is_empty()


## The game is open on that port now. Wait for people.
func open_room() -> void:
	_hosting = true
	code = make_code()
	secret = Crypto.new().generate_random_bytes(12).hex_encode()
	_listen()
	_upnp = Thread.new()
	_upnp.start(_open_door.bind(port))
	DisplayServer.clipboard_set(pretty(code))
	opened.emit(code)


func _listen() -> void:
	_box = Mailbox.new(code)
	_box.note.connect(_on_note)
	add_child(_box)


## Runs in a thread: routers can take seconds to answer.
func _open_door(on: int) -> Array:
	var u := UPNP.new()
	if u.discover(2500, 2, "InternetGatewayDevice") != UPNP.UPNP_RESULT_SUCCESS:
		return []
	var gate := u.get_gateway()
	if gate == null or not gate.is_valid_gateway():
		return []
	if gate.add_port_mapping(on, on, "Slabfall", "UDP", LEASE) != UPNP.UPNP_RESULT_SUCCESS:
		return []
	return [gate.query_external_address(), on, u]


## People can use the code: the meeting point heard of us.
func is_open() -> bool:
	return _box != null and _box.open


# Guest


func enter(with_code: String) -> void:
	code = with_code
	port = _free_port()
	await _ask_stun()
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_nonce = randi()
	_listen()
	_box.post(["knock", _nonce, addresses()])
	await get_tree().create_timer(ANSWER_SECONDS, true).timeout
	if is_inside_tree() and not _answered:
		failed.emit("No game answers to that code. Check it with the host, and that both of you are online.")


static func _free_port() -> int:
	var p := PacketPeerUDP.new()
	p.bind(0)
	var out := p.get_local_port()
	p.close()
	return out


# Both


## Every way to reach us, for the other side to try.
func addresses() -> Array:
	var out := seen_as.duplicate()
	if not _door.is_empty() and _door[0] != "" and not out.has([_door[0], _door[1]]):
		out.append([_door[0], _door[1]])
	for ip in _own_six():
		out.append([ip, port])
	for ip in LanFinder.own_addresses():
		if not ip.begins_with("127.") or OS.has_feature("editor"):
			out.append([ip, port])
	return out.slice(0, MOST_ADDRESSES)


static func _own_six() -> Array[String]:
	var out: Array[String] = []
	for ip in IP.get_local_addresses():
		# 2000::/3 is what the internet can reach.
		if ip.contains(":") and ip.length() > 8 and (ip.begins_with("2") or ip.begins_with("3")):
			out.append(ip)
	return out.slice(0, 2)


func _on_note(m: Array) -> void:
	if _hosting:
		if Wire.fits(m, [TYPE_STRING, TYPE_INT, TYPE_ARRAY]) and m[0] == "knock" and not _met.has(m[1]):
			_met[m[1]] = true
			var theirs := usable(m[2])
			_knocks.append([KNOCKS, theirs])
			_box.post(["answer", m[1], addresses(), secret])
	elif Wire.fits(m, [TYPE_STRING, TYPE_INT, TYPE_ARRAY, TYPE_STRING]) and m[0] == "answer" and m[1] == _nonce:
		if not _answered:
			_answered = true
			secret = m[3]
			_feel(usable(m[2]))


## What a knock carries, so that it cannot be mistaken for a stranger's.
func _mark() -> PackedByteArray:
	return ("knock " + secret).sha256_buffer().slice(0, 12)


## The host is knocking on all our addresses. Knock on all of its own, and the first knock
## to come through shows the way that works, which may be one that nobody told us about.
func _feel(told: Array) -> void:
	var udp := PacketPeerUDP.new()
	var until := Time.get_ticks_msec() + FEEL_SECONDS * 1000.0
	var next := 0
	var way := []
	if udp.bind(port) != OK:
		until = 0.0
	while way.is_empty() and Time.get_ticks_msec() < until:
		if Time.get_ticks_msec() >= next:
			next = Time.get_ticks_msec() + int(KNOCK_EVERY * 1000.0)
			for a: Array in told:
				if udp.set_dest_address(a[0], a[1]) == OK:
					udp.put_packet(_mark())
		while way.is_empty() and udp.get_available_packet_count() > 0:
			if udp.get_packet() == _mark():
				way = [udp.get_packet_ip().trim_prefix("::ffff:"), udp.get_packet_port()]
		await get_tree().process_frame
		if not is_inside_tree() or is_queued_for_deletion():
			return
	udp.close()
	if not way.is_empty():
		told.erase(way)
		told.push_front(way)
	answered.emit(told, secret)


static func usable(told: Array) -> Array:
	var out := []
	for a: Variant in told.slice(0, MOST_ADDRESSES):
		if Wire.fits(a, [TYPE_STRING, TYPE_INT]) and a[0].is_valid_ip_address() and a[1] > 1023 and a[1] < 65536:
			out.append([a[0], a[1]])
	return out


func _process(dt: float) -> void:
	if _upnp and not _upnp.is_alive():
		_door = _upnp.wait_to_finish()
		_upnp = null
	if not _hosting:
		return
	_keep_wait -= dt
	if _keep_wait <= 0.0:
		_keep_wait = KEEP_OPEN
		for s: Array in _stun_ips:
			Net.send_raw(s[0], s[1], _question())
	_knock_wait -= dt
	if _knock_wait > 0.0 or _knocks.is_empty():
		return
	_knock_wait = KNOCK_EVERY
	for k: Array in _knocks:
		k[0] -= 1
		for a: Array in k[1]:
			Net.send_raw(a[0], a[1], _mark())
	_knocks = _knocks.filter(func(k: Array) -> bool: return k[0] > 0)


func _exit_tree() -> void:
	if _upnp:
		_door = _upnp.wait_to_finish()
	if _door.size() == 3:
		# Close the router's door again, without making anyone wait for it.
		var u: UPNP = _door[2]
		var on: int = _door[1]
		WorkerThreadPool.add_task(func() -> void: u.delete_port_mapping(on, "UDP"))


# STUN (RFC 5389): "how do you see me?"


static func _question() -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.big_endian = true
	b.put_u16(1)
	b.put_u16(0)
	b.put_u32(STUN_COOKIE)
	b.put_data(Crypto.new().generate_random_bytes(12))
	return b.data_array


func _ask_stun() -> void:
	seen_as = []
	_stun_ips = []
	var servers := PackedStringArray(STUN)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--net-stun="):
			servers = a.trim_prefix("--net-stun=").split(",")
	var names := []
	for s in servers:
		names.append([IP.resolve_hostname_queue_item(s.get_slice(":", 0), IP.TYPE_IPV4), int(s.get_slice(":", 1))])
	var udp := PacketPeerUDP.new()
	if udp.bind(port) != OK:
		return
	var left := STUN_SECONDS
	var again := 0.0
	var said := {}
	while left > 0.0 and said.size() < servers.size():
		for n: Array in names.duplicate():
			if IP.get_resolve_item_status(n[0]) == IP.RESOLVER_STATUS_DONE:
				_stun_ips.append([IP.get_resolve_item_address(n[0]), n[1]])
				again = 0.0
			elif IP.get_resolve_item_status(n[0]) != IP.RESOLVER_STATUS_ERROR:
				continue
			IP.erase_resolve_item(n[0])
			names.erase(n)
		if again <= 0.0:
			again = 0.5
			for s: Array in _stun_ips:
				if s[0] != "" and not said.has(s) and udp.set_dest_address(s[0], s[1]) == OK:
					udp.put_packet(_question())
		while udp.get_available_packet_count() > 0:
			var me := read_stun(udp.get_packet())
			var from := [udp.get_packet_ip().trim_prefix("::ffff:"), udp.get_packet_port()]
			if not me.is_empty() and _stun_ips.has(from):
				said[from] = me
		await get_tree().process_frame
		if not is_inside_tree():
			break
		left -= get_process_delta_time()
		again -= get_process_delta_time()
	udp.close()
	for me: Array in said.values():
		if not seen_as.has(me):
			seen_as.append(me)
	strict_router = seen_as.size() > 1


## [ip, port] out of a STUN answer, or empty.
static func read_stun(data: PackedByteArray) -> Array:
	if data.size() < 20:
		return []
	var b := StreamPeerBuffer.new()
	b.big_endian = true
	b.data_array = data
	if b.get_u16() != 0x0101:
		return []
	b.seek(20)
	while b.get_available_bytes() >= 4:
		var kind := b.get_u16()
		var length := b.get_u16()
		var at := b.get_position()
		if b.get_available_bytes() < length:
			return []
		if kind == 0x0020 and length >= 8:
			b.get_u8()
			if b.get_u8() == 1:
				var p := b.get_u16() ^ (STUN_COOKIE >> 16)
				var ip := b.get_u32() ^ STUN_COOKIE
				return ["%d.%d.%d.%d" % [ip >> 24, ip >> 16 & 255, ip >> 8 & 255, ip & 255], p]
		b.seek(at + (length + 3) / 4 * 4)
	return []
