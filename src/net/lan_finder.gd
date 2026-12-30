class_name LanFinder
extends Node
## Finds games on the local network. A host answers on a fixed port; everyone looking asks
## the whole network once a second. The question goes out from every network adapter, because
## a computer with a virtual one would otherwise often ask the wrong network.

signal changed

## A second copy on the same computer takes the next one.
const PORTS: Array[int] = [27850, 27851, 27852, 27853]
const ASK := "SLABFALL?"
const ANSWER := "SLABFALL!"
const ASK_EVERY := 1.0
## A game that stopped answering for this long is gone.
## What an answer holds: id, version, build, name, port, people, seats, map, status.
const SHAPE := [
	TYPE_INT, TYPE_INT, TYPE_STRING, TYPE_STRING, TYPE_INT, TYPE_INT, TYPE_INT, TYPE_STRING, TYPE_STRING
]
const FORGET := 3.5
const MOST_FOUND := 32

## Fills in the answer while hosting: () -> Array of plain values. See Net.advert().
var advert := Callable()
## Games found: id -> {ip, port, version, build, name, people, seats, map, status, seen}
var games := {}

var _ears: PacketPeerUDP
var _mouths: Array[PacketPeerUDP] = []
var _wait := 0.0
var _clock := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


## Answer questions from now on. False when every port is taken.
func listen() -> bool:
	hush()
	for port in PORTS:
		_ears = PacketPeerUDP.new()
		if _ears.bind(port, "0.0.0.0") == OK:
			return true
	_ears = null
	return false


func hush() -> void:
	if _ears:
		_ears.close()
	_ears = null


func search() -> void:
	stop_search()
	for ip in own_addresses():
		var p := PacketPeerUDP.new()
		p.set_broadcast_enabled(true)
		if p.bind(0, ip) == OK:
			p.set_meta(&"ip", ip)
			_mouths.append(p)
	_wait = 0.0


func stop_search() -> void:
	for p in _mouths:
		p.close()
	_mouths.clear()
	games.clear()


## IPv4 addresses of this computer, its loopback included.
static func own_addresses() -> Array[String]:
	var out: Array[String] = []
	for ip in IP.get_local_addresses():
		if ip.count(".") == 3 and not ip.begins_with("169.254.") and not out.has(ip):
			out.append(ip)
	return out


## Addresses that only exist inside a home or office network.
static func is_local(ip: String) -> bool:
	ip = ip.trim_prefix("::ffff:")
	if ip == "::1" or ip == "0:0:0:0:0:0:0:1" or ip.begins_with("fe80:") or ip.begins_with("fd"):
		return true
	var n := ip.split_floats(".")
	if n.size() != 4:
		return false
	return (
		# 100.64 to 100.127 is what private networks such as Tailscale hand out.
		(n[0] == 100.0 and n[1] >= 64.0 and n[1] <= 127.0)
		or n[0] in [10.0, 127.0]
		or (n[0] == 192.0 and n[1] == 168.0)
		or (n[0] == 169.0 and n[1] == 254.0)
		or (n[0] == 172.0 and n[1] >= 16.0 and n[1] <= 31.0)
	)


func _process(dt: float) -> void:
	_clock += dt
	if _ears:
		_answer()
	if _mouths.is_empty():
		return
	_wait -= dt
	if _wait <= 0.0:
		_wait = ASK_EVERY
		_ask()
	for p in _mouths:
		while p.get_available_packet_count() > 0:
			var data := p.get_packet()
			if p.get_packet_error() == OK:
				_hear(data, p.get_packet_ip())
	for id: int in games.keys():
		if _clock - games[id].seen > FORGET:
			games.erase(id)
			changed.emit()


func _ask() -> void:
	var words := ASK.to_ascii_buffer()
	for p in _mouths:
		var ip: String = p.get_meta(&"ip")
		var to: Array[String] = ["255.255.255.255", ip.get_slice(".", 0) + "." + ip.get_slice(".", 1)
			+ "." + ip.get_slice(".", 2) + ".255"]
		if ip.begins_with("127."):
			to = ["127.0.0.1"]
		for target in to:
			for port in PORTS:
				# No such network just now is not worth a word.
				if p.set_dest_address(target, port) == OK:
					p.put_packet(words)


func _answer() -> void:
	while _ears.get_available_packet_count() > 0:
		var data := _ears.get_packet()
		var ip := _ears.get_packet_ip()
		if data.get_string_from_ascii() != ASK or not is_local(ip) or not advert.is_valid():
			continue
		_ears.set_dest_address(ip, _ears.get_packet_port())
		var out := ANSWER.to_ascii_buffer()
		out.append_array(var_to_bytes(advert.call()))
		_ears.put_packet(out)


func _hear(data: PackedByteArray, ip: String) -> void:
	var mark := ANSWER.length()
	if data.size() <= mark or data.size() > 1000 or data.slice(0, mark).get_string_from_ascii() != ANSWER:
		return
	var told: Variant = bytes_to_var(data.slice(mark))
	if not Wire.fits(told, SHAPE):
		return
	var id: int = told[0]
	if not games.has(id) and games.size() >= MOST_FOUND:
		return
	var was: Dictionary = games.get(id, {})
	var now := {
		"version": told[1], "build": told[2], "name": Wire.clean(told[3]), "port": told[4], "people": told[5],
		"seats": told[6], "map": told[7], "status": told[8],
	}
	# The same game answers on every adapter. Keep the first way in that works.
	now["ip"] = was.get("ip", ip)
	now["seen"] = was.get("seen", 0.0)
	var same := now == was
	now["seen"] = _clock
	games[id] = now
	if not same:
		changed.emit()
