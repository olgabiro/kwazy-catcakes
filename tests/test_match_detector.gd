extends TestCase

## Unit tests for MatchDetector: runs, shapes, forced clears, and helpers.

func run() -> void:
	_test_empty()
	_test_line_runs()
	_test_gaps_and_types()
	_test_intersections()
	_test_forced_and_dedup()
	_test_would_create_match_at()

func _matrix(rows: Array[String]) -> Array:
	# Each row is a comma-separated list of ints; rows are y, output is [x][y].
	var width: int = rows[0].split(",").size()
	var out: Array = []
	for x in range(width):
		out.append([])
		for y in range(rows.size()):
			var vals := rows[y].split(",")
			out[x].append(int(vals[x]))
	return out

func _test_empty() -> void:
	check(MatchDetector.find_matches([]).is_empty(), "empty matrix has no matches")
	check(MatchDetector.find_matches(_matrix(["0,1,2", "1,2,0", "2,0,1"])).is_empty(), "no runs of 3")

func _test_line_runs() -> void:
	var groups := MatchDetector.find_matches(_matrix([
		"0,0,0,1,2",
		"1,2,3,4,0",
		"2,3,4,0,1",
		"3,4,0,1,2"
	]))
	check(groups.size() == 1, "one horizontal run detected")
	var g: MatchDetector.MatchGroup = groups[0]
	check(g.type == 0 and g.max_run == 3, "horizontal run has type 0 and length 3")
	check(g.shape == MatchDetector.Shape.LINE and g.orientation == MatchDetector.Orientation.HORIZONTAL, "horizontal run classified as LINE/HORIZONTAL")
	check(g.cells == [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)], "horizontal run cells match positions")

	var vertical := MatchDetector.find_matches(_matrix([
		"2,0,3",
		"2,1,4",
		"2,3,4",
		"2,4,5"
	]))
	check(vertical.size() == 1, "one vertical run detected")
	check(vertical[0].shape == MatchDetector.Shape.LINE and vertical[0].orientation == MatchDetector.Orientation.VERTICAL and vertical[0].max_run == 4, "vertical run classified as LINE/VERTICAL length 4")

	var five := MatchDetector.find_matches(_matrix(["3,3,3,3,3"]))
	check(five.size() == 1 and five[0].max_run == 5, "five-in-a-row reported as max_run 5")

func _test_gaps_and_types() -> void:
	# An empty cell must break a run rather than bridge it.
	var gapped := MatchDetector.find_matches(_matrix([
		"0,0,0,-1,0,0,0"
	]))
	check(gapped.size() == 2, "empty cell splits runs into two groups")
	check(MatchDetector.clear_positions(gapped).size() == 6, "two three-cell runs clear six distinct cells")

	# Adjacent parallel runs of different types stay separate.
	var parallel := MatchDetector.find_matches(_matrix([
		"0,0,0",
		"1,1,1",
		"2,2,2"
	]))
	check(parallel.size() == 3, "parallel runs of different types are separate groups")

func _test_intersections() -> void:
	# T: horizontal at y=1, vertical starting at (1,1) and going down.
	var t_shape := MatchDetector.find_matches(_matrix([
		"1,4,2",
		"0,0,0",
		"5,0,6",
		"7,0,8"
	]))
	check(t_shape.size() == 1, "intersecting runs merge into one group")
	check(t_shape[0].shape == MatchDetector.Shape.T, "intersection classified as T")
	check(t_shape[0].orientation == MatchDetector.Orientation.ANY, "merged group has ANY orientation")
	check(t_shape[0].cells.size() == 5 and t_shape[0].max_run == 3, "T group has 5 unique cells and max_run 3")

	# L: horizontal x=0..2 y=2, vertical x=0 y=0..2.
	var l_shape := MatchDetector.find_matches(_matrix([
		"0,5,6",
		"0,7,8",
		"0,0,0"
	]))
	check(l_shape.size() == 1 and l_shape[0].shape == MatchDetector.Shape.L, "corner intersection classified as L")

	# PLUS: horizontal x=0..2 y=1, vertical x=1 y=0..2.
	var plus_shape := MatchDetector.find_matches(_matrix([
		"5,0,6",
		"0,0,0",
		"7,0,8"
	]))
	check(plus_shape.size() == 1 and plus_shape[0].shape == MatchDetector.Shape.PLUS, "four-arm intersection classified as PLUS")
	check(plus_shape[0].cells.size() == 5, "PLUS group has 5 unique cells")

func _test_forced_and_dedup() -> void:
	var groups := MatchDetector.find_matches(_matrix(["0,0,0,1"]), [Vector2i(0, 0), Vector2i(3, 0)])
	check(groups.size() == 2, "forced clears produce a separate group")
	check(groups[1].shape == MatchDetector.Shape.FORCED, "forced group has FORCED shape")
	var positions := MatchDetector.clear_positions(groups)
	check(positions == [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)], "clear_positions dedupes and sorts by row")
	check(MatchDetector.unique_positions([Vector2i(2, 1), Vector2i(0, 0), Vector2i(2, 1)]).size() == 2, "unique_positions removes duplicates")

func _test_would_create_match_at() -> void:
	var types := _matrix([
		"0,0,-1,1",
		"0,5,3,4",
		"0,1,2,3",
		"1,6,6,7"
	])
	check(MatchDetector.would_create_match_at(types, Vector2i(2, 0), 0), "detects horizontal 2-left setup")
	check(MatchDetector.would_create_match_at(types, Vector2i(0, 3), 0), "detects vertical 2-up setup")
	check(not MatchDetector.would_create_match_at(types, Vector2i(3, 0), 1), "no match without two same-type neighbors")
	check(not MatchDetector.would_create_match_at(types, Vector2i(2, 0), MatchDetector.EMPTY), "empty type never creates a match")
