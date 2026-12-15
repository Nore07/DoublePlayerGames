extends Control

signal closed

const Catalog := preload("res://arcade/catalog.gd")
const Match := preload("res://arcade/match.gd")
const Rules := preload("res://lan/rules.gd")
const Room := preload("res://lan/room.gd")
const Wire := preload("res://lan/wire.gd")
const Partner := preload("res://lan/practice_partner.gd")
const Board := preload("res://board.gd")
const Sounds := preload("res://arcade/sounds.gd")

var games := []
var index := 0
var key := ""
var game
var field: Control
var seat := 0
var avatar := ""
var audio := Sounds.new()
var clock := 0
var _generation := 0


func _ready() -> void:
	add_child(audio)
	%Back.pressed.connect(closed.emit)
	%Reset.pressed.connect(_open)
	%Swap.pressed.connect(_change_seat)
	%Next.pressed.connect(_next)


func start(id: String, pool: Array, face: String) -> void:
	avatar = face
	games = Room.pick_five(Catalog.FAST if pool.is_empty() else pool) if id == "party" else [id]
	_open()


func _next() -> void:
	if index+1 == games.size():
		closed.emit()
		return
	index += 1
	_open()


func _change_seat() -> void:
	if not game.finished and key in ["crane","locks"]:
		seat = 1-seat
		_refresh()


func _open() -> void:
	_generation += 1
	for container in [%Arena,%Controls]:
		for child in container.get_children():
			container.remove_child(child)
			child.queue_free()
	key = games[index]
	game = Rules.make(key,false)
	game.start(key,0)
	seat = 0
	%Heading.text = Catalog.title(key)
	%Badge.texture = Catalog.icon(key)
	%Series.text = "同屏轮流" if key in Catalog.HOTSEAT else "单机练习"
	if games.size()>1:
		%Series.text = "预览 %d / %d" % [index+1,games.size()]
	%Next.visible = games.size()>1
	%Next.text = "结束预览" if index+1==games.size() else "下一款 ›"
	%Swap.visible = key in ["crane","locks"]
	%Swap.disabled = false
	%Reset.text = "重来" if games.size()>1 else "重新开局"
	field = Board.new() if key=="gomoku" else Match.create_field(key)
	%Arena.add_child(field)
	field.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if key=="gomoku":
		field.played.connect(_place)
	else:
		field.played.connect(_play)
		field.cue.connect(audio.cue)
		field.message.connect(_guide)
		Match.configure_field(field,{"game_id":key,"seat":0,"avatars":[avatar, "bunny" if avatar!="bunny" else "tabby"]},%Controls)
		Partner.prepare(game)
	clock = Time.get_ticks_msec()
	_refresh()


func _place(row: int, col: int) -> void:
	if not game.finished and game.act(game.turn,{"type":"move","row":row,"col":col},0):
		audio.cue(6 if game.finished else 3)
		_refresh()


func _play(payload: Dictionary) -> void:
	if game.finished:
		return
	var data := Wire.decode(Wire.encode(payload),Wire.MAX_INPUT)
	if not data.is_empty() and game.act(seat,data,game.elapsed):
		Partner.prepare(game)
	# 避免在按钮回调内直接移除控制栏。
	_refresh.call_deferred(_generation)


func _refresh(expected := -1) -> void:
	if not is_inside_tree() or (expected!=-1 and expected!=_generation):
		return
	if key=="gomoku":
		var d: Dictionary = game.details(0)
		var role := "黑棋" if game.turn==0 else "白棋"
		field.set_position_data(game.board,not game.finished,d.last_move)
		%Progress.text = "同屏对弈 · 15 × 15"
		%Hint.text = "第 %d 手 · 轮到%s" % [game.moves.size()+1,role]
		%Footer.text = "两人轮流落子，横、竖或斜线先连五子获胜"
		if game.finished:
			%Hint.text = "平局" if game.winner==null else role+"获胜！"
			%Footer.text = "共 %d 手 · 可重新开局" % game.moves.size()
		return
	var data: Dictionary = game.view(seat)
	if key in Catalog.HOTSEAT:
		seat = int(data.turn)
		data = game.view(seat)
	field.seat = seat
	if key=="crane":
		%Swap.text = "切到上下" if seat==0 else "切到左右"
	elif key=="locks":
		%Swap.text = "切到橙色" if seat==0 else "切到蓝色"
	field.receive(JSON.parse_string(JSON.stringify(data)),not game.finished,game.elapsed)
	_set_progress()
	if game.finished:
		%Swap.disabled = true
		%Hint.text = _result()
		%Footer.text = "本次练习结束，可重新开局"


func _result() -> String:
	if key in Catalog.HOTSEAT:
		return "平局" if game.winner==null else "玩家 %d 获胜" % (int(game.winner)+1)
	if key in ["crane","locks"]:
		return "挑战成功" if game.end_reason=="complete" else "时间到"
	if key=="draw":
		return "画图练习结束"
	if key=="chat":
		return "聊完了 5 个话题"
	if key=="digits":
		return "本次猜中了！" if game.scores[0] else "本次未猜中"
	if key=="maze":
		return "到达终点！" if game.end_reason!="timeout" else "时间到"
	return "本次练习结束 · 得分 %d" % game.scores[0]


func _guide(hint: String, footer: String) -> void:
	if game.finished:
		return
	%Hint.text = hint
	%Footer.text = footer
	if key=="draw":
		%Footer.text = "单机练画 · 按题目作画，时间到后换题"
	elif key in ["locks","crane"]:
		%Footer.text = "可随时切换另一方操作"


func _set_progress() -> void:
	var info := "单机练习"
	if key in Catalog.HOTSEAT:
		info = "玩家 %d 操作" % (seat+1) if not game.finished else "同屏轮流"
		if key!="bomb":
			info += "  ·  %d 比 %d" % [game.scores[0],game.scores[1]]
	elif key in ["quiz","chat"]:
		info = "练习搭档 · 示例回答"
	elif key in ["crane","locks"]:
		info = "双人操作练习"
	elif key in ["digits","penalty","auction","penguin","cake","dive","snake","paint","chase","light"]:
		info = "模拟对手  ·  %d 比 %d" % [game.scores[0],game.scores[1]]
	elif key=="maze":
		info = "本次移动 %d 步" % game.moves[0]
	elif key!="draw":
		info = "得分 %d" % game.scores[0]
	if not game.finished and game.duration>0 and key!="light" and game.duration>=3000:
		info += "  ·  %d 秒" % ceili(maxi(0,game.duration-game.elapsed)/1000.0)
	%Progress.text = info


func _process(_delta: float) -> void:
	if game==null or key=="gomoku" or game.finished:
		return
	var now := Time.get_ticks_msec()
	var delta := maxi(0,now-clock)
	clock = now
	var before: int = game.elapsed/1000
	if game.tick(delta) or Partner.advance(game):
		Partner.prepare(game)
		_refresh()
	elif before!=game.elapsed/1000:
		_set_progress()
	if not game.finished:
		field.tick(game.elapsed)
