extends TestSuite
## Each weapon on an empty lot: what it does, and that its counter works.

var stage: Node3D
var world: Node3D


func _set_up() -> void:
	stage = Node3D.new()
	add_child(stage)
	world = Node3D.new()
	stage.add_child(world)
	var ground := StaticBody3D.new()
	ground.collision_layer = Car.LAYER_GROUND
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(900, 2, 900)
	shape.shape = box
	shape.position.y = -1.0
	ground.add_child(shape)
	stage.add_child(ground)
	await _wait(0.05)


func _clean_up() -> void:
	stage.queue_free()
	await _wait(0.05)


func _wait(seconds: float) -> void:
	for i in ceili(seconds * 60.0):
		await get_tree().physics_frame


## A car at (x, z) heading -Z.
func _car(player: int, x: float, z: float, speed := 0.0, spec := &"muscle") -> Car:
	var c := Car.create(spec, player, Color.WHITE)
	c.add_to_group(&"cars")
	stage.add_child(c)
	c.controls_locked = false
	c.place(Transform3D(Basis.IDENTITY, Vector3(x, 0.05, z)), speed)
	return c


func _arm(c: Car, id: StringName) -> Weapon:
	c.weapon = Weapon.create(id, c, world)
	return c.weapon


## One press of the button.
func _tap(c: Car) -> void:
	c.input.fire = true
	await _wait(0.02)
	c.input.fire = false
	await _wait(0.02)


func _wall(z: float) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Car.LAYER_SCENERY
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(20, 6, 1)
	shape.shape = box
	body.add_child(shape)
	stage.add_child(body)
	body.global_position = Vector3(0, 3, z)
	await _wait(0.05)


func test_all_can_be_held_and_dropped() -> void:
	await _set_up()
	equal(Weapon.ids().size(), 12, "weapons")
	for spec in CarSpec.ids():
		var c := _car(0, 0, 0, 0.0, spec)
		for id in Weapon.ids():
			_arm(c, id)
			await _wait(0.03)
			check(is_instance_valid(c.weapon.rig), "%s shows on the %s" % [id, spec])
			var rig := c.weapon.rig
			c.weapon = null
			await _wait(0.05)
			check(not is_instance_valid(rig), "%s goes when dropped" % id)
		c.queue_free()
		await _wait(0.05)
	await _clean_up()


func test_rivet_gun() -> void:
	await _set_up()
	var me := _car(0, 0, 0)
	var ahead := _car(1, 0, -15)
	var behind_it := _car(2, 0, -25)
	var beside := _car(3, 3.5, -15)
	_arm(me, &"rivet_gun")
	me.input.fire = true
	await _wait(1.0)
	check(ahead.damage.total > 0.2 and ahead.damage.total < 0.6, "a second of fire hurts, %.2f" % ahead.damage.total)
	equal(behind_it.damage.total, 0.0, "another car takes the rivets for you")
	equal(beside.damage.total, 0.0, "swerving works")
	for c: Car in [ahead, behind_it]:
		c.place(Transform3D(Basis.IDENTITY, Vector3(40, 0.05, 0)))
	await _wall(-30.0)
	await _wait(1.2)
	check(me.weapon == null, "it runs dry")
	var scars := world.get_children().filter(func(n: Node) -> bool: return n is Decal and n.is_in_group(&"keep"))
	check(not scars.is_empty(), "stray shots scar the wall")
	await _clean_up()


func test_dynamite() -> void:
	await _set_up()
	var me := _car(0, 0, 0)
	_arm(me, &"dynamite")
	await _tap(me)
	var stick: Node3D = get_tree().get_first_node_in_group(&"bot_avoid")
	check(stick is DynamiteStick, "bots are told to steer round it")
	var near := _car(1, 1.5, stick.global_position.z + 2.0)
	var clear := _car(2, 9.0, stick.global_position.z)
	me.place(Transform3D(Basis.IDENTITY, Vector3(0, 0.05, -30)))
	await _wait(1.7)
	equal(near.damage.total, 0.0, "nothing before the fuse is out")
	await _wait(0.5)
	check(near.damage.total > 0.2, "it hurts close by, %.2f" % near.damage.total)
	equal(clear.damage.total, 0.0, "steering round it works")
	equal(get_tree().get_nodes_in_group(&"road_dent").size(), 1, "the road is dented")
	var dent: Node3D = get_tree().get_first_node_in_group(&"road_dent")
	check(dent.is_in_group(&"keep"), "the dent outlives the round")
	await _clean_up()


func test_ball_and_chain() -> void:
	await _set_up()
	var me := _car(0, 0, 0, 24.0)
	var tail := _car(1, 0, 5.4, 24.0)
	var far := _car(2, 12, 6, 24.0)
	_arm(me, &"ball_and_chain")
	await _tap(me)
	for c: Car in [me, tail, far]:
		c.input.throttle = 0.7
	await _wait(1.5)
	check(tail.damage.total < 0.03, "tight behind is safe, %.2f" % tail.damage.total)
	var ball: WreckingBall = me.weapon.ball
	check(ball.global_position.distance_to(ball.hitch()) <= WreckingBall.CHAIN + 0.05, "the chain holds")
	tail.place(Transform3D(Basis.IDENTITY, Vector3(-40, 0.05, 0)))
	# Someone comes up on the right; a touch of left steer and the brakes send it out that way.
	var victim := _car(3, me.global_position.x + 3.6, me.global_position.z + 7.5, me.forward_speed)
	victim.input.throttle = 0.8
	me.input.steer = -0.15
	me.input.throttle = 0.0
	me.input.brake = 1.0
	await _wait(0.9)
	check(victim.damage.total > 0.04, "the swing hits the car alongside, %.2f" % victim.damage.total)
	equal(far.damage.total, 0.0, "well clear is safe")
	equal(me.damage.total, 0.0, "it never hurts its owner on the chain")
	await _tap(me)
	check(me.weapon == null and not ball.held, "fire again lets go")
	await _wait(WreckingBall.ROLL_SECONDS + 0.1)
	check(not is_instance_valid(ball), "a loose ball does not stay for ever")
	await _clean_up()


func test_magnet() -> void:
	await _set_up()
	var me := _car(0, 0, 0)
	var ahead := _car(1, 0, -16)
	var aside := _car(2, 7, -16)
	_arm(me, &"magnet")
	await _tap(me)
	await _wait(3.0)
	var bare := ahead.damage.total
	check(bare > 0.02, "two scraps from the verge do a little, %.2f" % bare)
	equal(aside.damage.total, 0.0, "out of its line is safe")
	check(me.weapon == null, "one throw each")
	# Now with litter about.
	for n in get_tree().get_nodes_in_group(&"magnetic"):
		n.queue_free()
	ahead.damage.reset()
	ahead.place(Transform3D(Basis.IDENTITY, Vector3(0, 0.05, -16)))
	for i in 3:
		var l := Litter.create(&"chunk_a", 60.0, 0.10)
		world.add_child(l)
		l.global_position = Vector3(4 - i * 4, 0.6, 4)
	await _wait(0.1)
	_arm(me, &"magnet")
	await _tap(me)
	await _wait(3.0)
	check(ahead.damage.total > bare + 0.08, "litter makes it worse, %.2f" % ahead.damage.total)
	check(ahead.damage.total < 0.6, "but one throw is no knockout")
	# It takes lit dynamite too, and tears off a panel that hangs loose.
	var stick := DynamiteStick.new()
	stick.owner_player = 3
	world.add_child(stick)
	stick.global_position = Vector3(1, 0.4, 5)
	_arm(me, &"magnet")
	await _tap(me)
	await _wait(0.6)
	await _tap(me)
	check(is_instance_valid(stick) and stick.owner_player == 0, "lit dynamite changes hands")
	await _wait(0.4)
	check(not is_instance_valid(stick) or stick.global_position.z < -8.0, "and flies forward")
	await _clean_up()


func test_wet_cement() -> void:
	await _set_up()
	var me := _car(0, 0, 0)
	_arm(me, &"wet_cement")
	await _tap(me)
	var patch: CementPatch = get_tree().get_first_node_in_group(&"cement")
	check(patch.is_in_group(&"bot_avoid"), "bots are told to go round")
	me.place(Transform3D(Basis.IDENTITY, Vector3(0, 0.05, -60)))
	var through := _car(1, 0, patch.global_position.z + 20, 26.0)
	var round_it := _car(2, 4.6, patch.global_position.z + 20, 26.0)
	for c: Car in [through, round_it]:
		c.input.throttle = 0.6
	await _wait(1.1)
	var lost := round_it.forward_speed - through.forward_speed
	print("    cement costs %.1f m/s" % lost)
	check(lost > 5.0 and lost < 16.0, "it costs %.1f m/s" % lost)
	check(through.damage.total == 0.0, "but does no harm")
	Bus.round_started.emit(2, false)
	check(patch.is_set and not patch.is_in_group(&"bot_avoid"), "set by the next round")
	check(patch.is_in_group(&"keep"), "and there until the match ends")
	await _drive_over(patch.global_position, "bump")
	await _clean_up()


func test_road_dent_can_be_driven() -> void:
	await _set_up()
	RoadDent.blast(world, Vector3(0, 0.2, 0))
	await _wait(0.1)
	await _drive_over(Vector3.ZERO, "dent")
	for i in RoadDent.MOST + 6:
		RoadDent.blast(world, Vector3(20 + i * 5, 0.2, 0))
	await _wait(0.1)
	equal(get_tree().get_nodes_in_group(&"road_dent").size(), RoadDent.MOST, "old dents make room")
	await _clean_up()


## Every car at full speed, dead centre and with one side on it.
func _drive_over(at: Vector3, what: String) -> void:
	for spec in CarSpec.ids():
		for off: float in [0.0, 1.0]:
			var c := _car(3, at.x + off, at.z + 9.0, 29.0, spec)
			c.input.throttle = 1.0
			var high := 0.0
			for i in 50:
				await get_tree().physics_frame
				high = maxf(high, c.global_position.y)
			check(c.global_position.z < at.z - 9.0 and c.forward_speed > 24.0, "%s keeps its pace over a %s" % [spec, what])
			var straight := absf(c.global_position.x - at.x - off) < 1.0 and c.global_basis.y.y > 0.97
			check(straight, "%s stays straight over a %s" % [spec, what])
			check(high < 0.45, "%s is not launched by a %s, %.2f m" % [spec, what, high])
			equal(c.damage.total, 0.0, "a %s does not hurt" % what)
			c.queue_free()
			await get_tree().physics_frame


func test_breaker() -> void:
	await _set_up()
	var me := _car(0, 0, 0)
	var near := _car(1, 0, -6.0)
	var beside := _car(2, 2.6, -3.0)
	_arm(me, &"breaker")
	await _tap(me)
	await _wait(0.5)
	check(near.damage.total > 0.35 and near.damage.total < 0.5, "one big blow, %.2f" % near.damage.total)
	check(near.linear_velocity.z < -4.0, "that sends it off at %.1f m/s" % -near.linear_velocity.z)
	equal(beside.damage.total, 0.0, "keeping to the side works")
	check(me.weapon == null, "one blow each")
	var away := _car(3, 0, -7.6 + me.global_position.z)
	near.place(Transform3D(Basis.IDENTITY, Vector3(40, 0.05, 0)))
	_arm(me, &"breaker")
	await _tap(me)
	await _wait(0.6)
	equal(away.damage.total, 0.0, "out of reach is safe")
	await _clean_up()


func test_shielded_cars_are_left_alone() -> void:
	await _set_up()
	var c := _car(0, 0, 0)
	c.shield = 1.0
	Blow.strike(c, c.global_position, Vector3.FORWARD, 0.5, Vector3.FORWARD * 10.0, 1.0, 1)
	await _wait(0.05)
	check(c.damage.total == 0.0 and c.linear_velocity.length() < 1.0, "no blow just after a reset")
	await _clean_up()


func test_pickups_offer_every_weapon() -> void:
	var m := await make_match(3)
	var seen := {}
	var spots := get_tree().get_nodes_in_group(&"pickups")
	for i in spots.size():
		seen[spots[i].offer] = true
		if i % 3 == 2:
			var row := {spots[i].offer: 1, spots[i - 1].offer: 1, spots[i - 2].offer: 1}
			equal(row.size(), 3, "three kinds in a row")
	check(seen.size() >= mini(spots.size(), 12), "%d kinds on the map" % seen.size())
	await drop_match(m)


## The same start twice: a bot with an armed car on its tail leaves that lane.
func test_bots_leave_the_lane_of_an_armed_car() -> void:
	for id: StringName in [&"breaker", &"rivet_gun"]:
		var picks := []
		for armed: bool in [false, true]:
			var m := await make_match(5, 0, 2, &"old_town", false)
			m.set_physics_process(false)
			for i in 2:
				var c := m.cars[i]
				c.start_fresh(m.map.road_transform(m.map.start_s + 24.0 - i * 10.0, 0.0))
				c.spot = m.map.routes.locate(c.global_position, m.map.start_s, 0)
				c.race_s = 24.0 - i * 10.0
				c.linear_velocity = c.forward() * 26.0
			for i: int in [2, 3]:
				m.cars[i].out = true
			var chaser := m.cars[1]
			if armed:
				chaser.weapon = Weapon.create(id, chaser, m.world)
			await _wait(0.05)
			var bot: BotDriver = m.drivers[0]
			bot._lateral = 0.0
			bot._choose_lateral(0, [chaser] as Array[Car], m.cars[0].forward_speed)
			picks.append(absf(bot._lateral))
			if armed:
				var warning := get_tree().get_nodes_in_group(&"bot_avoid").filter(
					func(n: Node) -> bool: return n is LaneWarning)
				equal(warning.size(), 1, "one warning for the %s" % id)
				equal(warning[0].get_meta(&"avoid_only"), 0, "meant for the car in front alone")
				chaser.weapon = null
				await _wait(0.05)
				check(not is_instance_valid(warning[0]), "the warning goes with the weapon")
			await drop_match(m)
		check(picks[1] > picks[0] + 0.9, "%s: moves over, %.1f m against %.1f" % [id, picks[1], picks[0]])


func test_road_saw() -> void:
	await _set_up()
	var me := _car(0, 0, 0)
	var ahead := _car(1, 0, -16)
	var aside := _car(2, 3.2, -16)
	_arm(me, &"road_saw")
	await _tap(me)
	await _wait(1.0)
	check(ahead.damage.total > 0.1 and ahead.damage.total < 0.35, "it cuts the car ahead, %.2f" % ahead.damage.total)
	equal(aside.damage.total, 0.0, "a change of lane is enough")
	# It comes back off a wall, to whoever threw it.
	ahead.place(Transform3D(Basis.IDENTITY, Vector3(40, 0.05, 0)))
	me.place(Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 0)))
	me.damage.reset()
	await _wall(-20.0)
	await _tap(me)
	await _wait(2.0)
	check(me.damage.total > 0.1, "and its owner is not safe from it, %.2f" % me.damage.total)
	await _wait(SawDisc.SECONDS)
	check(not world.get_children().any(func(n: Node) -> bool: return n is SawDisc), "no disc rolls for ever")
	await _clean_up()


func test_tow_hook() -> void:
	await _set_up()
	var me := _car(0, 0, 0, 20.0)
	var ahead := _car(1, 0, -15, 24.0)
	var aside := _car(2, 3.4, -13, 24.0)
	for c: Car in [me, ahead, aside]:
		c.input.throttle = 0.6
	_arm(me, &"tow_hook")
	await _tap(me)
	await _wait(0.6)
	var line: TowLine = me.weapon.line
	check(line.target == ahead, "it takes the car in line")
	await _wait(0.4)
	var pace := [me.forward_speed, ahead.forward_speed]
	check(pace[0] > pace[1] + 3.0, "it hauls: %.0f against %.0f" % pace)
	equal(aside.damage.total, 0.0, "the car beside is left alone")
	var before := ahead.forward_speed
	await _tap(me)
	await _wait(0.05)
	check(ahead.forward_speed < before - 3.0, "a yank throws it back")
	check(me.weapon == null, "and lets go")
	# Someone cuts across the cable.
	ahead.damage.reset()
	me.place(Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 100)))
	ahead.place(Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 82)))
	aside.place(Transform3D(Basis.IDENTITY, Vector3(30, 0.05, 90)))
	for c: Car in [me, ahead, aside]:
		c.input.clear()
	_arm(me, &"tow_hook")
	await _tap(me)
	await _wait(0.45)
	check(me.weapon.line.target == ahead, "hooked again")
	aside.place(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0, 0.05, 90)))
	await _wait(0.2)
	check(me.weapon == null, "a car across the line cuts it")
	await _clean_up()


func test_thumper() -> void:
	await _set_up()
	var me := _car(0, 0, 0)
	var near := _car(1, 3.0, 0)
	var far := _car(2, 12.0, 0)
	var above := _car(3, -3.0, 0)
	await _wait(0.3)
	above.place(Transform3D(Basis.IDENTITY, Vector3(-3.0, 1.6, 0)))
	_arm(me, &"thumper")
	await _tap(me)
	await _wait(0.12)
	above.place(Transform3D(Basis.IDENTITY, Vector3(-3.0, 1.6, 0)))
	await _wait(0.2)
	check(near.damage.total > 0.08 and near.damage.total < 0.2, "the shock hurts, %.2f" % near.damage.total)
	check(near.linear_velocity.x > 3.0, "and throws it clear, %.1f m/s" % near.linear_velocity.x)
	equal(far.damage.total, 0.0, "a few lengths away is safe")
	equal(above.damage.total, 0.0, "so is the air")
	equal(me.damage.total, 0.0, "it does its owner no harm")
	await _clean_up()


func test_tipper() -> void:
	await _set_up()
	var costs := {}
	for spec: StringName in [&"muscle", &"buggy"]:
		var me := _car(0, 0, 0)
		_arm(me, &"tipper")
		await _tap(me)
		await _wait(1.0)
		var heap: Node3D = get_tree().get_first_node_in_group(&"bot_avoid")
		check(heap is BlockHeap, "bots are told to go round")
		me.place(Transform3D(Basis.IDENTITY, Vector3(0, 0.05, -80)))
		var through := _car(1, 0, heap.global_position.z + 18, 26.0, spec)
		var past := _car(2, 4.4, heap.global_position.z + 18, 26.0, spec)
		through.input.throttle = 0.6
		past.input.throttle = 0.6
		await _wait(1.2)
		costs[spec] = [past.forward_speed - through.forward_speed, through.damage.total]
		equal(past.damage.total, 0.0, "going round works")
		check(through.global_basis.y.y > 0.9, "nobody is turned over")
		for n in world.get_children() + [me, through, past]:
			n.queue_free()
		await _wait(0.05)
	print("    blocks cost %s" % costs)
	check(costs[&"muscle"][0] > 2.0 and costs[&"muscle"][1] > 0.03, "blocks trip a car")
	check(costs[&"buggy"][1] < costs[&"muscle"][1], "the buggy climbs them better")
	await _clean_up()


func test_crash_cage() -> void:
	await _set_up()
	var me := _car(0, 0, 0)
	_arm(me, &"crash_cage")
	await _tap(me)
	Blow.strike(me, me.global_position, Vector3.FORWARD, 0.4, Vector3.ZERO, 0.0, 1)
	equal(me.damage.total, 0.0, "it takes a breaker's blow")
	for i in 4:
		Blow.strike(me, me.global_position, Vector3.FORWARD, 0.05, Vector3.ZERO, 0.0, 1)
	check(me.damage.total > 0.0, "but it wears out")
	await _wait(0.1)
	check(me.weapon == null, "and drops off")
	_arm(me, &"crash_cage")
	await _tap(me)
	me.damage.reset()
	var rammer := _car(1, 0, 12, 26.0)
	rammer.input.throttle = 1.0
	await _wait(0.8)
	check(me.damage.total > 0.02, "it does not stop a ram, %.2f" % me.damage.total)
	await _wait(8.0)
	check(me.weapon == null, "it does not last")
	await _clean_up()


func test_girder() -> void:
	await _set_up()
	var me := _car(0, 0, 0, 20.0)
	var beside := _car(1, 3.3, 0, 20.0)
	var behind := _car(2, 0, 6.5, 20.0)
	var ahead := _car(3, 1.5, -6.5, 20.0)
	for c: Car in [me, beside, behind, ahead]:
		c.input.throttle = 0.5
	_arm(me, &"girder")
	await _tap(me)
	await _wait(0.5)
	check(beside.damage.total > 0.05, "it hits the car alongside, %.2f" % beside.damage.total)
	var gap := beside.global_position.x - me.global_position.x
	check(gap > 3.6, "and shoves it away, to %.1f m" % gap)
	equal(behind.damage.total + ahead.damage.total, 0.0, "in front and behind are safe")
	check(me.weapon != null and me.weapon.has_arm(0) and me.weapon.has_arm(1), "one hit does not break it")
	for c: Car in [beside, behind, ahead]:
		c.place(Transform3D(Basis.IDENTITY, Vector3(60 + c.player * 10, 0.05, 0)))
	var post := StaticBody3D.new()
	post.collision_layer = Car.LAYER_SCENERY
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.5, 6, 3)
	shape.shape = box
	post.add_child(shape)
	stage.add_child(post)
	post.global_position = Vector3(me.global_position.x - 2.2, 3, me.global_position.z - 12.0)
	await _wait(0.9)
	check(me.weapon != null and not me.weapon.has_arm(0) and me.weapon.has_arm(1), "a post takes one arm off")
	equal(get_tree().get_nodes_in_group(&"litter").size(), 1, "the arm is left for a magnet")
	await _clean_up()
