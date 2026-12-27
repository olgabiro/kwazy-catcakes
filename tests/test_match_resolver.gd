extends TestCase

## Unit tests for combo scoring and cat-explosion chain reactions.

func _grid_from_rows(rows: Array[String]) -> Grid:
	# "c" is a cat, "." is an empty cell, digits are desserts.
	var g := Grid.new(rows[0].length(), rows.size())
	for y in range(rows.size()):
		for x in range(rows[y].length()):
			var ch := rows[y][x]
			if ch != ".":
				g.set_cell(Vector2i(x, y), FakeCell.new(Tile.TYPE_CAT if ch == "c" else int(ch)))
	return g

func run() -> void:
	_test_combo_scoring()
	_test_cat_explosion()
	_test_below_threshold()
	_test_explosion_chain()
	_test_forced_cat_does_not_explode()

func _test_combo_scoring() -> void:
	var g := _grid_from_rows([
		"12121",
		"00030",
		"21212"
	])
	var groups := g.find_matches()
	check(groups.size() == 1 and groups[0].cells.size() == 3, "setup has one 3-cell match")
	var r1 := MatchResolver.plan(g, groups, 1)
	check(r1.positions == [Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)], "first cascade step clears only matched cells")
	check(r1.explosion_origins.is_empty() and r1.hearts_lost == 0, "dessert match costs no hearts")
	check(r1.score_gained == 30, "first cascade step scores 10 per tile")
	var r3 := MatchResolver.plan(g, groups, 3)
	check(r3.score_gained == 90, "chain depth 3 triples the score per tile")

func _test_cat_explosion() -> void:
	var g := _grid_from_rows([
		"ccc..",
		"01010",
		"10101",
		"01010"
	])
	var r := MatchResolver.plan(g, g.find_matches(), 1)
	check(r.explosion_origins == [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)], "3 cats in a row all detonate")
	check(r.hearts_lost == 1, "cat explosion costs one heart")
	check(r.positions.size() == 8, "blast clears the unique 3x3 neighborhood (8 cells)")
	check(r.positions.has(Vector2i(3, 1)), "blast includes neighbors beyond the cat run")
	check(r.score_gained == 80, "score counts all cleared blast cells")

func _test_below_threshold() -> void:
	var g := _grid_from_rows([
		"cc010",
		"01010",
		"10101"
	])
	var r := MatchResolver.plan(g, g.find_matches(), 1)
	check(r.explosion_origins.is_empty() and r.hearts_lost == 0, "fewer than 3 cats in a row does not explode")

func _test_explosion_chain() -> void:
	var g := _grid_from_rows([
		"ccc....",
		"010c010",
		"1010c20",
		"0101011"
	])
	var r := MatchResolver.plan(g, g.find_matches(), 2)
	check(r.explosion_origins == [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 1), Vector2i(4, 2)], "blast chains through cats it hits")
	check(r.positions.has(Vector2i(5, 3)), "chained blast clears its own neighbors")
	check(r.hearts_lost == 1, "a chain reaction costs one heart total")
	check(r.score_gained == r.positions.size() * 20, "combo multiplier applies to chained blast score")

func _test_forced_cat_does_not_explode() -> void:
	var g := _grid_from_rows([
		"c0c0",
		"0101",
		"1010"
	])
	(g.get_cell(Vector2i(1, 0)) as FakeCell).to_delete = true
	var r := MatchResolver.plan(g, g.find_matches(), 1)
	check(r.positions == [Vector2i(1, 0)], "forced-clear cat is removed")
	check(r.explosion_origins.is_empty() and r.hearts_lost == 0, "a scratching cat does not trigger an explosion")
