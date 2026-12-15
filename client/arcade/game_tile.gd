@tool
extends Button

const Catalog := preload("res://arcade/catalog.gd")
var key := ""
var picture: Texture2D
var picker := false
var selected := false
var favorite := false


func setup(id: String, choosing: bool) -> void:
	key = id
	name = id
	picker = choosing
	picture = Catalog.icon(key)
	accessibility_name = Catalog.title(key)
	custom_minimum_size = Vector2(0, 72 if picker else 74)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	flat = true
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())


func set_selected(value: bool) -> void:
	selected = value
	queue_redraw()


func label_size() -> int:
	return 14 if size.x < 88 else (16 if picker else 17)


func _draw() -> void:
	if not picture:
		return
	var is_down := is_pressed() and not disabled
	var limit := 68 if picker else 100
	var gap := 21 if size.x < 88 else 26
	var side := floorf(minf(limit, minf(size.x - 10, size.y - gap)))
	var pos := ((size - Vector2(side, side + gap)) / 2).floor()
	pos.y += 3 if is_down else (-2 if is_hovered() else 0)
	var active := not picker or selected
	var tint := Color.WHITE if active else Color(0.56, 0.65, 0.64)
	draw_texture_rect(picture, Rect2(pos, Vector2.ONE * side), false, tint)
	if favorite and not picker:
		var flag := pos + Vector2(-5, 0)
		draw_rect(Rect2(flag - Vector2(2, 2), Vector2(19, 18)), Color("#102822"))
		for i in 7:
			var span := mini(7, 8 - i)
			draw_rect(Rect2(flag + Vector2(7 - span, i * 2), Vector2(span * 2, 2)), Color("#ff7793"))
		draw_rect(Rect2(flag + Vector2(5, 0), Vector2(4, 3)), Color("#102822"))
	if picker:
		var origin := pos + Vector2(side - 16, side - 17)
		draw_rect(Rect2(origin - Vector2(2, 2), Vector2(22, 22)), Color("#102822"))
		draw_rect(Rect2(origin, Vector2(18, 18)), Color("#ffca72") if selected else Color("#577365"))
		if selected:
			draw_polyline(PackedVector2Array([origin+Vector2(3, 9), origin+Vector2(7, 13), origin+Vector2(15, 4)]), Color("#183329"), 3)
	elif key in Catalog.FAST:
		var bolt := pos + Vector2(side - 10, -1)
		draw_rect(Rect2(bolt - Vector2(1, 1), Vector2(15, 17)), Color("#102822"))
		for i in 6:
			draw_rect(Rect2(bolt + Vector2(6 - i, i), Vector2(6, 1)), Color("#ffe581"))
		draw_rect(Rect2(bolt + Vector2(0, 6), Vector2(12, 3)), Color("#ffdc6b"))
		for i in 7:
			draw_rect(Rect2(bolt + Vector2(6 - i / 2, i + 9), Vector2(6 - i * 0.8, 1)), Color("#ffbd54"))
	var font := get_theme_font("font", "ArcadeTab")
	var color := Color("#ffd17c") if selected or is_hovered() else Color("#fff2d1")
	draw_string(font, Vector2(0, pos.y + side + gap - 5), Catalog.title(key), HORIZONTAL_ALIGNMENT_CENTER,
		size.x, label_size(), color)
