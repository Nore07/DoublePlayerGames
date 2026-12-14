@tool
extends ColorRect

@export var arcade_wall := false


func _draw() -> void:
	var ink := Color("#1e3c33") if arcade_wall else Color("#18332b")
	for row in range(ceili(size.y / 32.0)):
		for column in range(ceili(size.x / 32.0)):
			var dot := Vector2(column * 32 + (row % 2) * 16, row * 32 + 8)
			draw_rect(Rect2(dot, Vector2(2, 2)), ink)
	if arcade_wall:
		draw_rect(Rect2(0, 0, size.x, 5), Color("#55756a"))
		draw_rect(Rect2(0, 5, size.x, 3), Color("#203e36"))
		draw_rect(Rect2(0, size.y - 8, size.x, 8), Color("#0c201c"))


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()
