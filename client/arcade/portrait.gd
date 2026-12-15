@tool
extends Control

const PlayerProfile := preload("res://arcade/player_profile.gd")
var face := "tabby":
	set(value):
		face = value
		queue_redraw()


func _plate(rect: Rect2, color: Color) -> void:
	draw_rect(rect.grow_individual(-7, 0, -7, 0), color)
	draw_rect(rect.grow_individual(-3, -3, -3, -3), color)
	draw_rect(rect.grow_individual(0, -7, 0, -7), color)


func _star(origin: Vector2, tint: Color) -> void:
	draw_rect(Rect2(origin - Vector2(1, 5), Vector2(3, 11)), tint)
	draw_rect(Rect2(origin - Vector2(5, 1), Vector2(11, 3)), tint)


func _draw() -> void:
	var side := floorf(minf(size.x, size.y)) - 8
	var area := Rect2(((size - Vector2.ONE * side) * 0.5).floor(), Vector2.ONE * side)
	_plate(area.grow(3), Color("#10251f"))
	_plate(area, Color("#c88443"))
	_plate(area.grow_individual(0, 0, 0, -4), Color("#ffdb80"))
	_plate(area.grow(-5), Color("#795336"))
	_plate(area.grow(-7), Color("#355f58"))
	var icon := area.grow(-10)
	icon.position.y -= 2
	draw_texture_rect(PlayerProfile.texture(face), icon, false)
	_star(area.position + Vector2(10, 11), Color("#fff1ac"))
	_star(area.end - Vector2(9, 13), Color("#fff1ac"))
