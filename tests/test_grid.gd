extends TestCase

## Unit tests for Grid data operations using lightweight fake cells (no nodes).

class FakeCell extends RefCounted:
	var type: int
	var to_delete := false
	var grid_pos: Vector2i

	func _init(p_type: int) -> void:
		type = p_type

func _fill(g: Grid, rows: Array) -> void:
	# Row-major literal layout: rows[y][x].
	for y in range(g.rows):
		for x in range(g.cols):
			var t: int = rows[y][x]
			if t != MatchDetector.EMPTY:
				g.set_cell(Vector2i(x, y), FakeCell.new(t))

func run() -> void:
	_test_bounds_and_access()
	_test_swap_and_matrix()
	_test_clear_and_forced()
	_test_collapse_and_refill()

func _test_bounds_and_access() -> void:
	var g := Grid.new(3, 2)
	check(g.in_bounds(Vector2i(0, 0)) and g.in_bounds(Vector2i(2, 1)), "in_bounds accepts valid positions")
	check(not g.in_bounds(Vector2i(-1, 0)) and not g.in_bounds(Vector2i(3, 2)), "in_bounds rejects out-of-range positions")
	var c := FakeCell.new(2)
	g.set_cell(Vector2i(1, 1), c)
	check(g.get_cell(Vector2i(1, 1)) == c, "set_cell/get_cell round-trip")
	check(g.get_cell(Vector2i(-1, 0)) == null, "get_cell outside bounds returns null")

func _test_swap_and_matrix() -> void:
	var g := Grid.new(3, 1)
	_fill(g, [[0, 1, MatchDetector.EMPTY]])
	g.swap(Vector2i(0, 0), Vector2i(1, 0))
	var matrix := g.type_matrix()
	check(matrix[0][0] == 1 and matrix[1][0] == 0 and matrix[2][0] == -1, "swap exchanges cells and preserves gaps in type_matrix")
	g.swap(Vector2i(0, 0), Vector2i(1, 0))
	check(g.type_matrix()[0][0] == 0 and g.type_matrix()[1][0] == 1, "swapping back restores original cells")
	var setup := Grid.new(3, 1)
	_fill(setup, [[0, 0, MatchDetector.EMPTY]])
	check(setup.would_create_match_at(Vector2i(2, 0), 0), "grid delegates would_create_match_at to MatchDetector")

func _test_clear_and_forced() -> void:
	var g := Grid.new(3, 2)
	_fill(g, [
		[0, 1, 2],
		[0, 1, 2]
	])
	(g.get_cell(Vector2i(2, 1)) as FakeCell).to_delete = true
	check(g.forced_clear_positions() == [Vector2i(2, 1)], "forced_clear_positions finds to_delete cells")
	var groups := g.find_matches()
	check(groups.size() == 1, "find_matches returns one forced-clear group on a match-free grid")
	check(groups[0].shape == MatchDetector.Shape.FORCED, "forced-clear group has FORCED shape")

	var removed := g.clear([Vector2i(0, 0), Vector2i(0, 0), Vector2i(2, 1)])
	check(removed.size() == 2, "clear dedupes positions and removes only occupied cells")
	check(g.get_cell(Vector2i(0, 0)) == null and g.get_cell(Vector2i(2, 1)) == null, "cleared cells are null")
	check(g.empty_positions() == [Vector2i(0, 0), Vector2i(2, 1)], "empty_positions lists cleared cells")

func _test_collapse_and_refill() -> void:
	var g := Grid.new(3, 4)
	_fill(g, [
		[0, 1, 6],
		[MatchDetector.EMPTY, 2, 7],
		[MatchDetector.EMPTY, MatchDetector.EMPTY, 8],
		[4, 5, 9]
	])
	var top_left: FakeCell = g.get_cell(Vector2i(0, 0))
	var mid_right: FakeCell = g.get_cell(Vector2i(1, 1))
	var moves := g.collapse()
	check(moves.size() == 3, "collapse reports three falling cells")
	check(g.get_cell(Vector2i(0, 2)) == top_left, "top-left cell falls to lowest free slot")
	check(g.get_cell(Vector2i(1, 2)) == mid_right, "middle-right cell lands on top of bottom cell")
	check(g.type_matrix() == [[-1, -1, 0, 4], [-1, 1, 2, 5], [6, 7, 8, 9]], "collapse preserves column order")
	check(g.empty_positions() == [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1)], "empty_positions returns top gaps in row order")

	# Refill the gaps and verify a vertical match is detected.
	for p in g.empty_positions():
		g.set_cell(p, FakeCell.new(0 if p.x == 0 else 9))
	var groups := g.find_matches()
	check(groups.size() == 1 and groups[0].cells.size() == 3, "refilled matrix exposes a vertical match group")
