extends RefCounted
class_name FakeCell

## Minimal cell double for pure Grid/MatchResolver tests (no Godot nodes).

var type: int
var to_delete := false
var grid_pos: Vector2i

func _init(p_type: int) -> void:
	type = p_type

func is_cat() -> bool:
	return type == Tile.TYPE_CAT
