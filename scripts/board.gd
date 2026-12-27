extends Node2D
class_name Board

signal score_changed(v:int)
signal hearts_changed(v:int)
signal explosion(v:Vector2)
signal game_over

const COLS := 8
const ROWS := 7
const TILE_SIZE := 128.0
const START_HEARTS := 5

var grid: Grid = null
var selected: Tile
var rng := RandomNumberGenerator.new()
var score := 0
var hearts := START_HEARTS
var is_dragging := false
var drag_start := Vector2.ZERO
var drag_threshold := 18.0
var is_busy := false
var is_game_over := false

@onready var audio_stream_player: AudioStreamPlayer2D = $AudioStreamPlayer2D

var tile_scene: PackedScene = null

func _ready() -> void:
	rng.randomize()
	tile_scene = load("res://scenes/Tile.tscn") as PackedScene
	_init_grid()
	_emit_all()

func _emit_all() -> void:
	emit_signal("score_changed", score)
	emit_signal("hearts_changed", hearts)

func _init_grid() -> void:
	grid = Grid.new(COLS, ROWS)
	explosion.connect(_spawn_explosion)
	for x in range(COLS):
		for y in range(ROWS):
			var p := Vector2i(x, y)
			var t: Tile = tile_scene.instantiate()
			add_child(t)
			t.position = grid_to_pixel(p)
			t.set_grid_pos(p)
			t.randomize_type(rng)
			while grid.would_create_match_at(p, t.type):
				t.randomize_type(rng)
			t.clicked.connect(_on_tile_clicked)
			t.scratched.connect(_on_tile_scratched)
			grid.set_cell(p, t)

func grid_to_pixel(g: Vector2i) -> Vector2:
	var origin := Vector2((COLS * TILE_SIZE) * -0.5 + TILE_SIZE*0.5, (ROWS * TILE_SIZE) * -0.5 + TILE_SIZE*0.5)
	var p := origin + Vector2(g.x * TILE_SIZE, g.y * TILE_SIZE)
	return Vector2(round(p.x), round(p.y))

func _on_tile_clicked(t: Tile) -> void:
	if is_busy or is_game_over:
		return
	var mouse := get_viewport().get_mouse_position()
	if selected == null or t != selected:
		if selected:
			selected.set_selected(false)
		selected = t
		selected.set_selected(true)
		drag_start = mouse
		is_dragging = true
		return
	# second click on same tile cancels
	selected.set_selected(false)
	selected = null
	is_dragging = false

func _perform_swap(a: Tile, b: Tile) -> void:
	if is_busy or is_game_over:
		return
	is_busy = true
	# swap in grid
	var ga := a.grid_pos
	var gb := b.grid_pos
	grid.swap(ga, gb)
	a.set_grid_pos(gb)
	b.set_grid_pos(ga)
	_animate_move(a)
	_animate_move(b)
	# resolve
	await get_tree().process_frame
	var matched := grid.find_matches()
	if matched.is_empty():
		# swap back
		grid.swap(ga, gb)
		a.set_grid_pos(ga)
		b.set_grid_pos(gb)
		_animate_move(a)
		_animate_move(b)
		is_busy = false
		return

	# Cats get angry if moved
	if a.is_cat(): a.make_angry()
	if b.is_cat(): b.make_angry()
	await _clear_and_cascade(matched)
	if hearts <= 0 and not is_game_over:
		is_game_over = true
		emit_signal("game_over")
	is_busy = false

func _animate_move(t: Tile) -> void:
	var target := grid_to_pixel(t.grid_pos)
	create_tween().tween_property(t, "position", target, 0.16)

func _unhandled_input(event: InputEvent) -> void:
	if is_busy or is_game_over:
		return
	if event is InputEventMouseMotion and is_dragging and selected != null:
		var motion := event as InputEventMouseMotion
		var mouse: Vector2 = motion.position
		var delta: Vector2 = mouse - drag_start
		if delta.length() >= drag_threshold:
			var dir := Vector2i(0,0)
			if absf(delta.x) > absf(delta.y):
				dir = Vector2i(1,0) if delta.x > 0.0 else Vector2i(-1,0)
			else:
				dir = Vector2i(0,1) if delta.y > 0.0 else Vector2i(0,-1)
			var target := selected.grid_pos + dir
			if grid.in_bounds(target):
				var other: Tile = grid.get_cell(target) as Tile
				if other:
					_perform_swap(selected, other)
			if selected != null:
				selected.set_selected(false)
			selected = null
			is_dragging = false
	elif event is InputEventMouseButton and not event.pressed:
		is_dragging = false

func _clear_and_cascade(initial: Array) -> void:
	var to_clear := MatchDetector.clear_positions(initial)
	# explosion if 3+ cats in a matched group
	var cat_count := 0
	for p in to_clear:
		var t: Tile = grid.get_cell(p) as Tile
		if t and t.is_cat():
			cat_count += 1
	if cat_count >= 3:
		# show explosion particles and add neighbors around each cat
		for p in to_clear:
			var tcat: Tile = grid.get_cell(p) as Tile
			if tcat and tcat.is_cat():
				emit_signal("explosion", grid_to_pixel(p))
				for nx in range(p.x-1, p.x+2):
					for ny in range(p.y-1, p.y+2):
						var q := Vector2i(nx,ny)
						if grid.in_bounds(q):
							to_clear.append(q)
		hearts -= 1
		emit_signal("hearts_changed", hearts)
	to_clear = MatchDetector.unique_positions(to_clear)
	# pop and delete
	for t in grid.clear(to_clear):
		var tile: Tile = t as Tile
		if tile:
			tile.pop()
			score += 10
			emit_signal("score_changed", score)
			tile.queue_free()
	await get_tree().create_timer(0.25).timeout
	# gravity and refill
	for move in grid.collapse():
		var moved: Tile = move.cell as Tile
		moved.set_grid_pos(move.to)
		if moved.is_cat():
			moved.make_angry()
		_animate_move(moved)
	for p in grid.empty_positions():
		var t: Tile = tile_scene.instantiate()
		add_child(t)
		grid.set_cell(p, t)
		t.set_grid_pos(p)
		t.position = grid_to_pixel(Vector2i(p.x, -1))
		t.randomize_type(rng)
		t.clicked.connect(_on_tile_clicked)
		t.scratched.connect(_on_tile_scratched)
		_animate_move(t)
	await get_tree().create_timer(0.15).timeout
	var next := grid.find_matches()
	if not next.is_empty():
		await _clear_and_cascade(next)

func _spawn_explosion(pos: Vector2) -> void:
	audio_stream_player.play()
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.amount = 80
	p.lifetime = 0.6
	p.emitting = true
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 120
	p.initial_velocity_max = 220
	p.spread = 360
	p.position = pos
	p.texture = Sprites.kaboom()
	add_child(p)
	# Free the one-shot particle node once its lifetime has elapsed.
	get_tree().create_timer(p.lifetime + 0.1).timeout.connect(p.queue_free)

func _on_tile_scratched(tile: Tile) -> void:
	_spawn_explosion(tile.position)
	hearts -= 1
	emit_signal("hearts_changed", hearts)
	if hearts <= 0 and not is_game_over:
		is_game_over = true
		emit_signal("game_over")
