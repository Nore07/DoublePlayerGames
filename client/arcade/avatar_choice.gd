extends Button

const PlayerProfile := preload("res://arcade/player_profile.gd")


func setup(id: String, group: ButtonGroup) -> void:
	name = id
	accessibility_name = PlayerProfile.NAMES[id]
	toggle_mode = true
	button_group = group
	custom_minimum_size = Vector2(60, 74)
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	icon = PlayerProfile.texture(id)
	expand_icon = true
	icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_theme_constant_override("icon_max_width", 82)
	theme_type_variation = &"ArcadeTab"
	add_theme_stylebox_override("normal", get_theme_stylebox("panel", "InsetPanel"))
	add_theme_stylebox_override("pressed", get_theme_stylebox("normal", "ArcadeStart"))
	add_theme_stylebox_override("hover_pressed", get_theme_stylebox("hover", "ArcadeStart"))


func _draw() -> void:
	if not button_pressed:
		return
	var at := Vector2(size.x - 21, size.y - 22)
	draw_rect(Rect2(at, Vector2(18, 18)), Color("#17372f"))
	draw_polyline(PackedVector2Array([at + Vector2(3, 9), at + Vector2(7, 13), at + Vector2(15, 5)]),
		Color("#fff1a3"), 3)
