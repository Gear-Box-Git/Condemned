class_name MatchRules
extends RefCounted
## Pure rules of a match: who is alive, who scored, who owes a demolition choice, which
## pieces are cracked or down. No nodes, no clocks and no randomness, so tests can drive it.

enum Choice { NONE, BIG, SMALL }

const PLAYERS := 4
const PIECES := 3
const CHARGES_TO_FALL := 3
const POINTS_LAST := 2
const POINTS_SECOND := 1

var points_target := 8
## Players in this match. Fewer than four when seats are left empty.
var seats: Array[int] = [0, 1, 2, 3]
var points := PackedInt32Array([0, 0, 0, 0])
var charges := PackedInt32Array([0, 0, 0])
var round_number := 0
## Players racing this round. A decider holds only the tied players.
var entrants: Array[int] = []
var alive: Array[int] = []
## Players in the order they went out this round.
var out_order: Array[int] = []
## player -> Choice still owed this round.
var pending: Dictionary = {}
var round_over := false
var is_decider := false
var match_winner := -1


func _init(target := 8, taken: Array[int] = [0, 1, 2, 3]) -> void:
	assert(taken.size() >= 2, "a match needs two cars")
	points_target = target
	seats = taken.duplicate()


func start_round() -> void:
	assert(match_winner < 0, "match already won")
	round_number += 1
	var tied := leaders()
	is_decider = points[tied[0]] >= points_target
	entrants.clear()
	if is_decider:
		entrants.append_array(tied)
	else:
		entrants.append_array(seats)
	alive = entrants.duplicate()
	out_order.clear()
	pending.clear()
	round_over = false


## Everyone knocked out in one physics tick. `progress` maps player -> race distance.
## Simultaneous knockouts rank by progress: the car furthest behind counts as out first.
func knock_out(progress: Dictionary) -> void:
	if round_over:
		return
	var batch: Array = progress.keys().filter(func(p: int) -> bool: return alive.has(p))
	batch.sort_custom(
		func(a: int, b: int) -> bool:
			if is_equal_approx(progress[a], progress[b]):
				return a < b
			return progress[a] < progress[b]
	)
	for player: int in batch:
		if alive.size() == 1:
			break
		alive.erase(player)
		out_order.append(player)
		if alive.size() > 1:
			_owe_choice(player)
	if alive.size() == 1:
		_finish_round()
		# With two or three cars the last knockout is also the first or second one out, and
		# still earns its demolition. Otherwise a two-car match would never change the map.
		if seats.size() < PLAYERS and not is_decider and match_winner < 0:
			_owe_choice(out_order.back())


func _owe_choice(player: int) -> void:
	if out_order.size() == 1:
		pending[player] = Choice.BIG if not standing_pieces().is_empty() else Choice.SMALL
	elif out_order.size() == 2:
		pending[player] = Choice.SMALL


func _finish_round() -> void:
	round_over = true
	points[alive[0]] += POINTS_LAST
	points[out_order.back()] += POINTS_SECOND
	var top := leaders()
	if points[top[0]] >= points_target and top.size() == 1:
		match_winner = top[0]


func standing_pieces() -> Array[int]:
	var out: Array[int] = []
	for i in PIECES:
		if charges[i] < CHARGES_TO_FALL:
			out.append(i)
	return out


## Returns the piece's new charge count, or -1 if the choice is not allowed.
func plant_charge(player: int, piece: int) -> int:
	if pending.get(player, Choice.NONE) != Choice.BIG:
		return -1
	if piece < 0 or piece >= PIECES or charges[piece] >= CHARGES_TO_FALL:
		return -1
	pending.erase(player)
	charges[piece] += 1
	return charges[piece]


func use_small_choice(player: int) -> bool:
	if pending.get(player, Choice.NONE) != Choice.SMALL:
		return false
	pending.erase(player)
	return true


## Bit i is set once piece i has fallen.
func fallen_mask() -> int:
	var mask := 0
	for i in PIECES:
		if charges[i] >= CHARGES_TO_FALL:
			mask |= 1 << i
	return mask


func leaders() -> Array[int]:
	var best := points[0]
	for p in points:
		best = maxi(best, p)
	var out: Array[int] = []
	for i in seats:
		if points[i] == best:
			out.append(i)
	return out
