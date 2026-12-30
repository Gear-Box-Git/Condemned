class_name GuestRunner
extends MatchRunner
## The match on a computer that joined one. The host decides who is hit, who is out and what
## falls. Here the same cars run on the same physics a moment ahead of the host, so steering
## answers at once, and every snapshot pulls them gently to where the host had them. Pieces
## fall by time alone, so they only need to know when.
##
## `tick` counts like the host's but runs ahead of it by the time a packet takes, so that
## our input for a tick reaches the host just before it plays that tick.

const TICK := 1.0 / 60.0
## Share of an error put right by each snapshot.
const PULL := 0.22
const PULL_OTHERS := 0.3
const PULL_SPEED := 0.45
## Further off than this, or put somewhere by the host: go there at once.
const SNAP := 6.0
## Ticks of input sent again in each packet, against losses.
const REPEAT := 8
const HISTORY := 90
## How early our input should arrive, in ticks.
const EARLY_LEAST := 1
const EARLY_MOST := 6
const EARLY_GOAL := 3
const QUIET_SECONDS := 1.0

var tick := 0
## Seconds since the host last said anything.
var quiet := 0.0
## For tests: how far off the predictions were, in metres.
var errors := PackedFloat32Array()
var snaps := 0

var _synced := false
var _newest: Wire.Snapshot
var _used := -1
var _jumps := [-1, -1, -1, -1]
## Per car: tick -> [position, turn, velocity, spin, race_s] at the start of that tick.
var _past: Array[Dictionary] = [{}, {}, {}, {}]
## Tick from which each car's past is worth comparing.
var _since := [0, 0, 0, 0]
var _line_past := {}
var _sent := {}
var _settle := 0
## id -> {node, kind, on, from, to, t, state}
var _props := {}
var _event_tick := 0


func setup(for_config: GameConfig) -> void:
	super(for_config)
	for car in cars:
		car.replica = true
	for p in pickups:
		p.replica = true
	map.become_replica()
	Net.snapshot_came.connect(_on_snapshot)
	Net.events_came.connect(_on_events)


## The host starts it.
func start_match() -> void:
	pass


func set_driver(p: int, device: int) -> void:
	config.devices[p] = device
	drivers[p] = HumanDriver.new(device) if config.is_local(p) else null


func _lead() -> int:
	return clampi(ceili(Net.round_trip() * 0.5 / TICK) + EARLY_GOAL, EARLY_GOAL, 40)


# What the host says


func _on_snapshot(data: PackedByteArray) -> void:
	var s := Wire.unpack(data)
	if s and (_newest == null or s.tick > _newest.tick):
		_newest = s
		quiet = 0.0


func _on_events(at: int, events: Array) -> void:
	_event_tick = at
	for e: Variant in events:
		if e is Array and not e.is_empty() and e[0] is String:
			_event(e)


## Seconds between the host's moment and ours.
func _behind() -> float:
	return maxf((tick - _event_tick) * TICK, 0.0)


func _event(e: Array) -> void:
	match e[0]:
		"round":
			_on_round()
		"out":
			_apply_knockouts(e[1], e[2])
		"reset":
			Bus.car_reset.emit(e[1])
		"choice":
			choices[e[1]] = {"kind": e[2], "options": e[3], "index": 0, "left": float(e[4]) - _behind(), "was": true}
			Bus.choice_opened.emit(e[1], e[2], e[3], e[4])
		"move":
			if choices.has(e[1]):
				choices[e[1]].index = maxi(choices[e[1]].options.find(e[2]), 0)
				Bus.choice_moved.emit(e[1], e[2])
		"choose":
			_on_chosen(e[1], e[2], e[3])
		"pick":
			_hold(e[1], e[2])
			if e[3] >= 0 and e[3] < pickups.size():
				pickups[e[3]].take()
			Bus.weapon_picked.emit(cars[e[1]], e[2])
		"hold":
			_hold(e[1], e[2])
		"rig":
			var held := cars[e[1]].weapon
			if held and held.has_method(&"apply_net_state"):
				held.call(&"apply_net_state", e[2])
		"fired":
			var car := cars[e[1]]
			if car.weapon and is_instance_valid(car.weapon.rig):
				car.weapon.rig.recoil = 1.0
			Bus.weapon_fired.emit(car, e[2])
		"moment":
			Bus.weapon_moment.emit(e[1], e[2], e[3], e[4])
		"boom":
			Bus.explosion.emit(e[1], e[2])
		"shake":
			Bus.camera_shake.emit(e[1])
		"panel":
			Bus.panel_lost.emit(cars[e[1]], e[2])
		"dent":
			cars[e[1]].visual.dent(e[2], e[3], e[4])
		"fx":
			Fx.replay(world, e[1], e[2])
		"map":
			map.apply_net_state(e[1])
		"bot":
			set_driver(e[1], GameConfig.DEVICE_BOT)
			if choices.has(e[1]):
				choices[e[1]].was = true
		"over":
			phase = Phase.MATCH_OVER
			Bus.match_ended.emit(rules.match_winner, rules.points)
			finished.emit(e[1])
		"prop+":
			_add_prop(e)
		"prop-":
			if _props.has(e[1]):
				if is_instance_valid(_props[e[1]].node):
					_props[e[1]].node.queue_free()
				_props.erase(e[1])
		"prop=":
			if _props.has(e[1]) and is_instance_valid(_props[e[1]].node):
				_props[e[1]].node.call(&"apply_net_state", e[2])


func _on_round() -> void:
	if not _synced:
		_synced = true
		tick = _event_tick + _lead()
	_props = _props.duplicate()
	_begin_round()
	clock -= _behind()
	for p in 4:
		_past[p].clear()
		_jumps[p] = -1
		_since[p] = tick
	_line_past.clear()


func _on_chosen(p: int, option: int, was_auto: bool) -> void:
	if not choices.has(p):
		return
	var big: bool = choices[p].kind == MatchRules.Choice.BIG
	_choose(p, option, was_auto)
	# The host pulled the pin a moment ago. Start that much further on, so it lands for
	# everyone at the same point of the race.
	if big:
		map.pieces[option].catch_up(_behind())
	else:
		map.small_drops[option].catch_up(_behind())


func _hold(p: int, id: StringName) -> void:
	var car := cars[p]
	if id == &"":
		car.weapon = null
	elif id in Weapon.ids() and not (car.weapon and car.weapon.id == id):
		car.weapon = Weapon.create(id, car, world)


# Things on the road


func _add_prop(e: Array) -> void:
	var node := NetProps.make(e[2], self, e[3])
	if node == null:
		return
	var kept := {"node": node, "on": e[4], "from": e[5], "to": e[5], "t": 1.0, "fixed": e[7]}
	_props[e[1]] = kept
	if not e[7]:
		_place(kept)
		node.reset_physics_interpolation()
	if node.has_method(&"catch_up"):
		node.call(&"catch_up", _behind())
	if not e[6].is_empty() and node.has_method(&"apply_net_state"):
		node.call(&"apply_net_state", e[6])


func _place(kept: Dictionary) -> void:
	var at: Transform3D = kept.from.interpolate_with(kept.to, kept.t)
	kept.node.global_transform = cars[kept.on].global_transform * at if kept.on >= 0 else at


func _move_props() -> void:
	for id: int in _props.keys():
		var kept: Dictionary = _props[id]
		if not is_instance_valid(kept.node):
			_props.erase(id)
		elif not kept.fixed and (kept.t < 1.0 or kept.on >= 0):
			kept.t = minf(kept.t + 1.0 / HostLink.EVERY, 1.0)
			_place(kept)


func _aim_props(s: Wire.Snapshot) -> void:
	for p in s.props:
		var to := Transform3D(Basis(p.turn), p.pos)
		if p.id >= HostLink.BODY_IDS:
			_aim_body(p.id - HostLink.BODY_IDS, to)
			continue
		if not _props.has(p.id) or not is_instance_valid(_props[p.id].node):
			continue
		var kept: Dictionary = _props[p.id]
		var now: Transform3D = kept.node.global_transform.orthonormalized()
		if p.anchor >= 0:
			now = cars[p.anchor].global_transform.affine_inverse() * now
		kept.from = now
		kept.to = to
		kept.on = p.anchor
		kept.t = 0.0


## Barrels and the like roll by themselves here too, and are put right when they stray.
func _aim_body(i: int, to: Transform3D) -> void:
	if i >= map.small_drops.size():
		return
	var body := map.small_drops[i].loose_body()
	if body == null or body.freeze:
		return
	if body.global_position.distance_to(to.origin) > 0.15:
		body.global_transform = body.global_transform.orthonormalized().interpolate_with(to, 0.4)


# Running ahead of the host


func _physics_process(dt: float) -> void:
	if not _synced or phase == Phase.MATCH_OVER:
		return
	tick += 1
	quiet += dt
	if _newest and _newest.tick != _used:
		_used = _newest.tick
		_correct(_newest)
	_remember()
	super(dt)
	_move_props()
	_send_input()


func _correct(s: Wire.Snapshot) -> void:
	if s.round_number != rules.round_number & 255:
		return
	_keep_early(s)
	var ahead := tick - s.tick
	_correct_clock(s, ahead)
	for car in cars:
		_correct_car(car, s.cars[car.player], s.tick, ahead)
	if line.active and s.line_on and _line_past.has(s.tick):
		var off: float = s.line_s - _line_past[s.tick]
		line.race_s += off * PULL
		for t: int in _line_past:
			_line_past[t] += off * PULL
	_aim_props(s)


## Speed up or slow down our count until our input arrives early enough but not too early.
func _keep_early(s: Wire.Snapshot) -> void:
	_settle -= HostLink.EVERY
	if s.early == HostLink.NO_NEWS or _settle > 0:
		return
	if s.early < EARLY_LEAST:
		tick += mini(EARLY_GOAL - s.early, 30)
	elif s.early > EARLY_MOST:
		tick -= 1
	else:
		return
	_settle = HostLink.EARLY_WINDOW + 10 + ceili(Net.round_trip() / TICK)


func _correct_clock(s: Wire.Snapshot, ahead: int) -> void:
	if s.phase == Phase.RACING and phase == Phase.COUNTDOWN:
		clock = 0.0
	elif s.phase == phase and phase in [Phase.COUNTDOWN, Phase.RACING]:
		var want := s.clock + ahead * TICK * (-1.0 if phase == Phase.COUNTDOWN else 1.0)
		if absf(want - clock) > 0.04:
			clock = want


func _correct_car(car: Car, c: Wire.CarState, at: int, ahead: int) -> void:
	var p := car.player
	if not config.is_local(p):
		Wire.copy_input(c.input, car.input)
	if car.weapon:
		car.weapon.ammo = c.ammo
		car.weapon.active = c.flags & Wire.Flag.ACTIVE != 0
	if car.out or c.flags & Wire.Flag.OUT:
		return
	car.boost = c.boost
	car.shield = c.shield
	if c.total != car.damage.total or c.zones != car.damage.zones:
		car.damage.zones = c.zones
		car.damage.total = c.total
		car.visual.set_damage(c.zones, c.total)
	var past := _past[p]
	var jumped: bool = _jumps[p] != c.jumps
	_jumps[p] = c.jumps
	if not jumped:
		# News from before the last jump says nothing about where we are now.
		if at < _since[p]:
			return
		# Our own count may have skipped a few ticks.
		for back in 30:
			if past.has(at):
				break
			at -= 1
	if jumped or not past.has(at) or c.pos.distance_to(past[at][0]) > SNAP:
		_go_to(car, c, mini(ahead, 20))
		return
	var was: Array = past[at]
	var off := c.pos - (was[0] as Vector3)
	errors.append(off.length())
	var pull := PULL if config.is_local(p) else PULL_OTHERS
	var turn := Quaternion.IDENTITY.slerp((c.turn * (was[1] as Quaternion).inverse()).normalized(), pull)
	var push := (c.vel - (was[2] as Vector3)) * PULL_SPEED
	var twist := (c.spin - (was[3] as Vector3)) * PULL_SPEED
	var along: float = (c.race_s - was[4]) * pull
	off *= pull
	if off.length() > 0.001 or absf(turn.w) < 0.99999:
		car.global_transform = Transform3D(Basis(turn) * car.global_basis, car.global_position + off)
	if push.length() > 0.02:
		car.linear_velocity += push
	if twist.length() > 0.02:
		car.angular_velocity += twist
	car.race_s += along
	# What we did since then was built on the same error.
	for t: int in past.keys():
		if t < at:
			past.erase(t)
			continue
		var h: Array = past[t]
		h[0] += off
		h[1] = turn * h[1]
		h[2] += push
		h[3] += twist
		h[4] += along


func _go_to(car: Car, c: Wire.CarState, ahead: int) -> void:
	snaps += 1
	car.place(Transform3D(Basis(c.turn), c.pos + c.vel * ahead * TICK))
	car.linear_velocity = c.vel
	car.last_velocity = c.vel
	car.angular_velocity = c.spin
	car.race_s = c.race_s
	car.spot = map.routes.locate(car.global_position, map.start_s + c.race_s, map.mask())
	_past[car.player].clear()
	_since[car.player] = tick


func _remember() -> void:
	for car in cars:
		var past := _past[car.player]
		past[tick] = [
			car.global_position, car.global_basis.get_rotation_quaternion(), car.linear_velocity,
			car.angular_velocity, car.race_s
		]
		past.erase(tick - HISTORY)
	_line_past[tick] = line.race_s
	_line_past.erase(tick - HISTORY)


func _send_input() -> void:
	var b := StreamPeerBuffer.new()
	b.put_u32(tick)
	b.put_u8(REPEAT)
	var mine: Array[int] = []
	var now := {}
	for p in 4:
		if config.is_local(p):
			mine.append(p)
			var kept := CarInput.new()
			Wire.copy_input(cars[p].input, kept)
			now[p] = kept
	_sent[tick] = now
	_sent.erase(tick - HISTORY)
	b.put_u8(mine.size())
	for p in mine:
		b.put_u8(p)
		for t in range(tick - REPEAT + 1, tick + 1):
			Wire.put_input(b, _sent.get(t, now).get(p, now[p]))
	Net.send_quick(Net.HOST_ID, b.data_array)
	Net.flush()


# What the host does and we do not


func _poll(_dt: float) -> void:
	for p in 4:
		if drivers[p]:
			drivers[p].poll(cars[p].input)
			Wire.rounded(cars[p].input)


func _help_out(_dt: float) -> void:
	pass


func _tick_racing(dt: float) -> void:
	_advance_line(dt)
	_tick_choices(dt)


func _tick_over(dt: float) -> void:
	_tick_choices(dt)


func _tick_choices(dt: float) -> void:
	for p: int in choices:
		choices[p].left = maxf(choices[p].left - dt, 0.0)


func _open_choice(_player: int) -> void:
	pass


func _on_panel_lost(_car: Car, _zone: int) -> void:
	pass
