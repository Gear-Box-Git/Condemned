class_name JobRunner
extends FreeRunner
## Plays one solo job: a clock, a goal, three medals.

const TICKS_FROM := 5.0

## Set before setup() to play a job that is not in the map's folder, as the tests do.
var job: SoloJob

var _last_tick := 0


func setup(for_config: GameConfig) -> void:
	if job == null:
		job = Jobs.for_map(for_config.map_id)
	assert(job != null, "%s has no solo job" % for_config.map_id)
	var c := Modes.solo(for_config, job.rivals)
	c.bot_skill = job.rival_skill
	c.weapons_enabled = job.weapon_crates
	pack_aid = false
	leash = 75.0 if job.rivals_rejoin else 0.0
	super(c)
	people = [cars[0]] as Array[Car]
	Bus.car_hit.connect(_on_car_hit)


func _begin_round() -> void:
	super()
	cars[0].softness = job.softness
	job.begin(self)
	for p in range(1, 4):
		if config.is_bot(p):
			var d := job.rival_driver(cars[p])
			if d:
				drivers[p] = d


## Jobs may call for standing about, turning round and ramming things, so the player is
## only reset when truly stuck.
func _help_out(dt: float) -> void:
	_idle[0] = 0.0
	_wrong[0] = 0.0
	super(dt)


func _tick_racing(dt: float) -> void:
	if job.always_armed != &"" and cars[0].weapon == null and not cars[0].out:
		cars[0].weapon = Weapon.create(job.always_armed, cars[0], world)
	super(dt)
	job.tick(dt)
	_tick_clock()
	if job.state != SoloJob.State.RUNNING:
		_finish()


func _tick_clock() -> void:
	if job.time_limit <= 0.0 or job.state != SoloJob.State.RUNNING:
		return
	var left := ceili(job.time_limit - job.elapsed)
	if left <= TICKS_FROM and left != _last_tick:
		_last_tick = left
		Sfx.play(&"tick")


func _on_out(c: Car, cause: StringName) -> void:
	if c != cars[0] or job._on_player_out(cause):
		super(c, cause)


func _on_car_hit(c: Car, _at: Vector3, strength: float) -> void:
	if c == cars[0] and phase == Phase.RACING:
		job._on_hit(strength)


## Saves the medal. Called once, by the parent, when play is over.
func result() -> Dictionary:
	var out := super()
	var map_id := config.map_id
	var done := job.state == SoloJob.State.DONE
	var score := job.score()
	var medal := job.medal_for(score) if done else 0
	var before := Saves.medal_total()
	var improved: bool = done and Saves.record_job(map_id, medal, score, job.lower_is_better)
	var lines: Array[String] = []
	if done:
		lines.append("%s: %s" % [SoloJob.MEDALS[medal], job.score_text(score)])
	else:
		lines.append(job.why)
	if medal > 0:
		Sfx.play(&"medal", Vector3.INF, [0.0, 0.6, 0.8, 1.0][medal])
	else:
		Sfx.play(&"job_failed")
	if medal < 3:
		lines.append("%s at %s" % [SoloJob.MEDALS[medal + 1], job.score_text(job.targets[medal])])
	out.merge({
		"winner": 0 if medal > 0 else -1, "medal": medal, "score": score, "done": done,
		"best": Saves.best(map_id), "improved": improved, "lines": lines,
		"unlocked": Looks.unlocked_between(before, Saves.medal_total())
	}, true)
	return out
