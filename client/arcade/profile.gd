extends Control

signal avatar_chosen(id: String)
signal game_chosen(id: String)

const PlayerProfile := preload("res://arcade/player_profile.gd")
const AvatarChoice := preload("res://arcade/avatar_choice.gd")
const Catalog := preload("res://arcade/catalog.gd")
const PICKS := ["maze", "kitchen", "draw", "ice"]

func configure(player: PlayerProfile, nickname: String) -> void:
	resized.connect(_fit_height)
	_fit_height()
	%Nickname.text = nickname
	if nickname.length() > 8:
		%Nickname.add_theme_font_size_override("font_size", 19)
	%VersionName.text = "局域网版 v" + str(ProjectSettings.get_setting("application/config/version"))
	var choices := ButtonGroup.new()
	for id in PlayerProfile.NAMES:
		var item := AvatarChoice.new()
		%AvatarGrid.add_child(item)
		item.setup(id, choices)
		item.pressed.connect(avatar_chosen.emit.bind(id))
	show_avatar(player.avatar)
	var count := player.recent.size()
	%Collection.text = "已玩 %d / %d 款" % [count, Catalog.GAMES.size()]
	for i in Catalog.GAMES.size():
		var stamp := ColorRect.new()
		stamp.color = Color("#f9c46c") if i < count else Color("#416457")
		stamp.custom_minimum_size = Vector2(0, 7)
		stamp.size_flags_horizontal = SIZE_EXPAND_FILL
		%Stamps.add_child(stamp)
	%RecentTitle.text = "最近游玩" if count else "推荐试玩"
	var games: Array = player.recent.slice(0, 4) if count else PICKS
	for key in games:
		var button := Button.new()
		button.name = key
		button.accessibility_name = Catalog.title(key)
		button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		button.custom_minimum_size = Vector2(0, 90)
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.flat = true
		button.pressed.connect(game_chosen.emit.bind(key))
		%Recent.add_child(button)
		var picture := Catalog.icon(key)
		button.draw.connect(_draw_game.bind(button, picture, Catalog.title(key)))
	%Back.grab_focus()


func _fit_height() -> void:
	var extra := clampf((size.y - 800) / 180.0, 0, 1)
	%Scroll.get_node("Content").add_theme_constant_override("separation", roundi(12 + extra * 8))
	%Portrait.custom_minimum_size = Vector2.ONE * roundf(104 + extra * 24)


func _draw_game(button: Button, picture: Texture2D, title: String) -> void:
	var side := floorf(minf(64, minf(button.size.x - 8, button.size.y - 27)))
	var pos := Vector2(floorf((button.size.x - side) / 2), 2 + (2 if button.is_pressed() else 0))
	button.draw_texture_rect(picture, Rect2(pos, Vector2.ONE * side), false)
	button.draw_string(get_theme_font("font", "ArcadeTab"), Vector2(0, side + 23), title,
		HORIZONTAL_ALIGNMENT_CENTER, button.size.x, 15, Color("#fff2d1"))


func show_avatar(id: String) -> void:
	%Portrait.face = id
	%ChoiceName.text = PlayerProfile.NAMES[id]
	for choice in %AvatarGrid.get_children():
		choice.set_pressed_no_signal(choice.name == id)
