extends RefCounted

const Board := preload("res://board.gd")
const Races := preload("res://arcade/races.gd")
const Timing := preload("res://arcade/timing.gd")
const Ice := preload("res://arcade/ice.gd")
const Drawing := preload("res://arcade/drawing.gd")
const Cards := preload("res://ui/arcade_cards.tscn")

static func build(key: String) -> Control:
	match key:
		"gomoku": return Board.new()
		"maze", "puzzle", "odd", "kitchen": return Races.new()
		"jump", "rhythm", "light": return Timing.new()
		"ice": return Ice.new()
		"draw": return Drawing.new()
		"quiz", "chat": return Cards.instantiate()
	return null
