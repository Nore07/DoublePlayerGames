extends Control

signal resign

const Catalog := preload("res://arcade/catalog.gd")
const Sounds := preload("res://arcade/sounds.gd")
const Fields := preload("res://arcade/fields.gd")
const Session := preload("res://lan/session.gd")

var link: Session
var field: Control
var audio := Sounds.new()
var key: String
var seat: int
var last_move := 0


func start(session: Session) -> void:
	link = session
	key = link.state.game
	seat = link.state.seat
	add_child(audio)
	%Back.text = "结束" if key in ["draw", "chat"] else "认输"
	%Back.pressed.connect(resign.emit)
	%Badge.texture = Catalog.icon(key)
	%Heading.text = Catalog.title(key)
	var player: Dictionary = link.state.players[seat]
	var friend: Dictionary = link.state.players[1-seat]
	%MineName.text = "我 · " + player.name
	%OtherName.text = friend.name
	%MineIcon.texture = Catalog.piece(player.icon)
	%OtherIcon.texture = Catalog.piece(friend.icon)
	%PartyStatus.visible = link.state.party
	field = Fields.build(key)
	%Arena.add_child(field)
	field.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if key == "gomoku":
		field.played.connect(_place)
	else:
		field.played.connect(link.send)
		field.cue.connect(audio.cue)
		field.message.connect(_guide)
		field.configure(key,seat,%Controls)


func _guide(primary: String, secondary: String) -> void:
	%Hint.text = primary
	%Footer.text = secondary


func _place(row: int, col: int) -> void:
	if link.status == "online" and field.active:
		field.active = false
		link.send({"op":"place","row":row,"col":col})


func _score(data: Dictionary, who: int) -> String:
	match key:
		"gomoku": return "黑棋" if who == data.black else "白棋"
		"maze": return "余%d步" % data.scores[who]
		"kitchen": return "%d单" % data.served[who]
		"puzzle": return "%d/9" % data.scores[who]
		"draw": return "%d/4" % data.scores[who]
		"chat": return "已答" if data.locked[who] else "…"
	return "%d分" % data.scores[who]


func sync(s: Dictionary) -> void:
	var data: Dictionary = s.data
	%MineValue.text = _score(data,seat)
	%OtherValue.text = _score(data,1-seat)
	if s.party:
		%PartyStatus.text = "第 %d / 5 局   ·   派对积分   我 %d  :  %d 好友" % [s.index,s.total[seat],s.total[1-seat]]
	if key != "gomoku":
		field.receive(data,link.status == "online",link.elapsed())
		return
	if data.moves > last_move:
		audio.cue(3)
		last_move = data.moves
	var my_turn: bool = data.turn == seat
	var stone := "黑棋" if seat == data.black else "白棋"
	_guide("第 %d 手 · " % (data.moves+1) + ("轮到你落子" if my_turn else "等待好友落子"),
			"你执%s · 横、竖或斜线连成五子获胜" % stone)
	field.set_position_data(data.grid, my_turn and link.status == "online", data.last)


func freeze() -> void:
	if key == "gomoku":
		field.active = false
	else:
		field.receive(link.state.data,false,link.elapsed())
	%Series.text = "暂停"


func _process(_delta: float) -> void:
	if not field or link.status != "online" or link.state.phase != "play":
		return
	var ms := link.elapsed()
	var duration: int = link.state.duration
	if duration > 0:
		var left := maxi(0,ceili((duration-ms)/1000.0))
		%Series.text = "%02d:%02d" % [left/60,left%60]
	else:
		%Series.text = "联机中"
	if key != "gomoku":
		field.tick(ms)
