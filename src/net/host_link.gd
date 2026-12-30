class_name HostLink
extends Node
## Beside the host's MatchRunner: tells the other computers what happens. Thirty snapshots
## a second say where things are, and a lost one does not matter. Everything that happens
## once goes as an event that always arrives, in order.

const EVERY := 2
## Snapshots a thing is still sent after it stopped moving, in case some got lost.
const SETTLE := 12
## Ids of loose bodies that belong to the map, such as barrels, start here.
const BODY_IDS := 60000
const EARLY_WINDOW := 20
const NO_NEWS := 127

var runner: MatchRunner
var tick := 0

var _events: Array = []
## id -> {node, last, still, state}
var _props := {}
var _next_id := 1
var _held: Array[StringName] = [&"", &"", &"", &""]
var _rig_state: Array = [[], [], [], []]
var _map_state: Array = []
## guest id -> newest tick it sent input for
var _newest := {}
var _early := {}
var _bodies: Array[Dictionary] = []


func _ready() -> void:
	# After everything has moved and spoken this tick, before the physics step.
	process_physics_priority = 100
	Net.input_came.connect(_on_input)
	Net.person_gone.connect(_on_gone)
	runner.knocked_out.connect(func(gone: Dictionary, causes: Dictionary) -> void: _say(["out", gone, causes]))
	runner.finished.connect(_on_finished)
	Bus.round_started.connect(func(_n: int, _d: bool) -> void: _say(["round"]))
	Bus.car_reset.connect(func(p: int) -> void: _say(["reset", p]))
	Bus.choice_opened.connect(func(p: int, k: int, o: Array, s: float) -> void: _say(["choice", p, k, o, s]))
	Bus.choice_moved.connect(func(p: int, o: int) -> void: _say(["move", p, o]))
	Bus.choice_made.connect(func(p: int, _k: int, o: int, a: bool) -> void: _say(["choose", p, o, a]))
	Bus.weapon_picked.connect(_on_picked)
	Bus.weapon_fired.connect(func(car: Car, id: StringName) -> void: _say(["fired", car.player, id]))
	Bus.weapon_moment.connect(
		func(id: StringName, what: StringName, at: Vector3, k: float) -> void: _say(["moment", id, what, at, k])
	)
	Bus.explosion.connect(_unless_shared.bind("boom"))
	Bus.camera_shake.connect(func(k: float) -> void:
		if not Bus.everywhere:
			_say(["shake", k]))
	Bus.panel_lost.connect(func(car: Car, zone: int) -> void: _say(["panel", car.player, zone]))
	for car in runner.cars:
		car.dented.connect(
			func(at: Vector3, dir: Vector3, k: float) -> void: _say(["dent", car.player, at, dir, k])
		)
	Fx.tapped = runner.world
	Fx.tap = func(what: StringName, args: Array) -> void: _say(["fx", what, args])
	for d in runner.map.small_drops:
		_bodies.append({"node": d.loose_body(), "last": Transform3D.IDENTITY, "still": SETTLE})


func _exit_tree() -> void:
	Fx.tap = Callable()
	Fx.tapped = null


func _say(event: Array) -> void:
	_events.append(event)


func _unless_shared(at: Vector3, strength: float, what: String) -> void:
	if not Bus.everywhere:
		_say([what, at, strength])


func _on_finished(result: Dictionary) -> void:
	_say(["over", result])
	_send_events()


func _on_picked(car: Car, id: StringName) -> void:
	var slot := -1
	var near := INF
	for i in runner.pickups.size():
		var d := runner.pickups[i].global_position.distance_to(car.global_position)
		if d < near:
			near = d
			slot = i
	_held[car.player] = id
	_rig_state[car.player] = []
	_say(["pick", car.player, id, slot])


func _on_gone(id: int) -> void:
	for p in 4:
		if Net.owner_of(runner.config.devices[p]) == id:
			runner.set_driver(p, GameConfig.DEVICE_BOT)
			_say(["bot", p])
	_newest.erase(id)
	_early.erase(id)


func _on_input(from: int, data: PackedByteArray) -> void:
	var b := StreamPeerBuffer.new()
	b.data_array = data
	if data.size() < 6:
		return
	var newest := b.get_u32()
	var count := b.get_u8()
	var people := b.get_u8()
	if count > 32 or people > 4 or b.get_available_bytes() < people * (1 + count * 4):
		return
	if newest > tick + 600:
		return
	_newest[from] = maxi(_newest.get(from, 0), newest)
	for i in people:
		var p := b.get_u8()
		var mine := p < 4 and Net.owner_of(runner.config.devices[p]) == from
		for k in count:
			var input := CarInput.new()
			Wire.get_input(b, input)
			if mine and runner.drivers[p] is RemoteDriver:
				runner.drivers[p].put(newest - count + 1 + k, input)


func _physics_process(_dt: float) -> void:
	_watch_weapons()
	_watch_map()
	var moved := _watch_props(tick % EVERY == 0)
	_send_events()
	for id: int in _newest:
		var window: Array = _early.get_or_add(id, [])
		window.append(_newest[id] - tick)
		if window.size() > EARLY_WINDOW:
			window.pop_front()
	if tick % EVERY == 0:
		var s := _snapshot(moved)
		for person: Variant in Net.people.values():
			if person.loaded:
				s.early = _early[person.id].min() if _early.has(person.id) else NO_NEWS
				Net.send_quick(person.id, Wire.pack(s))
	Net.flush()
	tick += 1


func _send_events() -> void:
	if not _events.is_empty():
		Net.send_events(tick, _events)
		_events = []


func _snapshot(moved: Array[Wire.PropState]) -> Wire.Snapshot:
	var s := Wire.Snapshot.new()
	s.tick = tick
	s.round_number = runner.rules.round_number
	s.phase = runner.phase
	s.clock = runner.clock
	s.line_on = runner.line.active
	s.line_s = runner.line.race_s
	s.props = moved
	for car in runner.cars:
		var c := Wire.CarState.new()
		c.flags = int(car.out) * Wire.Flag.OUT + int(car.drifting) * Wire.Flag.DRIFT
		if car.weapon:
			c.ammo = car.weapon.ammo
			c.flags += int(car.weapon.active) * Wire.Flag.ACTIVE
		c.jumps = car.jumps
		c.pos = car.global_position
		c.turn = car.global_basis.get_rotation_quaternion()
		c.vel = car.linear_velocity
		c.spin = car.angular_velocity
		c.race_s = car.race_s
		c.boost = car.boost
		c.shield = car.shield
		c.input = car.input
		c.zones = car.damage.zones
		c.total = car.damage.total
		s.cars.append(c)
	return s


func _watch_weapons() -> void:
	for car in runner.cars:
		var p := car.player
		var id := car.weapon.id if car.weapon else &""
		if id != _held[p]:
			_held[p] = id
			_rig_state[p] = []
			_say(["hold", p, id])
		if car.weapon and car.weapon.has_method(&"net_state"):
			var state := NetProps.state(car.weapon)
			if state != _rig_state[p]:
				_rig_state[p] = state
				_say(["rig", p, state])


func _watch_map() -> void:
	var state := runner.map.net_state()
	if state != _map_state:
		_map_state = state
		_say(["map", state])


## New, gone and changed things become events; what moved goes into the snapshot.
func _watch_props(sending: bool) -> Array[Wire.PropState]:
	var moved: Array[Wire.PropState] = []
	var seen := {}
	for id: int in _props.keys():
		var node: Variant = _props[id].node
		if not is_instance_valid(node) or node.is_queued_for_deletion():
			_props.erase(id)
			_say(["prop-", id])
		else:
			seen[node] = id
	for node: Node3D in get_tree().get_nodes_in_group(NetProps.GROUP):
		# What the loading card hides is beside the runner, and stays here.
		if not seen.has(node) and runner.is_ancestor_of(node) and not node.is_queued_for_deletion():
			_announce(node)
	for id: int in _props:
		var kept: Dictionary = _props[id]
		var state := NetProps.state(kept.node)
		if state != kept.state:
			kept.state = state
			_say(["prop=", id, state])
		if sending and not kept.fixed:
			_track(kept, id, NetProps.anchor(kept.node), moved)
	if sending:
		for i in _bodies.size():
			var kept := _bodies[i]
			var body: RigidBody3D = kept.node
			if body and not body.freeze:
				_track(kept, BODY_IDS + i, -1, moved)
	return moved


func _announce(node: Node3D) -> void:
	var id := _next_id
	_next_id = _next_id % (BODY_IDS - 1) + 1
	var fixed: bool = node.has_method(&"net_still") and node.call(&"net_still")
	var state := NetProps.state(node)
	_props[id] = {"node": node, "last": Transform3D.IDENTITY, "still": 0, "state": state, "fixed": fixed}
	var on := NetProps.anchor(node)
	var place := _relative(node, on)
	_say(["prop+", id, node.call(&"net_kind"), node.call(&"net_args"), on, place, state, fixed])


func _relative(node: Node3D, on: int) -> Transform3D:
	var at := node.global_transform.orthonormalized()
	return runner.cars[on].global_transform.affine_inverse() * at if on >= 0 else at


func _track(kept: Dictionary, id: int, on: int, moved: Array[Wire.PropState]) -> void:
	var at := _relative(kept.node, on)
	if at.is_equal_approx(kept.last):
		kept.still += 1
		if kept.still > SETTLE:
			return
	else:
		kept.still = 0
	kept.last = at
	var p := Wire.PropState.new()
	p.id = id
	p.anchor = on
	p.pos = at.origin
	p.turn = at.basis.get_rotation_quaternion()
	moved.append(p)
