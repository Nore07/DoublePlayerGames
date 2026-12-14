extends Control

signal closed

const Catalog := preload("res://arcade/catalog.gd")
const Sounds := preload("res://arcade/sounds.gd")
const Samples := preload("res://arcade/samples.gd")
const LocalBoard := preload("res://arcade/local_board.gd")
const Board := preload("res://board.gd")
const Races := preload("res://arcade/races.gd")
const Timing := preload("res://arcade/timing.gd")
const Ice := preload("res://arcade/ice.gd")
const Drawing := preload("res://arcade/drawing.gd")
const Cards := preload("res://ui/arcade_cards.tscn")

var audio := Sounds.new()
var games: Array
var index := 0
var field: Control
var sample: Samples
var board: LocalBoard
var elapsed := 0
var started := 0


func _ready() -> void:
	add_child(audio)
	%Back.pressed.connect(closed.emit)
	%Reset.pressed.connect(_open)
	%Next.pressed.connect(_next)


func start(ids: Array) -> void:
	games = ids
	_open()


func _next() -> void:
	if index + 1 == games.size():
		closed.emit()
		return
	index += 1
	_open()


func _open() -> void:
	for parent in [%Arena, %Controls]:
		for child in parent.get_children():
			parent.remove_child(child)
			child.queue_free()
	sample = null
	board = null
	elapsed = 0
	started = Time.get_ticks_msec()
	var key: String = games[index]
	%Heading.text = Catalog.title(key)
	%Badge.texture = Catalog.icon(key)
	%Series.text = "离线展示" if games.size() == 1 else "%d / %d" % [index + 1, games.size()]
	%Reset.text = "重新开局" if key == "gomoku" else "重新体验"
	%Next.visible = games.size() > 1
	%Next.text = "结束预览" if index + 1 == games.size() else "下一款 ›"
	match key:
		"gomoku": field = Board.new()
		"maze", "puzzle", "odd", "kitchen": field = Races.new()
		"jump", "rhythm", "light": field = Timing.new()
		"ice": field = Ice.new()
		"draw": field = Drawing.new()
		"quiz", "chat": field = Cards.instantiate()
	%Arena.add_child(field)
	field.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if key == "gomoku":
		board = LocalBoard.new()
		field.played.connect(_place)
		_show_board()
		return
	sample = Samples.new(key)
	field.played.connect(_play)
	field.cue.connect(audio.cue)
	field.message.connect(_guide)
	field.configure(key, 0, %Controls)
	_refresh()


func _place(row: int, col: int) -> void:
	if board.place(row, col):
		audio.cue(3 if board.result < 0 else 6)
		_show_board()


func _show_board() -> void:
	var side := "黑棋" if board.turn == 1 else "白棋"
	%Hint.text = "第 %d 手 · 轮到%s" % [board.moves + 1, side]
	%Footer.text = "同屏轮流落子 · 横、竖或斜线连成五子获胜"
	if board.result >= 0:
		%Hint.text = ["平局", "黑棋获胜！", "白棋获胜！"][board.result]
		%Footer.text = "共 %d 手 · 点击下方按钮再开一局" % board.moves
	field.set_position_data(board.grid, board.result < 0, board.last_move)


func _guide(hint: String, footer: String) -> void:
	%Hint.text = sample.finished if sample.finished else hint
	%Footer.text = footer


func _refresh() -> void:
	# 保留上一帧的数据，供界面判断哪些图块或按钮发生了变化。
	field.receive(sample.data.duplicate(true), sample.finished.is_empty(), elapsed)


func _play(action: Dictionary) -> void:
	sample.act(action, elapsed)
	if sample.key == "ice":
		started = Time.get_ticks_msec()
		elapsed = 0
	_refresh()


func _process(_delta: float) -> void:
	if sample == null:
		return
	elapsed = Time.get_ticks_msec() - started
	if sample.advance(elapsed):
		_refresh()
	field.tick(elapsed)
