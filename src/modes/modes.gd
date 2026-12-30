class_name Modes
extends RefCounted
## Turns a GameConfig into something playable.

const PARTY := &"party"
const CUP := &"cup"
const JOB := &"job"
const PRACTICE := &"practice"
const TUTORIAL := &"tutorial"
const IDS: Array[StringName] = [PARTY, CUP, JOB, PRACTICE, TUTORIAL]

## What a party match may be set to.
const POINT_TARGETS: Array[int] = [4, 8, 12, 16]
const SKILLS: Array[String] = ["Easy", "Normal", "Hard"]
const TUTORIAL_MAP := &"old_town"


## The runner for this mode, not yet in the tree. Add it, then call setup(config).
static func create_runner(config: GameConfig) -> MatchRunner:
	if Net.is_guest():
		return GuestRunner.new()
	match config.mode:
		JOB:
			return JobRunner.new()
		PRACTICE:
			return PracticeRunner.new()
		TUTORIAL:
			return TutorialRunner.new()
	return MatchRunner.new()


## Jobs and the tutorial choose their own rivals and take one person: the first human seat.
static func solo(config: GameConfig, bots: int) -> GameConfig:
	var c := config.copy()
	var people := c.humans()
	if not people.is_empty():
		c.devices[0] = config.devices[people[0]]
		c.cars[0] = config.cars[people[0]]
		c.looks[0] = config.looks[people[0]].duplicate()
	for p in range(1, 4):
		c.devices[p] = GameConfig.DEVICE_BOT if p <= bots else GameConfig.DEVICE_EMPTY
	return c
