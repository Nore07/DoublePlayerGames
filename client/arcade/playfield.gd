extends Control

signal played(payload: Dictionary)
signal cue(note: int)
signal message(primary: String, secondary: String)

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
var elapsed := 0
var pieces: Array[Texture2D] = []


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


func receive(data: Dictionary, enabled: bool, ms: int) -> void:
	var previous := g
	g = data
	active = enabled
	elapsed = ms
	update_play(previous)
	queue_redraw()


func update_play(_previous: Dictionary) -> void:
	pass


func tick(ms: int) -> void:
	elapsed = ms


func row() -> HBoxContainer:
	var container := HBoxContainer.new()
	container.add_theme_constant_override("separation", 7)
	controls.add_child(container)
	return container


func button(parent: Control, title: String, primary := false, height := 58) -> Button:
	var item := Button.new()
	item.text = title
	item.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	item.theme_type_variation = &"ArcadeStart" if primary else &"ArcadeTab"
	item.custom_minimum_size = Vector2(0, height)
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(item)
	return item


func surface() -> Rect2:
	var side := minf(size.x, size.y)
	return Rect2(((size - Vector2.ONE * side) * 0.5).floor(), Vector2.ONE * side)


func local_point(position: Vector2) -> Vector2:
	var area := surface()
	return (position - area.position) * SIDE / area.size.x


func _draw() -> void:
	if g.is_empty() or size.x <= 0 or size.y <= 0:
		return
	var area := surface()
	draw_set_transform(area.position, 0, area.size / SIDE)
	paint()


func paint() -> void:
	pass


func caption(text: String, center: Vector2, font_size := 20, color := CREAM, width := 400.0) -> void:
	var font := get_theme_font("font", "ArcadeTab")
	draw_string(font, center + Vector2(-width / 2.0, font_size * 0.36), text,
		HORIZONTAL_ALIGNMENT_CENTER, width, font_size, color)


func sprite(index: int, center: Vector2, side: float, tint := Color.WHITE) -> void:
	draw_texture_rect(pieces[index], Rect2(center - Vector2.ONE * side / 2, Vector2.ONE * side), false, tint)


func plate(rect: Rect2, color: Color, rim := 4.0) -> void:
	draw_rect(rect, color.darkened(0.42))
	draw_rect(Rect2(rect.position, rect.size - Vector2(0, rim)), color)
	draw_rect(Rect2(rect.position, Vector2(rect.size.x, 2)), color.lightened(0.22))


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()
