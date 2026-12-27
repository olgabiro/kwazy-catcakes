extends RefCounted
class_name MatchResolver

## Pure cascade-step planner: turns match groups into cleared cells, explosion
## origins, heart loss, and combo-scaled score. Holds no nodes or signals.

const BASE_SCORE_PER_TILE := 10

class Resolution extends RefCounted:
	var positions: Array[Vector2i] = []
	var explosion_origins: Array[Vector2i] = []
	var hearts_lost := 0
	var score_gained := 0

static func plan(grid: Grid, groups: Array, chain_depth: int = 1) -> Resolution:
	var result := Resolution.new()
	var positions := MatchDetector.clear_positions(groups)
	# A run of 3+ cats detonates; any cat inside a blast detonates in turn (chain).
	var queue: Array[Vector2i] = []
	var seen: Dictionary = {}
	for group in groups:
		if group.type == Tile.TYPE_CAT and group.max_run >= MatchDetector.MIN_MATCH:
			for p in group.cells:
				var c = grid.get_cell(p)
				if c != null and c.is_cat() and not seen.has(str(p)):
					seen[str(p)] = true
					queue.append(p)
	while not queue.is_empty():
		var origin: Vector2i = queue.pop_front() as Vector2i
		result.explosion_origins.append(origin)
		for nx in range(origin.x - 1, origin.x + 2):
			for ny in range(origin.y - 1, origin.y + 2):
				var q := Vector2i(nx, ny)
				if not grid.in_bounds(q):
					continue
				positions.append(q)
				var c = grid.get_cell(q)
				if c != null and c.is_cat() and not seen.has(str(q)):
					seen[str(q)] = true
					queue.append(q)
	result.positions = MatchDetector.unique_positions(positions)
	result.hearts_lost = 1 if not result.explosion_origins.is_empty() else 0
	result.score_gained = result.positions.size() * BASE_SCORE_PER_TILE * maxi(chain_depth, 1)
	return result
