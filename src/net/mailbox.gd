class_name Mailbox
extends Node
## A public notice board on the web where two computers that cannot reach each other yet
## leave short notes. Speaks the protocol of ntfy (https://ntfy.sh), which is free, needs
## no account and can be run by anyone. Notes are sealed with a key made from the room
## code, so the board sees neither the code nor anybody's address.

signal note(content: Array)

const USUAL := "https://ntfy.sh"
const MOST := 3000
const RETRY := 2.0
## Slow on purpose: makes guessing codes from the outside expensive.
const STRETCH := 5000

## The board answers.
var open := false

var _service := USUAL
var _topic := ""
var _key := PackedByteArray()
var _http := HTTPClient.new()
var _asked := false
var _since := "all"
var _text := PackedByteArray()
var _wait := 0.0


func _init(code: String) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--net-meet="):
			_service = a.trim_prefix("--net-meet=")
	var seed_bytes := ("Slabfall room " + code).to_utf8_buffer()
	for i in STRETCH:
		seed_bytes = _hash(seed_bytes)
	_key = _hash(seed_bytes + "key".to_utf8_buffer())
	_topic = "slabfall-" + _hash(seed_bytes + "topic".to_utf8_buffer()).hex_encode().left(32)


static func _hash(data: PackedByteArray) -> PackedByteArray:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(data)
	return h.finish()


func post(content: Array) -> void:
	var r := HTTPRequest.new()
	r.timeout = 10.0
	add_child(r)
	r.request_completed.connect(func(_a: int, _b: int, _c: PackedStringArray, _d: PackedByteArray) -> void: r.queue_free())
	r.request("%s/%s" % [_service, _topic], ["Firebase: no"], HTTPClient.METHOD_POST, seal(content))


func seal(content: Array) -> String:
	var data := var_to_bytes(content)
	# Zeros to a whole block; the reader does not mind them.
	data.resize(ceili(data.size() / 16.0) * 16)
	var crypto := Crypto.new()
	var iv := crypto.generate_random_bytes(16)
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_ENCRYPT, _key, iv)
	var body := iv + aes.update(data)
	aes.finish()
	return Marshalls.raw_to_base64(crypto.hmac_digest(HashingContext.HASH_SHA256, _key, body) + body)


## Null for anything not sealed with our key.
func unseal(text: String) -> Variant:
	if text.length() > MOST:
		return null
	var data := Marshalls.base64_to_raw(text)
	if data.size() < 64 or data.size() % 16 != 0:
		return null
	var body := data.slice(32)
	var crypto := Crypto.new()
	if not crypto.constant_time_compare(crypto.hmac_digest(HashingContext.HASH_SHA256, _key, body), data.slice(0, 32)):
		return null
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_DECRYPT, _key, body.slice(0, 16))
	var plain := aes.update(body.slice(16))
	aes.finish()
	return bytes_to_var(plain)


func _process(dt: float) -> void:
	_wait -= dt
	if _wait > 0.0:
		return
	_http.poll()
	match _http.get_status():
		HTTPClient.STATUS_DISCONNECTED:
			_asked = false
			_text.clear()
			_open()
		HTTPClient.STATUS_RESOLVING, HTTPClient.STATUS_CONNECTING, HTTPClient.STATUS_REQUESTING:
			pass
		HTTPClient.STATUS_CONNECTED:
			if _asked:
				# The board closed the stream. Ask again, from where we were.
				_again()
			else:
				_asked = true
				_http.request(HTTPClient.METHOD_GET, "/%s/json?since=%s" % [_topic, _since], [])
		HTTPClient.STATUS_BODY:
			if _http.get_response_code() != 200:
				_again()
				_wait = RETRY * 5.0
				return
			open = true
			_text.append_array(_http.read_response_body_chunk())
			_read_lines()
		_:
			_again()


func _open() -> void:
	var secure := _service.begins_with("https://")
	var place := _service.get_slice("://", 1)
	var port := int(place.get_slice(":", 1)) if place.contains(":") else (443 if secure else 80)
	if _http.connect_to_host(place.get_slice(":", 0), port, TLSOptions.client() if secure else null) != OK:
		_wait = RETRY


func _again() -> void:
	open = false
	_http.close()
	_wait = RETRY


func _read_lines() -> void:
	while true:
		var end := _text.find(10)
		if end < 0:
			if _text.size() > 20000:
				_again()
			return
		var line := _text.slice(0, end).get_string_from_utf8()
		_text = _text.slice(end + 1)
		var told: Variant = JSON.parse_string(line)
		if told is Dictionary and told.get("event") == "message" and told.get("message") is String:
			_since = str(told.get("id", _since)).uri_encode()
			var content: Variant = unseal(told.message)
			if content is Array:
				note.emit(content)


func _exit_tree() -> void:
	_http.close()
