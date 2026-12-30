extends TestSuite
## The parts of networked play that need no second computer. The rest: tests/net_all.sh.


func test_codes_read_as_people_type_them() -> void:
	var code := Room.make_code()
	equal(code.length(), Room.CODE_LENGTH, "length")
	equal(Room.clean_code(Room.pretty(code).to_lower() + " "), code, "typed back")
	check(Room.make_code() != code, "two codes differ")


func test_notes_open_only_with_the_same_code() -> void:
	var box := Mailbox.new("KQ7M2XPD")
	var same := Mailbox.new("KQ7M2XPD")
	var other := Mailbox.new("KQ7M2XPE")
	var note := ["knock", 7, [["198.51.100.4", 5000]]]
	var sealed := box.seal(note)
	equal(same.unseal(sealed), note, "opened")
	equal(other.unseal(sealed), null, "another code")
	equal(same.unseal(sealed.left(-4) + "AAAA"), null, "tampered with")
	equal(same.unseal("hello"), null, "a stranger's note")
	check(not sealed.contains("198.51") and box._topic != other._topic, "nothing shows")
	for b: Mailbox in [box, same, other]:
		b.free()


func test_stun_answers() -> void:
	# The example from RFC 5769, section 2.2.
	var data := ("0101003c2112a442b7e7a701bc34d686fa87dfae" + "8022000b7465737420766563746f7220"
		+ "002000080001a147e112a643").hex_decode()
	equal(Room.read_stun(data), ["192.0.2.1", 32853], "address")
	equal(Room.read_stun(data.slice(0, 30)), [], "cut short")
	equal(Room.read_stun(PackedByteArray()), [], "empty")


func test_only_sensible_addresses_are_tried() -> void:
	var told := [["10.0.0.4", 5000], ["10.0.0.4", 80], ["example.com", 5000], [4, 4], "x", ["::1", 5000]]
	equal(Room.usable(told), [["10.0.0.4", 5000], ["::1", 5000]], "usable")


func test_what_arrives_is_checked() -> void:
	check(Wire.fits(["set", 1], [TYPE_STRING, TYPE_INT]), "fits")
	check(not Wire.fits(["set", "1"], [TYPE_STRING, TYPE_INT]), "wrong type")
	check(not Wire.fits(["set"], [TYPE_STRING, TYPE_INT]), "too short")
	check(Wire.clean("a\nb" + "x".repeat(90)).length() <= 16, "names stay short")


func test_seats_tell_computers_apart() -> void:
	var there := Net.remote(3, 1)
	equal([Net.owner_of(there), Net.device_of(there)], [3, 1], "both ways")
	equal([Net.owner_of(Net.remote(2, -2)), Net.device_of(Net.remote(2, -2))], [2, -2], "a keyboard")
	equal(Net.owner_of(GameConfig.DEVICE_BOT), 0, "a bot is nobody's")


func test_another_version_is_turned_away() -> void:
	check(await Net.host_game(), "hosting")
	var guest := ENetConnection.new()
	guest.create_host(1, Net.CHANNELS)
	var peer := guest.connect_to_host("127.0.0.1", Net.port, Net.CHANNELS)
	var said: Variant = null
	for i in 600:
		var e := guest.service(0)
		if e[0] == ENetConnection.EVENT_CONNECT:
			peer.send(0, var_to_bytes(["hello", Net.VERSION, "older", "Robin", ""]), ENetPacketPeer.FLAG_RELIABLE)
		elif e[0] == ENetConnection.EVENT_RECEIVE:
			said = bytes_to_var(peer.get_packet())
			break
		await get_tree().process_frame
		OS.delay_msec(1)
	check(said is Array and said[0] == "no", "refused, got %s" % [said])
	equal(Net.names.size(), 1, "still alone")
	guest.destroy()
	Net.leave()
