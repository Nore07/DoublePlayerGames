@tool
extends Button

const Catalog := preload("res://arcade/catalog.gd")
var key := ""
var picture: Texture2D
var picker := false
var selected := false


func setup(id: String, choosing: bool) -> void:
	key = id
	name = id
	picker = choosing
	picture = Catalog.icon(key)
	accessibility_name = Catalog.title(key)
	custom_minimum_size = Vector2(0, 96 if picker else 125)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	flat = true
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())


func set_selected(value: bool) -> void:
	selected = value
	queue_redraw()


func _draw() -> void:
	if not picture:
		return
	var is_down := is_pressed() and not disabled
	var limit := 68 if picker else 100
	var side := floorf(minf(limit, minf(size.x - 10, size.y - 32)))
	var pos := ((size - Vector2(side, side + 26)) / 2).floor()
	pos.y += 3 if is_down else (-2 if is_hovered() else 0)
	var active := not picker or selected
	var tint := Color.WHITE if active else Color(0.56, 0.65, 0.64)
	draw_texture_rect(picture, Rect2(pos, Vector2.ONE * side), false, tint)
	if picker:
		var origin := pos + Vector2(side - 16, side - 17)
		draw_rect(Rect2(origin - Vector2(2, 2), Vector2(22, 22)), Color("#102822"))
		draw_rect(Rect2(origin, Vector2(18, 18)), Color("#ffca72") if selected else Color("#577365"))
		if selected:
			draw_polyline(PackedVector2Array([origin+Vector2(3, 9), origin+Vector2(7, 13), origin+Vector2(15, 4)]), Color("#183329"), 3)
	elif key in Catalog.FAST:
		var bolt := pos + Vector2(side - 16, -2)
		draw_rect(Rect2(bolt - Vector2(2, 1), Vector2(22, 21)), Color("#102822"))
		for i in 8:
			draw_rect(Rect2(bolt + Vector2(8 - i, i + 1), Vector2(7, 1)), Color("#ffdc6b"))
		draw_rect(Rect2(bolt + Vector2(1, 8), Vector2(15, 3)), Color("#ffdc6b"))
		for i in 8:
			draw_rect(Rect2(bolt + Vector2(8 - i * 0.5, i + 11), Vector2(7 - 0.7 * i, 1)), Color("#ffbd54"))
	var font := get_theme_font("font", "ArcadeTab")
	var color := Color("#ffd17c") if selected or is_hovered() else Color("#fff2d1")
	draw_string(font, Vector2(0, pos.y + side + 21), Catalog.title(key), HORIZONTAL_ALIGNMENT_CENTER,
		size.x, 16 if picker else 18, color)
