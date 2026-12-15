extends Control

signal played(payload: Dictionary)
signal cue(note: int)
signal message(primary: String, secondary: String)

const TapButton := preload("res://arcade/tap_button.gd")
const Catalog := preload("res://arcade/catalog.gd")
const INK := Color("#102923")
const DEEP := Color("#1b3c32")
const GOLD := Color("#ffcb6a")
const CREAM := Color("#fff0cb")
const GREEN := Color("#a9df93")
const CORAL := Color("#ff9474")
const SKY := Color("#89d3ed")
const SIDE := 400.0

var key: String
var seat: int
var controls: VBoxContainer
var g: Dictionary = {}
var active := false
var recap := false
var elapsed := 0
var pieces: Array[Texture2D] = []
var stamps := {}


func configure(id: String, own: int, actions: VBoxContainer) -> void:
	key = id
	seat = own
	controls = actions
	for i in 16:
		pieces.append(Catalog.piece(i))
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	setup()


func setup() -> void:
	pass


func receive(data: Dictionary, online: bool, ms: int) -> void:
	var previous := g
	g = data
	active = online
	elapsed = ms
	update_play(previous)
	queue_redraw()


func update_play(_previous: Dictionary) -> void:
	pass


func tick(ms: int) -> void:
	elapsed = ms


func clear_actions() -> void:
	for item in controls.get_children():
		controls.remove_child(item)
		item.queue_free()


func row(spacing := 14) -> HBoxContainer:
	var container := HBoxContainer.new()
	container.add_theme_constant_override("separation", spacing)
	controls.add_child(container)
	return container


func button(parent: Control, title: String, primary := false, height := 58) -> Button:
	var item := TapButton.new()
	item.text = title
	item.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	item.theme_type_variation = &"ArcadeStart" if primary else &"ArcadeTab"
	item.custom_minimum_size = Vector2(0, height)
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(item)
	return item


func direction_pad(with_stop := false) -> Array[Button]:
	var line := row(12)
	var west := button(line, "←", false, 74)
	var vertical := VBoxContainer.new()
	vertical.add_theme_constant_override("separation", 12)
	vertical.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(vertical)
	var north := button(vertical, "↑", false, 60)
	var south := button(vertical, "↓", false, 60)
	var east := button(line, "→", false, 74)
	west.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	east.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var arrows: Array[Button] = [west, north, south, east]
	for pad in arrows:
		pad.add_theme_font_size_override("font_size", 30)
	if with_stop:
		var gap := Control.new()
		gap.custom_minimum_size.x = 8
		line.add_child(gap)
		var stop := button(line, "停止", false, 74)
		stop.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		arrows.insert(2, stop)
	return arrows


func number_pad(on_digit: Callable, on_submit: Callable) -> Array[Button]:
	var pads: Array[Button] = []
	var line: HBoxContainer
	var erase: Button
	for number in range(1, 11):
		if number % 3 == 1:
			line = row()
		if number == 10:
			erase = button(line, "退格", false, 56)
			erase.pressed.connect(on_digit.bind(""))
		var digit := str(number % 10)
		var pad := button(line, digit, false, 56)
		pad.add_theme_font_size_override("font_size", 24)
		pad.pressed.connect(on_digit.bind(digit))
		pads.append(pad)
	var submit := button(line, "确定", true, 56)
	submit.pressed.connect(on_submit)
	pads.append(erase)
	pads.append(submit)
	return pads


func fitted_surface(height: float) -> Rect2:
	var width := minf(size.x, size.y * SIDE / height)
	var panel := Vector2(width, width * height / SIDE)
	return Rect2(((size - panel) * 0.5).floor(), panel)


func surface() -> Rect2:
	return fitted_surface(SIDE)


func local_point(position: Vector2) -> Vector2:
	var area := surface()
	return (position - area.position) * SIDE / area.size.x


func _draw() -> void:
	if g.is_empty() or size.x <= 0 or size.y <= 0:
		return
	var area := surface()
	draw_set_transform(area.position, 0, Vector2.ONE * area.size.x / SIDE)
	paint()


func paint() -> void:
	pass


func caption(text: String, center: Vector2, font_size := 20, color := CREAM, width := 400.0) -> void:
	var font := get_theme_font("font", "ArcadeTab")
	draw_string(font, center + Vector2(-width / 2.0, font_size * 0.36), text,
		HORIZONTAL_ALIGNMENT_CENTER, width, font_size, color)


func sprite(index: int, center: Vector2, side: float, tint := Color.WHITE) -> void:
	draw_texture_rect(pieces[index], Rect2(center - Vector2.ONE * side / 2, Vector2.ONE * side), false, tint)


func stamp(id: String, center: Vector2, side: float, tint := Color.WHITE) -> void:
	if not stamps.has(id):
		stamps[id] = Catalog.festival_sprite(id)
	draw_texture_rect(stamps[id], Rect2(center - Vector2.ONE * side / 2, Vector2.ONE * side), false, tint)


func plate(rect: Rect2, color: Color, rim := 4.0) -> void:
	draw_rect(rect, color.darkened(0.42))
	draw_rect(Rect2(rect.position, rect.size - Vector2(0, rim)), color)
	draw_rect(Rect2(rect.position, Vector2(rect.size.x, 2)), color.lightened(0.22))


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()
