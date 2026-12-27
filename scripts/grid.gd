extends RefCounted
class_name Grid

## Pure 2D board data structure: swaps, clears, gravity, and match queries.
## Node creation, animations, and VFX stay in Board.

class Move extends RefCounted:
	var cell
	var from: Vector2i
	var to: Vector2i

	func _init(p_cell, p_from: Vector2i, p_to: Vector2i) -> void:
		cell = p_cell
		from = p_from
		to = p_to

var cols: int
var rows: int
var cells: Array = [] # 2D: [x][y] -> Tile or null

func _init(p_cols: int, p_rows: int) -> void:
	cols = p_cols
	rows = p_rows
	cells.resize(cols)
	for x in range(cols):
		cells[x] = []
		cells[x].resize(rows)

func in_bounds(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < cols and p.y < rows

func get_cell(p: Vector2i):
	if not in_bounds(p):
		return null
	return cells[p.x][p.y]

func set_cell(p: Vector2i, value) -> void:
	if in_bounds(p):
		cells[p.x][p.y] = value

func swap(a: Vector2i, b: Vector2i) -> void:
	var ca = get_cell(a)
	var cb = get_cell(b)
	set_cell(a, cb)
	set_cell(b, ca)

func type_matrix() -> Array:
	var out: Array = []
	for x in range(cols):
		out.append([])
		for y in range(rows):
			var c = cells[x][y]
			out[x].append(c.type if c != null else MatchDetector.EMPTY)

	return out

func forced_clear_positions() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for x in range(cols):
		for y in range(rows):
			var c = cells[x][y]
			if c != null and c.to_delete:
				out.append(Vector2i(x, y))
	return out

func would_create_match_at(p: Vector2i, type: int) -> bool:
	return MatchDetector.would_create_match_at(type_matrix(), p, type)

func find_matches() -> Array:
	return MatchDetector.find_matches(type_matrix(), forced_clear_positions())

# Remove the given positions and return the removed cells in sorted order.
func clear(positions: Array[Vector2i]) -> Array:
	var ordered := MatchDetector.unique_positions(positions)
	var removed: Array = []
	for p in ordered:
		var c = get_cell(p)
		if c != null:
			removed.append(c)
			set_cell(p, null)
	return removed

# Move surviving cells down to the bottom of each column; returns the moves made.
func collapse() -> Array:
	var moves: Array = []
	for x in range(cols):
		var write_y := rows - 1
		for y in range(rows - 1, -1, -1):
			var c: Variant = cells[x][y]
			if c != null:
				if y != write_y:
					var to := Vector2i(x, write_y)
					cells[x][write_y] = c
					cells[x][y] = null
					moves.append(Move.new(c, Vector2i(x, y), to))
				write_y -= 1
	return moves

func empty_positions() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in range(rows):
		for x in range(cols):
			if cells[x][y] == null:
				out.append(Vector2i(x, y))
	return out
