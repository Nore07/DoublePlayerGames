extends Control

signal played(action: Dictionary)

const Catalog := preload("res://arcade/catalog.gd")
const PlayerProfile := preload("res://arcade/player_profile.gd")
const Sounds := preload("res://arcade/sounds.gd")
const Races := preload("res://arcade/races.gd")
const Maze := preload("res://arcade/maze.gd")
const Rhythm := preload("res://arcade/rhythm.gd")
const Jump := preload("res://arcade/jump.gd")
const Timing := preload("res://arcade/timing.gd")
const Ice := preload("res://arcade/ice.gd")
const Drawing := preload("res://arcade/drawing.gd")
const Cards := preload("res://ui/arcade_cards.tscn")
const Digits := preload("res://arcade/digits.gd")
const Memory := preload("res://arcade/memory.gd")
const Duels := preload("res://arcade/duels.gd")
const Crane := preload("res://arcade/crane.gd")
const Snake := preload("res://arcade/snake.gd")
const Penguin := preload("res://arcade/penguin.gd")
const Fruit := preload("res://arcade/fruit.gd")
const Bomb := preload("res://arcade/bomb.gd")
const Dots := preload("res://arcade/dots.gd")
const Cake := preload("res://arcade/cake.gd")
const Dive := preload("res://arcade/dive.gd")
const Arena := preload("res://arcade/arena.gd")
const Blocks := preload("res://arcade/blocks.gd")
const Race := preload("res://arcade/race.gd")
const Locks := preload("res://arcade/locks.gd")
const Jungle := preload("res://arcade/jungle.gd")

var audio := Sounds.new()
var snapshot: Dictionary = {}
var key := ""
var seat := 0
var connected := false
var field: Control
var seq := 0
var left := 0
var stamp := 0
var last_count := 4
var hint := ""
var footer := ""


func _ready() -> void:
	add_child(audio)


func sync(state: Dictionary, online: bool) -> void:
	var changed: bool = snapshot.get("version", -1) != state.version
	if changed:
		stamp = Time.get_ticks_msec()
		left = int(state.turn_remaining_ms)
	elif connected and not online:
		left = _remaining()
	snapshot = state
	connected = online and state.online.size() == 2
	key = state.game_id
	seat = int(state.seat)
	seq = maxi(seq, int(state.last_seq))
	%Heading.text = Catalog.title(key)
	%Badge.texture = Catalog.icon(key)
	%Resign.text = "结束" if key in Catalog.SHARED else "认输"
	%Resign.disabled = not connected or state.countdown
	var party: Variant = state.series
	%Series.visible = party != null
	if party != null:
		%Series.text = "第 %d / 5 局   ·   派对积分  %d 比 %d" % [party.index, party.scores[seat], party.scores[1-seat]]
	%Countdown.visible = state.countdown
	%Scores.visible = not state.countdown and key not in Catalog.SHARED and key not in ["digits", "bomb"]
	if state.countdown:
		%Rules.text = Catalog.rules(key, int(state.get("catalog", 1)))
		%Poster.texture = Catalog.icon(key)
		hint = "即将开始"
		footer = Catalog.tag(key, int(state.get("catalog", 1)))
	else:
		var g: Dictionary = state.mini
		if not field:
			_install_field()
		%NameOne.text = "我"
		%NameTwo.text = state.players[1-seat]
		%RoleOne.texture = PlayerProfile.seat_texture(state, seat)
		%RoleTwo.texture = PlayerProfile.seat_texture(state, 1 - seat)
		var values: Array = g.scores
		if key == "maze":
			values = g.moves if int(state.get("catalog", 1)) >= 5 else g.left
		%ScoreOne.text = str(int(values[seat]))
		%ScoreTwo.text = str(int(values[1-seat]))
		if key == "penguin":
			%ScoreOne.text = "锁定" if g.locked[seat] else "…"
			%ScoreTwo.text = "锁定" if g.locked[1-seat] else "…"
		elif key == "jungle":
			%ScoreOne.text = "行动" if int(g.turn) == seat else "…"
			%ScoreTwo.text = "行动" if int(g.turn) != seat else "…"
		elif key == "chase":
			%ScoreOne.text = "%.1fs" % (g.scores[seat] / 10.0)
			%ScoreTwo.text = "%.1fs" % (g.scores[1-seat] / 10.0)
		field.receive(g, connected, _elapsed())
	_refresh_text()
	_process(0.0)


static func create_field(id: String) -> Control:
	match id:
		"maze":
			return Maze.new()
		"puzzle", "odd", "kitchen":
			return Races.new()
		"jump":
			return Jump.new()
		"rhythm":
			return Rhythm.new()
		"light":
			return Timing.new()
		"ice":
			return Ice.new()
		"draw":
			return Drawing.new()
		"quiz", "chat":
			return Cards.instantiate()
		"digits":
			return Digits.new()
		"memory":
			return Memory.new()
		"penalty", "auction":
			return Duels.new()
		"crane":
			return Crane.new()
		"snake":
			return Snake.new()
		"penguin":
			return Penguin.new()
		"fruit":
			return Fruit.new()
		"bomb":
			return Bomb.new()
		"dots":
			return Dots.new()
		"cake":
			return Cake.new()
		"dive":
			return Dive.new()
		"paint", "chase":
			return Arena.new()
		"blocks":
			return Blocks.new()
		"race":
			return Race.new()
		"locks":
			return Locks.new()
		"jungle":
			return Jungle.new()
	return null


static func configure_field(target: Control, state: Dictionary, actions: VBoxContainer) -> void:
	target.configure(state.game_id, int(state.seat), actions)
	if state.game_id in ["maze", "jump"]:
		# These pieces represent the actual players in both live and final views.
		for i in 2:
			target.pieces[8 + i] = PlayerProfile.seat_texture(state, i)


func _install_field() -> void:
	field = create_field(key)
	%Arena.add_child(field)
	field.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	field.played.connect(_send)
	field.cue.connect(audio.cue)
	field.message.connect(_set_text)
	configure_field(field, snapshot, %Controls)
	audio.cue(5)


func _set_text(primary: String, secondary: String) -> void:
	hint = primary
	footer = secondary
	_refresh_text()


func _refresh_text() -> void:
	%Hint.text = hint if connected else "已暂停 · 等待双方重新连接"
	%Footer.text = footer if connected else "60 秒内重连可继续"
	%Footer.visible = not %Footer.text.is_empty()


func _send(payload: Dictionary) -> void:
	if not connected or snapshot.countdown or snapshot.finished:
		return
	seq += 1
	payload.merge({"type": "play", "round_id": int(snapshot.round_id),
		"step": int(snapshot.mini.step), "seq": seq}, true)
	played.emit(payload)


func _remaining() -> int:
	return maxi(0, left - (Time.get_ticks_msec() - stamp)) if connected else left


func _elapsed() -> int:
	return maxi(0, int(snapshot.mini.duration_ms) - _remaining())


func _process(_delta: float) -> void:
	if snapshot.is_empty():
		return
	var ms := _remaining()
	if not snapshot.countdown and snapshot.mini.has("ticks") and snapshot.mini.phase == "play":
		ms += (int(snapshot.mini.ticks) - 1) * int(snapshot.mini.tick_ms)
	if not snapshot.countdown and key == "locks" and snapshot.mini.phase == "open":
		ms = int(snapshot.mini.remaining)
	var seconds := ceili(ms / 1000.0)
	%Timer.visible = not snapshot.countdown and int(snapshot.mini.duration_ms) > 0 and connected and key != "light"
	if %Timer.visible:
		var label := "%02d:%02d" % [seconds / 60, seconds % 60]
		if %Timer.text != label:
			%Timer.text = label
			%Timer.add_theme_color_override("font_color", Color("#ff9b7a") if seconds <= 3 else Color("#f4bd71"))
	if snapshot.countdown:
		if seconds != last_count:
			last_count = seconds
			%Number.text = str(maxi(1, seconds))
			if seconds > 0 and connected:
				audio.cue(2)
	elif field and connected:
		field.tick(_elapsed())
