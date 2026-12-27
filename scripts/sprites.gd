extends Node
class_name Sprites

static func cat_happy() -> Texture2D:
	return load("res://assets/sprites/kitten happy.png")
	
static func cat_angry() -> Texture2D:
	return load("res://assets/sprites/kitten angry.png")

static func kaboom() -> Texture2D:
	return load("res://assets/sprites/kaboom.png")
	
static func dessert_textures() -> Array[Texture2D]:
	return [
		load("res://assets/sprites/cupcake.png"),
		load("res://assets/sprites/donut.png"),
		load("res://assets/sprites/macaron.png"),
		load("res://assets/sprites/cake.png"),
		load("res://assets/sprites/ice cream.png")
	]

static func dessert_texture(index:int) -> Texture2D:
	return dessert_textures()[index]
