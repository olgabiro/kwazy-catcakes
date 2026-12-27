extends TestCase

## Integration smoke test for the live Main scene and Board gameplay loop.

func _grid_ok(board: Board) -> bool:
	for x in range(Board.COLS):
		for y in range(Board.ROWS):
			var t: Tile = board.grid.get_cell(Vector2i(x, y)) as Tile
			if t == null or t.grid_pos != Vector2i(x, y):
				return false
	return true

func _find_valid_swap(board: Board) -> Array:
	# Try swapping types in-place to find a move that creates a match, then restore.
	for x in range(Board.COLS):
		for y in range(Board.ROWS):
			for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
				var bpos: Vector2i = Vector2i(x, y) + d
				if not board.grid.in_bounds(bpos):
					continue
				var a: Tile = board.grid.get_cell(Vector2i(x, y)) as Tile
				var b: Tile = board.grid.get_cell(bpos) as Tile
				var ta := a.type
				var tb := b.type
				a.type = tb
				b.type = ta
				var matched := not board.grid.find_matches().is_empty()
				a.type = ta
				b.type = tb
				if matched and not a.is_cat() and not b.is_cat():
					return [a, b]
	return []

func run_async(tree: SceneTree) -> void:
	tree.change_scene_to_file("res://scenes/Main.tscn")
	for _i in range(5):
		await tree.process_frame
	var main := tree.current_scene
	check(main != null and main.name == "Main", "Main scene loaded")
	var board: Board = main.get_node("Board") as Board
	check(board != null, "Board present")
	if board == null:
		return
	check(_grid_ok(board), "Initial grid full with correct grid_pos")
	check(board.grid.find_matches().is_empty(), "No pre-existing matches")
	check(not board.is_busy and not board.is_game_over, "Board starts idle")

	var swap := _find_valid_swap(board)
	check(not swap.is_empty(), "Found a valid swap")
	if not swap.is_empty():
		var before_score := board.score
		board._perform_swap(swap[0], swap[1])
		check(board.is_busy, "Board locked during swap")
		var frames := 0
		while board.is_busy and frames < 300:
			await tree.process_frame
			frames += 1
		check(not board.is_busy, "Board unlocked after cascade (%d frames)" % frames)
		check(_grid_ok(board), "Grid full with correct grid_pos after cascade")
		check(board.grid.find_matches().is_empty(), "No leftover matches after cascade")
		check(board.score > before_score, "Score increased after match")

	# Cat scratch should fire once and cost one heart.
	var cat: Tile = null
	for x in range(Board.COLS):
		for y in range(Board.ROWS):
			var t: Tile = board.grid.get_cell(Vector2i(x, y)) as Tile
			if t.is_cat() and t.anger == 0:
				cat = t
				break
		if cat:
			break
	if cat:
		var before_hearts := board.hearts
		var heart_events: Array[int] = []
		board.hearts_changed.connect(func(v: int): heart_events.append(v))
		cat.make_angry()
		cat.make_angry()
		cat.make_angry()
		cat.make_angry()
		check(heart_events.size() == 1, "Cat scratches exactly once at anger 3 (got %d)" % heart_events.size())
		check(board.hearts == before_hearts - 1, "One heart lost on scratch")
		check(cat.to_delete and cat.anger == 3, "Cat marked for deletion")
	else:
		print("  SKIP: no fresh cat on board")

	# Explosion particles should clean themselves up.
	var before_particles := 0
	for c in board.get_children():
		if c is CPUParticles2D:
			before_particles += 1
	board._spawn_explosion(Vector2.ZERO)
	var after_spawn := 0
	for c in board.get_children():
		if c is CPUParticles2D:
			after_spawn += 1
	check(after_spawn == before_particles + 1, "Explosion particle added")
	await tree.create_timer(0.9).timeout
	await tree.process_frame
	var after_wait := 0
	for c in board.get_children():
		if c is CPUParticles2D:
			after_wait += 1
	check(after_wait == 0, "All explosion particles freed after lifetime (had %d)" % before_particles)

	# Combo HUD reflects cascade depth.
	var combo_label: Label = main.get_node("CanvasLayer/HUD/Combo") as Label
	main._on_combo_changed(3)
	check(combo_label.text == "Combo x3!", "Combo HUD shows chain multiplier")
	main._on_combo_changed(1)
	check(combo_label.text == "", "Combo HUD clears on base chain depth")

	# A run of 3 cats detonates, costs a heart, and clears their neighbors.
	for x in range(3):
		var t: Tile = board.grid.get_cell(Vector2i(x, 0)) as Tile
		t.set_type(Tile.TYPE_CAT)
	var before_cat_score := board.score
	var before_cat_hearts := board.hearts
	var explosions: Array[int] = []
	board.explosion.connect(func(_pos: Vector2): explosions.append(1))
	board._clear_and_cascade(board.grid.find_matches())
	check(explosions.size() >= 3, "3-cat run triggers explosion VFX (got %d)" % explosions.size())
	check(board.hearts <= before_cat_hearts - 1, "cat explosion costs a heart")
	check(board.score > before_cat_score, "cat explosion awards combo-scaled score")
	await tree.create_timer(0.5).timeout
