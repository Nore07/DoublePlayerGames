@tool
extends Control

signal played(row: int, column: int)

const SIDE := 15
const STARS := [Vector2i(3, 3), Vector2i(11, 3), Vector2i(7, 7), Vector2i(3, 11), Vector2i(11, 11)]
const PREVIEW_BLACK := [Vector2i(6, 7), Vector2i(7, 7), Vector2i(8, 8)]
const PREVIEW_WHITE := [Vector2i(7, 6), Vector2i(8, 7), Vector2i(6, 8)]
const BLACK_STONE := preload("res://art/pixel/stone-black.png")
const WHITE_STONE := preload("res://art/pixel/stone-white.png")
const INK := Color("#765132")
var grid: Array = []
var active := false
var last_piece := Vector2i(-1, -1)


func set_position_data(next_grid: Array, can_play: bool, move: Variant) -> void:
	last_piece = Vector2i(int(move[2]), int(move[1])) if move != null else Vector2i(-1, -1)
	grid = next_grid
	active = can_play
	mouse_default_cursor_shape = CURSOR_POINTING_HAND if active else CURSOR_ARROW
	queue_redraw()


func _board_rect() -> Rect2:
	var edge := minf(size.x, size.y)
	return Rect2((size - Vector2.ONE * edge) * 0.5, Vector2.ONE * edge)


func _draw() -> void:
	var surface := _board_rect()
	if surface.size.x <= 0.0:
		return
	var inner := surface.grow(-surface.size.x * 0.066)
	var spacing := inner.size.x / (SIDE - 1)
	_draw_wood(surface)
	for i in SIDE:
		var offset := spacing * i
		var column := roundf(inner.position.x + offset)
		var row := roundf(inner.position.y + offset)
		draw_rect(Rect2(column, roundf(inner.position.y), 1, roundf(inner.end.y) - roundf(inner.position.y) + 1), INK)
		draw_rect(Rect2(roundf(inner.position.x), row, roundf(inner.end.x) - roundf(inner.position.x) + 1, 1), INK)
	for star in STARS:
		var center := (inner.position + Vector2(star) * spacing).round()
		draw_rect(Rect2(center - Vector2(2, 2), Vector2(5, 5)), INK)
	if Engine.is_editor_hint():
		for cell in PREVIEW_BLACK:
			_draw_stone(inner.position + Vector2(cell) * spacing, spacing, BLACK_STONE)
		for cell in PREVIEW_WHITE:
			_draw_stone(inner.position + Vector2(cell) * spacing, spacing, WHITE_STONE)
		return
	for row in grid.size():
		for column in grid[row].size():
			var piece := int(grid[row][column])
			if piece == 0:
				continue
			var center := inner.position + Vector2(column, row) * spacing
			_draw_stone(center, spacing, BLACK_STONE if piece == 1 else WHITE_STONE)
			if last_piece == Vector2i(column, row):
				var marker := center.round() - Vector2(3, 3)
				draw_rect(Rect2(marker, Vector2(7, 7)), Color("#613a2b"))
				draw_rect(Rect2(marker + Vector2.ONE, Vector2(5, 5)), Color("#ff916c"))


func _draw_wood(surface: Rect2) -> void:
	draw_rect(surface, Color("#59402b"))
	var rim := surface.grow(-3)
	draw_rect(rim, Color("#b37743"))
	var face := Rect2(rim.position, rim.size - Vector2(0, 5)).grow(-3)
	draw_rect(face, Color("#e6b673"))
	draw_rect(Rect2(face.position, Vector2(face.size.x, 3)), Color("#f5ce8d"))
	for row in range(12):
		var y := roundf(face.position.y + (row + 0.65) * face.size.y / 12.0)
		var shift := roundf(face.size.x * (row % 5) * 0.06)
		draw_rect(Rect2(face.position.x + 6 + shift, y, roundf(face.size.x * 0.42), 2), Color("#dba668"))
		draw_rect(Rect2(face.end.x - 16 - shift - face.size.x * 0.16, y + 4, roundf(face.size.x * 0.16), 2), Color("#efbf7e"))


func _draw_stone(center: Vector2, spacing: float, texture: Texture2D) -> void:
	var edge := maxf(1.0, floorf(spacing - 1.0))
	var offset := Vector2.ONE * edge * 0.5
	draw_texture_rect(texture, Rect2((center - offset).round(), Vector2.ONE * edge), false)


func _gui_input(event: InputEvent) -> void:
	if not active or grid.is_empty():
		return
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed):
		return
	var surface := _board_rect()
	if not surface.has_point(event.position):
		return
	var inner := surface.grow(-surface.size.x * 0.066)
	var spacing := inner.size.x / (SIDE - 1)
	var point: Vector2 = (event.position - inner.position) / spacing
	var cell := Vector2i(roundi(point.x), roundi(point.y))
	if cell.x >= 0 and cell.x < SIDE and cell.y >= 0 and cell.y < SIDE and int(grid[cell.y][cell.x]) == 0:
		accept_event()
		played.emit(cell.y, cell.x)
