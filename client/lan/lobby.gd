extends Control

signal closed

const Session := preload("res://lan/session.gd")
const Discovery := preload("res://lan/discovery.gd")
const Wire := preload("res://lan/wire.gd")
const Guide := preload("res://lan/guide.gd")
const Catalog := preload("res://arcade/catalog.gd")
const Match := preload("res://ui/lan_match.tscn")
const Board := preload("res://board.gd")
const ICONS := [8,9,7,6,0,4,5,2]
const PROFILE := "user://lan-profile.json"

var link := Session.new()
var finder := Discovery.new()
var choice := "gomoku"
var pool := []
var group_name := ""
var avatar := 0
var match_view: Control
var question := ""
var page := "Setup"
var game_list := ["gomoku","party"]
var last_history := ""
var keyboard := 0
var refresh_ip_at := 0


func _ready() -> void:
	add_child(link)
	link.updated.connect(_sync)
	link.ended.connect(_ended)
	for id in Catalog.GAMES:
		if id != "gomoku":
			game_list.append(id)
	%Back.pressed.connect(back)
	%Avatar.pressed.connect(_change_avatar)
	%Create.pressed.connect(_create)
	%Search.pressed.connect(_search)
	%Connect.pressed.connect(_connect_manual)
	%Address.text_submitted.connect(func(_text): _connect_manual())
	%PrevGame.pressed.connect(_choose.bind(-1))
	%NextGame.pressed.connect(_choose.bind(1))
	%Ready.pressed.connect(_ready_up)
	%Again.pressed.connect(_ready_up)
	%Return.pressed.connect(_ask.bind("leave"))
	%Confirm.pressed.connect(_confirm)
	%Cancel.pressed.connect(_dismiss)
	%Nickname.text_submitted.connect(func(_text): %Nickname.release_focus())
	_load_player()


func configure(id: String, choices: Array, group: String) -> void:
	choice = id
	pool = choices
	group_name = group
	_choose(0)
	_page("Setup")


func _load_player() -> void:
	var player := {}
	if FileAccess.file_exists(PROFILE):
		var file := FileAccess.open(PROFILE,FileAccess.READ)
		if file:
			player = Wire.decode(file.get_buffer(512),512)
	if Wire.valid_profile(player) and player.icon in ICONS:
		%Nickname.text = player.name
		avatar = ICONS.find(player.icon)
	else:
		%Nickname.text = "小猫%03d" % randi_range(1,999)
	%Avatar.icon = Catalog.piece(ICONS[avatar])


func _player() -> Dictionary:
	var profile := {"name":%Nickname.text.strip_edges(),"icon":ICONS[avatar]}
	if not Wire.valid_profile(profile):
		_notice("请填写 1 至 10 个字的昵称")
		%Nickname.grab_focus()
		return {}
	if not link.local_test:
		var file := FileAccess.open(PROFILE,FileAccess.WRITE)
		if file:
			file.store_buffer(Wire.encode(profile))
	%Nickname.release_focus()
	return profile


func _choose(direction: int) -> void:
	choice = game_list[posmod(game_list.find(choice)+direction,game_list.size())]
	%Icon.texture = Guide.icon(choice)
	%ChoiceTitle.text = Guide.title(choice)
	%ChoiceHint.text = Guide.RULES[choice]
	if choice == "party":
		%ChoiceHint.text = group_name + " · " + str(pool.size()) + " 款候选。可在大厅的五局派对页更换游戏组。"


func _change_avatar() -> void:
	avatar = (avatar+1)%ICONS.size()
	%Avatar.icon = Catalog.piece(ICONS[avatar])


func _notice(text: String) -> void:
	%Notice.text = text
	%Notice.visible = not text.is_empty()


func _page(next_page: String) -> void:
	var changed := next_page != page
	page = next_page
	if page != "Browse":
		finder.stop()
	if page != "Play" and match_view:
		remove_child(match_view)
		match_view.queue_free()
		match_view = null
	if page != "Play" and question == "resign":
		_dismiss()
	%Safe.visible = page != "Play"
	for child in %Pages.get_children():
		child.visible = child.name == page
	if changed:
		%Scroll.scroll_vertical = 0
		_notice("")
	%Title.text = {"Setup":"局域网联机","Browse":"查找好友","Room":"好友房间","Result":"本局成绩","Play":""}[page]
	%Mode.text = "热点 / Wi-Fi"
	%Back.text = "‹ 返回" if page in ["Setup","Browse"] else "‹ 离开"


func _create() -> void:
	var player := _player()
	if player.is_empty():
		return
	last_history = ""
	var err := link.create(choice,pool,player)
	if err != OK:
		_notice("建房失败，请确认网络权限和端口是否可用")


func _search() -> void:
	if _player().is_empty():
		return
	_page("Browse")
	%Address.clear()
	%Address.editable = true
	%Connect.disabled = false
	%Connect.text = "加入房间"
	if finder.search(link.port+1,link.local_test) != OK:
		_notice("当前设备无法自动搜索，请尝试手动加入")
	_rooms()


func _rooms() -> void:
	for child in %Rooms.get_children():
		%Rooms.remove_child(child)
		child.queue_free()
	%SearchHint.text = "自动刷新中 · 让好友先创建房间" if finder.found.is_empty() else "请核对房主昵称与游戏，再点房间加入。"
	for ip in finder.found:
		var offer: Dictionary = finder.found[ip]
		var btn := Button.new()
		btn.icon = Catalog.piece(offer.owner.icon)
		btn.expand_icon = true
		btn.add_theme_constant_override("icon_max_width",45)
		btn.text = "%s · %s\n%s" % [offer.owner.name,Guide.title(offer.game),ip]
		btn.theme_type_variation = &"ArcadeTab"
		btn.custom_minimum_size.y = 80
		btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		btn.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		btn.pressed.connect(_join.bind(ip))
		%Rooms.add_child(btn)


func _connect_manual() -> void:
	_join(%Address.text.strip_edges())


func _join(ip: String) -> void:
	if link.status == "connecting":
		return
	if not Discovery.local_ip(ip):
		_notice("请输入房主显示的局域网 IPv4 地址")
		return
	%Address.release_focus()
	%Address.text = ip
	last_history = ""
	if link.connect_to(ip,_player()) != OK:
		_notice("无法发起连接，请检查网络权限")
		return
	finder.stop()
	%Connect.disabled = true
	%Address.editable = false
	%Connect.text = "正在连接…"
	_notice("正在加入房间，点返回可取消")


func _ready_up() -> void:
	if link.status == "online":
		%Ready.disabled = true
		%Again.disabled = true
		link.send({"op":"ready"})


func _sync() -> void:
	if link.status == "connecting":
		return
	if link.status == "paused":
		if match_view:
			match_view.freeze()
		_ask("pause")
		return
	if question == "pause":
		_dismiss()
	var state: Dictionary = link.state
	match state.phase:
		"waiting","countdown":
			_page("Room")
			_show_room(state)
		"play":
			if not match_view:
				_page("Play")
				match_view = Match.instantiate()
				add_child(match_view)
				move_child(%Modal,-1)
				match_view.resign.connect(_ask.bind("resign"))
				match_view.start(link)
			match_view.sync(state)
		"result":
			_page("Result")
			_show_result(state)


func _show_room(s: Dictionary) -> void:
	var counting: bool = s.phase == "countdown"
	var selected: String = "party" if s.party and not counting else s.game
	%Mode.text = ("房主" if link.hosting else "好友") + (" · 1/2" if s.players[1] == null else " · 2/2")
	%RoomIcon.texture = Guide.icon(selected)
	%RoomGame.text = Guide.title(selected)
	%Description.text = Guide.RULES[selected]
	for i in 2:
		var player: Variant = s.players[i]
		var avatar_view: TextureRect = [%PortraitOne,%PortraitTwo][i]
		avatar_view.texture = Catalog.piece(player.icon) if player != null else null
		var nick: Label = [%NameOne,%NameTwo][i]
		nick.text = player.name if player != null else "等待好友"
		var label: Label = [%StateOne,%StateTwo][i]
		var role := "房主" if i == 0 else "好友"
		if i == s.seat:
			role += "（我）"
		label.text = role + (" · 已准备" if counting or s.ready[i] else "") if player != null else "空位"
	%Ready.visible = not counting
	%Countdown.visible = counting
	%Ready.disabled = s.players[1] == null or s.ready[s.seat]
	%Ready.text = "等好友加入" if s.players[1] == null else ("已准备 · 等待好友" if s.ready[s.seat] else "准备")
	%HostIP.visible = link.hosting and s.players[1] == null
	if %HostIP.visible:
		_show_ip()
	if counting:
		%Instruction.text = ("派对第 %d / 5 局" % s.index) if s.party else "即将开始"
		%Countdown.text = str(maxi(1,ceili(link.countdown()/1000.0)))
	elif s.players[1] == null:
		%Instruction.text = "让好友连入同一网络，打开「局域网」查找房间。" if link.discovery_ok else "自动发现不可用，请让好友手动输入下方地址。"
	else:
		%Instruction.text = "核对玩家后，两人都点准备即可开始。"


func _show_ip() -> void:
	var ips := PackedStringArray([Discovery.LOOPBACK]) if link.local_test else Discovery.addresses()
	%HostIP.text = "房主 IP  " + "  /  ".join(ips) if ips.size() else "请先开启热点或连接 Wi-Fi，再查看网络 IP"


func _show_result(s: Dictionary) -> void:
	var final_round: bool = s.party and s.index == 5
	var seat: int = s.seat
	%Mode.text = "第 %d / 5 局" % s.index if s.party else "单局"
	%Title.text = "派对总成绩" if final_round else "本局成绩"
	var item: Dictionary = s.history.back()
	var winner: int = item.winner
	if final_round:
		winner = -1 if s.total[0] == s.total[1] else (0 if s.total[0] > s.total[1] else 1)
	%Outcome.text = Guide.result(winner,seat)
	%Prize.texture = Guide.CUP if final_round else Catalog.icon(s.game)
	var show_board: bool = s.game == "gomoku" and not s.party
	%Prize.size_flags_vertical = Control.SIZE_FILL if show_board else Control.SIZE_EXPAND_FILL
	%History.size_flags_vertical = Control.SIZE_EXPAND_FILL if show_board else Control.SIZE_FILL
	%Reason.text = "五局结束 · 合作和聊天不计分" if final_round else item.summary
	%Points.visible = s.party or (s.game not in ["gomoku","draw","chat"])
	var values: Array = s.total if s.party else item.scores
	%Points.text = ("派对积分  " if s.party else "") + "我 %d  :  %d 好友" % [values[seat],values[1-seat]]
	if last_history != s.stamp:
		last_history = s.stamp
		for child in %History.get_children():
			%History.remove_child(child)
			child.queue_free()
		if s.party:
			for i in s.history.size():
				var result: Dictionary = s.history[i]
				var row := Label.new()
				row.text = "%d  ·  %s     %s" % [i+1,Catalog.title(result.game),Guide.result(result.winner,seat)]
				row.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				%History.add_child(row)
		elif show_board:
			var board := Board.new()
			board.custom_minimum_size.y = 242
			board.size_flags_vertical = Control.SIZE_EXPAND_FILL
			board.set_position_data(s.data.grid,false,s.data.last)
			%History.add_child(board)
	%Again.disabled = s.ready[seat]
	%Again.text = "再来一局" if not s.party else ("再来一轮" if final_round else "准备下一局")
	%Confirmation.text = "等待好友确认" if s.ready[seat] else ("好友已准备" if s.ready[1-seat] else "双方确认后继续")


func _ended(reason: String) -> void:
	_dismiss()
	_page("Setup")
	_notice(reason)


func _ask(kind: String) -> void:
	question = kind
	%Modal.show()
	%Cancel.visible = kind != "pause"
	%Confirm.text = "离开房间"
	%Cancel.text = "继续游戏" if page == "Play" else "取消"
	if kind == "pause":
		%Question.text = "对局暂停"
		%Detail.text = "等待重新连接…"
	elif kind == "resign":
		var shared: bool = link.state.game in ["chat","draw"]
		%Question.text = "提前结束本局？" if shared else "确认认输？"
		%Confirm.text = "结束本局" if shared else "确认认输"
		%Detail.text = "本局不计胜负。" if shared else "本局将判好友获胜。"
	else:
		%Question.text = "确认离开房间？"
		%Detail.text = "双方将离开本房间，当前赛程不保留。"


func _confirm() -> void:
	var kind := question
	_dismiss()
	if kind == "resign":
		link.send({"op":"resign"})
	else:
		link.stop()
		_page("Setup")


func _dismiss() -> void:
	question = ""
	%Modal.hide()


func back() -> void:
	if question:
		if question != "pause":
			_dismiss()
	elif page == "Setup":
		closed.emit()
	elif page == "Browse":
		link.stop()
		_page("Setup")
	else:
		_ask("leave")


func _process(_delta: float) -> void:
	if page == "Browse" and finder.pump(Time.get_ticks_msec()):
		_rooms()
	if question == "pause":
		var hint := "等待好友重新连接" if link.hosting else "正在尝试重新连接"
		%Detail.text = "%s · 剩余 %d 秒" % [hint,link.seconds_left()]
	elif page == "Room" and %Countdown.visible:
		%Countdown.text = str(maxi(1,ceili(link.countdown()/1000.0)))
	if page == "Room" and %HostIP.visible and Time.get_ticks_msec() >= refresh_ip_at:
		refresh_ip_at = Time.get_ticks_msec() + 3000
		_show_ip()
	if OS.get_name() == "Android":
		var input: LineEdit = %Nickname if %Nickname.has_focus() else %Address
		var height := DisplayServer.virtual_keyboard_get_height() if input.has_focus() else 0
		if height != keyboard:
			keyboard = height
			%Safe.offset_bottom = -size.y*height/maxi(1,DisplayServer.window_get_size().y)
			if height:
				%Scroll.ensure_control_visible.call_deferred(input)


func _exit_tree() -> void:
	finder.stop()
