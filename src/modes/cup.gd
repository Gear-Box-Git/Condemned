class_name Cup
extends RefCounted
## Four maps, one table. Holds no nodes: ask for next_config(), play it, hand back the
## result, repeat until is_over().

const MAPS := 4
## Cup points for finishing a match first, second, third and fourth.
const AWARDS: Array[int] = [5, 3, 2, 0]

var maps: Array[StringName] = []
var base: GameConfig
var table := PackedInt32Array([0, 0, 0, 0])
var wins := PackedInt32Array([0, 0, 0, 0])
var round_points := PackedInt32Array([0, 0, 0, 0])
## Results so far, in order.
var played: Array[Dictionary] = []


func _init(map_ids: Array[StringName], config: GameConfig) -> void:
	assert(map_ids.size() == MAPS, "a cup is four maps")
	maps = map_ids.duplicate()
	base = config.copy()
	base.mode = &"cup"


## Four different maps where there are enough, chosen by seed.
static func draw_maps(seed_value: int) -> Array[StringName]:
	var pool: Array[StringName] = GameMap.IDS.filter(GameMap.exists)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var out: Array[StringName] = []
	var left := pool.duplicate()
	while out.size() < MAPS and not pool.is_empty():
		if left.is_empty():
			left = pool.duplicate()
		var pick := rng.randi() % left.size()
		out.append(left[pick])
		left.remove_at(pick)
	return out


func match_number() -> int:
	return played.size() + 1


func is_over() -> bool:
	return played.size() >= MAPS


func next_config() -> GameConfig:
	assert(not is_over(), "the cup is finished")
	var c := base.copy()
	c.map_id = maps[played.size()]
	c.match_seed = base.match_seed + played.size() * 101
	return c


## Level players share the better place and its points.
func record(result: Dictionary) -> void:
	assert(not is_over(), "the cup is finished")
	var points: PackedInt32Array = result.points
	var seats := base.seats()
	for p in seats:
		var place := 0
		for other in seats:
			if other == result.winner and p != other:
				place += 1
			elif p != result.winner and points[other] > points[p]:
				place += 1
		table[p] += AWARDS[place]
		round_points[p] += points[p]
	wins[result.winner] += 1
	played.append(result)


## Seats from first to last: cup points, then matches won, then points from rounds.
func standings() -> Array[int]:
	var order := base.seats()
	order.sort_custom(
		func(a: int, b: int) -> bool:
			var ka := _rank(a)
			var kb := _rank(b)
			return a < b if ka == kb else ka > kb
	)
	return order


## Usually one player. Two only if they are level on all three counts.
func champions() -> Array[int]:
	var order := standings()
	return order.filter(func(p: int) -> bool: return _rank(p) == _rank(order[0]))


func _rank(p: int) -> Array:
	return [table[p], wins[p], round_points[p]]
