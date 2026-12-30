class_name Wire
extends RefCounted
## How a networked match is packed into bytes, and checks on what comes in. Nothing here
## trusts the sender: anything malformed comes out as null.

const FAST := 100.0
const TURN := 32767.0

enum Press { HANDBRAKE = 1, FIRE = 2, LOOK_BACK = 4 }
enum Flag { OUT = 1, DRIFT = 2, ACTIVE = 4 }


## One car at one moment.
class CarState:
	extends RefCounted
	var flags := 0
	var jumps := 0
	var pos := Vector3.ZERO
	var turn := Quaternion.IDENTITY
	var vel := Vector3.ZERO
	var spin := Vector3.ZERO
	var race_s := 0.0
	var boost := 1.0
	var shield := 0.0
	var input := CarInput.new()
	var zones := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	var total := 0.0
	var ammo := 0


## Something in the world at one moment; `anchor` is the player it hangs on, or -1.
class PropState:
	extends RefCounted
	var id := 0
	var anchor := -1
	var pos := Vector3.ZERO
	var turn := Quaternion.IDENTITY


class Snapshot:
	extends RefCounted
	var tick := 0
	var round_number := 0
	var phase := 0
	var clock := 0.0
	## How many ticks early the reader's own input arrives. Different for each reader.
	var early := 0
	var line_s := 0.0
	var line_on := false
	var cars: Array[CarState] = []
	var props: Array[PropState] = []


## True when `data` is an Array whose entries have these types, in order.
static func fits(data: Variant, types: Array) -> bool:
	if not data is Array or data.size() != types.size():
		return false
	for i in types.size():
		if typeof(data[i]) != types[i]:
			return false
	return true


## A name fit to show: one line, not too long, nothing unprintable.
static func clean(text: String, most := 16) -> String:
	var out := ""
	for c in text.strip_edges():
		if c.unicode_at(0) >= 32 and c.unicode_at(0) != 127:
			out += c
	return out.left(most).strip_edges()


static func put_input(b: StreamPeerBuffer, i: CarInput) -> void:
	b.put_u8(roundi(clampf(i.throttle, 0.0, 1.0) * 255.0))
	b.put_u8(roundi(clampf(i.brake, 0.0, 1.0) * 255.0))
	b.put_8(roundi(clampf(i.steer, -1.0, 1.0) * 127.0))
	b.put_u8(
		int(i.handbrake) * Press.HANDBRAKE + int(i.fire) * Press.FIRE + int(i.look_back) * Press.LOOK_BACK
	)


static func get_input(b: StreamPeerBuffer, into: CarInput) -> void:
	into.throttle = b.get_u8() / 255.0
	into.brake = b.get_u8() / 255.0
	into.steer = clampf(b.get_8() / 127.0, -1.0, 1.0)
	var buttons := b.get_u8()
	into.handbrake = buttons & Press.HANDBRAKE != 0
	into.fire = buttons & Press.FIRE != 0
	into.look_back = buttons & Press.LOOK_BACK != 0


## Input as the other computer will read it, so both drive with exactly the same numbers.
static func rounded(i: CarInput) -> void:
	i.throttle = roundi(clampf(i.throttle, 0.0, 1.0) * 255.0) / 255.0
	i.brake = roundi(clampf(i.brake, 0.0, 1.0) * 255.0) / 255.0
	i.steer = roundi(clampf(i.steer, -1.0, 1.0) * 127.0) / 127.0


static func copy_input(from: CarInput, into: CarInput) -> void:
	into.throttle = from.throttle
	into.brake = from.brake
	into.steer = from.steer
	into.handbrake = from.handbrake
	into.fire = from.fire
	into.look_back = from.look_back


static func _put_place(b: StreamPeerBuffer, v: Vector3) -> void:
	b.put_float(v.x)
	b.put_float(v.y)
	b.put_float(v.z)


static func _get_place(b: StreamPeerBuffer) -> Vector3:
	return Vector3(b.get_float(), b.get_float(), b.get_float())


static func _put_pace(b: StreamPeerBuffer, v: Vector3) -> void:
	for x: float in [v.x, v.y, v.z]:
		b.put_16(roundi(clampf(x * FAST, -32767.0, 32767.0)))


static func _get_pace(b: StreamPeerBuffer) -> Vector3:
	return Vector3(b.get_16(), b.get_16(), b.get_16()) / FAST


static func _put_turn(b: StreamPeerBuffer, q: Quaternion) -> void:
	for x: float in [q.x, q.y, q.z, q.w]:
		b.put_16(roundi(clampf(x, -1.0, 1.0) * TURN))


static func _get_turn(b: StreamPeerBuffer) -> Quaternion:
	var q := Quaternion(b.get_16() / TURN, b.get_16() / TURN, b.get_16() / TURN, b.get_16() / TURN)
	return q.normalized() if q.length_squared() > 0.5 else Quaternion.IDENTITY


static func pack(s: Snapshot) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_u32(s.tick)
	b.put_u8(s.round_number & 255)
	b.put_u8(s.phase)
	b.put_float(s.clock)
	b.put_8(clampi(s.early, -127, 127))
	b.put_u8(int(s.line_on))
	b.put_float(s.line_s)
	b.put_u8(s.cars.size())
	for c in s.cars:
		b.put_u8(c.flags)
		b.put_u8(c.jumps & 255)
		_put_place(b, c.pos)
		_put_turn(b, c.turn)
		_put_pace(b, c.vel)
		_put_pace(b, c.spin)
		b.put_float(c.race_s)
		b.put_u8(roundi(clampf(c.boost - 1.0, 0.0, 0.5) * 500.0))
		b.put_u8(roundi(clampf(c.shield, 0.0, 2.5) * 100.0))
		put_input(b, c.input)
		for z in c.zones:
			b.put_u8(roundi(z * 255.0))
		b.put_u8(roundi(c.total * 255.0))
		b.put_u8(clampi(c.ammo, 0, 255))
	b.put_u8(mini(s.props.size(), 255))
	for p: PropState in s.props.slice(0, 255):
		b.put_u16(p.id)
		b.put_8(p.anchor)
		_put_place(b, p.pos)
		_put_turn(b, p.turn)
	return b.data_array


const CAR_BYTES := 50
const PROP_BYTES := 23
const HEAD_BYTES := 17


static func unpack(data: PackedByteArray) -> Snapshot:
	if data.size() < HEAD_BYTES + 1:
		return null
	var b := StreamPeerBuffer.new()
	b.data_array = data
	var s := Snapshot.new()
	s.tick = b.get_u32()
	s.round_number = b.get_u8()
	s.phase = b.get_u8()
	s.clock = b.get_float()
	s.early = b.get_8()
	s.line_on = b.get_u8() != 0
	s.line_s = b.get_float()
	var n := b.get_u8()
	if n != MatchRules.PLAYERS or b.get_available_bytes() < n * CAR_BYTES + 1:
		return null
	for i in n:
		var c := CarState.new()
		c.flags = b.get_u8()
		c.jumps = b.get_u8()
		c.pos = _get_place(b)
		c.turn = _get_turn(b)
		c.vel = _get_pace(b)
		c.spin = _get_pace(b)
		c.race_s = b.get_float()
		c.boost = 1.0 + b.get_u8() / 500.0
		c.shield = b.get_u8() / 100.0
		get_input(b, c.input)
		for z in 4:
			c.zones[z] = b.get_u8() / 255.0
		c.total = b.get_u8() / 255.0
		c.ammo = b.get_u8()
		if not c.pos.is_finite() or not is_finite(c.race_s):
			return null
		s.cars.append(c)
	var m := b.get_u8()
	if b.get_available_bytes() < m * PROP_BYTES or not is_finite(s.clock) or not is_finite(s.line_s):
		return null
	for i in m:
		var p := PropState.new()
		p.id = b.get_u16()
		p.anchor = clampi(b.get_8(), -1, MatchRules.PLAYERS - 1)
		p.pos = _get_place(b)
		p.turn = _get_turn(b)
		if not p.pos.is_finite():
			return null
		s.props.append(p)
	return s
