extends RefCounted
class_name MatchDetector

## Pure match detection for a 2D matrix of tile types ([x][y] -> int, EMPTY for gaps).
## Groups intersecting runs of the same type so future features (combos, power-ups,
## chain reactions) can inspect length, orientation, and shape without touching nodes.

const EMPTY := -1
const MIN_MATCH := 3

enum Orientation { HORIZONTAL, VERTICAL, ANY }
enum Shape { LINE, T, L, PLUS, FORCED }

class MatchGroup extends RefCounted:
	var cells: Array[Vector2i] = []
	var type: int = EMPTY
	var shape: int = Shape.LINE
	var orientation: int = Orientation.ANY
	var max_run: int = 0

	func _init(p_cells: Array[Vector2i] = [], p_type: int = EMPTY, p_shape: int = Shape.LINE, p_orientation: int = Orientation.ANY, p_max_run: int = 0) -> void:
		cells = p_cells
		type = p_type
		shape = p_shape
		orientation = p_orientation
		max_run = p_max_run

static func find_matches(types: Array, forced_clear: Array[Vector2i] = []) -> Array[MatchGroup]:
	var groups: Array[MatchGroup] = []
	var cols := types.size()
	if cols == 0:
		return _with_forced(groups, forced_clear)
	var rows: int = (types[0] as Array).size()
	var runs: Array = []

	# Collect horizontal runs of >= MIN_MATCH equal, non-empty types.
	for y in range(rows):
		var run_type := EMPTY
		var run_start := 0
		var run_len := 0
		for x in range(cols + 1):
			var tp: int = EMPTY if x == cols else int(types[x][y])
			if tp != EMPTY and tp == run_type:
				run_len += 1
			else:
				if run_len >= MIN_MATCH:
					var cells: Array[Vector2i] = []
					for rx in range(run_start, run_start + run_len):
						cells.append(Vector2i(rx, y))
					runs.append({"cells": cells, "type": run_type, "orientation": Orientation.HORIZONTAL})
				run_type = tp
				run_start = x
				run_len = 1 if tp != EMPTY else 0

	# Collect vertical runs the same way.
	for x in range(cols):
		var run_type := EMPTY
		var run_start := 0
		var run_len := 0
		for y in range(rows + 1):
			var tp: int = EMPTY if y == rows else int(types[x][y])
			if tp != EMPTY and tp == run_type:
				run_len += 1
			else:
				if run_len >= MIN_MATCH:
					var cells: Array[Vector2i] = []
					for ry in range(run_start, run_start + run_len):
						cells.append(Vector2i(x, ry))
					runs.append({"cells": cells, "type": run_type, "orientation": Orientation.VERTICAL})
				run_type = tp
				run_start = y
				run_len = 1 if tp != EMPTY else 0

	# Union runs that intersect at the same cell with the same type.
	var parent: Array[int] = []
	for i in range(runs.size()):
		parent.append(i)
	var cell_runs: Dictionary = {}
	for i in range(runs.size()):
		for cell in runs[i]["cells"]:
			var key := str(cell)
			if not cell_runs.has(key):
				cell_runs[key] = []
			cell_runs[key].append(i)
	for indices in cell_runs.values():
		for i in range(indices.size()):
			for j in range(i + 1, indices.size()):
				var ri: int = indices[i]
				var rj: int = indices[j]
				if runs[ri]["type"] == runs[rj]["type"]:
					_union(parent, ri, rj)

	# Build one MatchGroup per connected component of runs.
	var components: Dictionary = {}
	for i in range(runs.size()):
		var root := _find(parent, i)
		if not components.has(root):
			components[root] = []
		components[root].append(runs[i])
	for comp in components.values():
		groups.append(_build_group(comp))
	return _with_forced(groups, forced_clear)

static func clear_positions(groups: Array) -> Array[Vector2i]:
	var positions: Array[Vector2i] = []
	for group in groups:
		positions.append_array(group.cells)
	return unique_positions(positions)

static func unique_positions(positions: Array[Vector2i]) -> Array[Vector2i]:
	var seen: Dictionary = {}
	for p in positions:
		seen[str(p)] = p
	var out: Array[Vector2i] = []
	for v in seen.values():
		out.append(v as Vector2i)
	out.sort_custom(_less_by_row)
	return out

static func would_create_match_at(types: Array, pos: Vector2i, type: int) -> bool:
	if type == EMPTY:
		return false
	if pos.x >= 2 and types[pos.x - 1][pos.y] == type and types[pos.x - 2][pos.y] == type:
		return true
	if pos.y >= 2 and types[pos.x][pos.y - 1] == type and types[pos.x][pos.y - 2] == type:
		return true
	return false

static func _with_forced(groups: Array[MatchGroup], forced_clear: Array[Vector2i]) -> Array[MatchGroup]:
	if not forced_clear.is_empty():
		groups.append(MatchGroup.new(unique_positions(forced_clear), EMPTY, Shape.FORCED))
	return groups

static func _build_group(runs: Array) -> MatchGroup:
	var all_cells: Array[Vector2i] = []
	var max_run := 0
	var orientations: Dictionary = {}
	for run in runs:
		all_cells.append_array(run["cells"])
		max_run = maxi(max_run, run["cells"].size())
		orientations[run["orientation"]] = true
	var cells := unique_positions(all_cells)
	var orientation: int = Orientation.ANY
	if orientations.size() == 1:
		orientation = runs[0]["orientation"]
	var shape: int = Shape.LINE
	if orientations.size() > 1:
		shape = _classify_intersection(cells)
	return MatchGroup.new(cells, int(runs[0]["type"]), shape, orientation, max_run)

# Intersecting runs form a T/L/PLUS depending on how many arms extend from a crossing.
static func _classify_intersection(cells: Array[Vector2i]) -> int:
	var present: Dictionary = {}
	for p in cells:
		present[str(p)] = true
	for p in cells:
		var horizontal := present.has(str(p + Vector2i(-1, 0))) or present.has(str(p + Vector2i(1, 0)))
		var vertical := present.has(str(p + Vector2i(0, -1))) or present.has(str(p + Vector2i(0, 1)))
		if horizontal and vertical:
			var arms := 0
			if present.has(str(p + Vector2i(-1, 0))): arms += 1
			if present.has(str(p + Vector2i(1, 0))): arms += 1
			if present.has(str(p + Vector2i(0, -1))): arms += 1
			if present.has(str(p + Vector2i(0, 1))): arms += 1
			match arms:
				4: return Shape.PLUS
				3: return Shape.T
				_: return Shape.L
	return Shape.LINE

static func _find(parent: Array[int], i: int) -> int:
	while parent[i] != i:
		parent[i] = parent[parent[i]]
		i = parent[i]
	return i

static func _union(parent: Array[int], a: int, b: int) -> void:
	var ra := _find(parent, a)
	var rb := _find(parent, b)
	if ra != rb:
		parent[rb] = ra

static func _less_by_row(a: Vector2i, b: Vector2i) -> bool:
	if a.y != b.y:
		return a.y < b.y
	return a.x < b.x
