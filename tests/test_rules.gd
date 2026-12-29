extends TestSuite


func _play(r: MatchRules, order: Array) -> void:
	r.start_round()
	for p: int in order:
		r.knock_out({p: 0.0})


func test_scoring_and_choices() -> void:
	var r := MatchRules.new()
	r.start_round()
	r.knock_out({3: 10.0})
	equal(r.pending, {3: MatchRules.Choice.BIG}, "first out gets a big piece")
	equal(r.plant_charge(2, 0), -1, "a live player cannot plant")
	equal(r.plant_charge(3, 0), 1, "charge planted")
	equal(r.plant_charge(3, 0), -1, "only once")
	r.knock_out({1: 12.0})
	equal(r.pending, {1: MatchRules.Choice.SMALL}, "second out gets a small drop")
	r.knock_out({0: 15.0})
	check(r.round_over, "round ends with one car left")
	equal(r.points, PackedInt32Array([1, 0, 2, 0]), "2 for last, 1 for second")


func test_simultaneous_rank_by_progress() -> void:
	var r := MatchRules.new()
	r.start_round()
	r.knock_out({0: 50.0, 1: 20.0, 2: 80.0, 3: 35.0})
	equal(r.out_order, [1, 3, 0] as Array[int], "furthest behind is out first")
	equal(r.alive, [2] as Array[int], "furthest ahead survives")
	equal(r.points, PackedInt32Array([1, 0, 2, 0]), "points follow progress")
	equal(r.pending[1], MatchRules.Choice.BIG, "first gets big")
	equal(r.pending[3], MatchRules.Choice.SMALL, "second gets small")


func test_third_charge_drops_and_blocks() -> void:
	var r := MatchRules.new(99)
	for i in 3:
		r.start_round()
		r.knock_out({0: 0.0})
		equal(r.plant_charge(0, 1), i + 1, "charge %d" % (i + 1))
		r.knock_out({1: 0.0})
		r.knock_out({2: 0.0})
	equal(r.fallen_mask(), 2, "B is down")
	r.start_round()
	r.knock_out({0: 0.0})
	equal(r.plant_charge(0, 1), -1, "no charge on a fallen piece")
	equal(r.standing_pieces(), [0, 2] as Array[int], "A and C still offered")


func test_small_choice_when_everything_is_down() -> void:
	var r := MatchRules.new()
	r.charges = PackedInt32Array([3, 3, 3])
	r.start_round()
	r.knock_out({0: 0.0})
	equal(r.pending[0], MatchRules.Choice.SMALL, "first out falls back to a small drop")


func test_first_to_target_wins() -> void:
	var r := MatchRules.new()
	for i in 3:
		_play(r, [3, 2, 1])
	equal(r.match_winner, -1, "6 is not enough")
	_play(r, [3, 2, 1])
	equal(r.match_winner, 0, "8 wins")


func test_tie_plays_a_decider() -> void:
	var r := MatchRules.new()
	r.points = PackedInt32Array([7, 6, 2, 0])
	_play(r, [2, 3, 0])
	equal(r.points, PackedInt32Array([8, 8, 2, 0]), "tied on 8")
	equal(r.match_winner, -1, "a tie is not a win")
	r.start_round()
	check(r.is_decider, "decider")
	equal(r.entrants, [0, 1] as Array[int], "only the tied race")
	r.knock_out({0: 0.0})
	equal(r.match_winner, 1, "decider settles it")


func test_highest_score_beats_mere_target() -> void:
	var r := MatchRules.new()
	r.points = PackedInt32Array([7, 7, 0, 0])
	_play(r, [2, 3, 0])
	equal(r.match_winner, 1, "9 beats 8")
