@tool
extends GridContainer

signal chosen(key: String)
const Catalog := preload("res://arcade/catalog.gd")
const Tile := preload("res://arcade/game_tile.gd")
@export var picker := false


func _ready() -> void:
	if get_child_count() > 0:
		return
	for id in Catalog.GAMES:
		var tile := Tile.new()
		tile.setup(id, picker)
		add_child(tile)
		tile.pressed.connect(chosen.emit.bind(id))


func select_games(keys: Array) -> void:
	for tile in get_children():
		tile.set_selected(tile.key in keys)
