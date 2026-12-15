extends Control

const Service := preload("res://guest_service.gd")
const Catalog := preload("res://arcade/catalog.gd")
const PlayerProfile := preload("res://arcade/player_profile.gd")
const GUEST_SCENE := preload("res://ui/guest.tscn")
const PRACTICE_SCENE := preload("res://ui/practice.tscn")
const LAN_JOIN_SCENE := preload("res://ui/lan_join.tscn")
const Discovery := preload("res://lan/discovery.gd")
const LOBBY_SCENE := preload("res://ui/lobby.tscn")
const PROFILE_SCENE := preload("res://ui/profile.tscn")
const NOTICES_SCENE := preload("res://ui/notices.tscn")
const FRIEND_ROOM_SCENE := preload("res://ui/friend_room.tscn")
const GOMOKU_MATCH_SCENE := preload("res://ui/gomoku_match.tscn")
const ARCADE_MATCH_SCENE := preload("res://ui/arcade_match.tscn")
const RESULT_SCENE := preload("res://ui/arcade_result.tscn")
const MATCH_DIALOG_SCENE := preload("res://ui/match_dialog.tscn")
const TURN_WARNING_SECONDS := 3
const TURN_WARNING_COLOR := Color("#ff9b7a")
const FORM_ACTIONS := {"guest": "%Submit", "rename": "%Submit"}

var service := Service.new()
var screen_view: Control
var join_dialog: Control
var notice: Label
var page := ""
var state: Dictionary = {}
var players: Array[Label] = []
var player_faces: Array[TextureRect] = []
var player_roles: Array[Label] = []
var player_presence: Array[Label] = []
var board: Control
var action: Button
var status: Label
var turn_timer: Label
var turn_cue: Label
var turn_warning: AudioStreamPlayer
var waiting_for_action := false
var match_controls: HBoxContainer
var undo_button: Button
var draw_button: Button
var resign_button: Button
var room_mode_label: Label
var selected_gomoku_mode := "fast"
var party_tab := false
var gomoku_mode_title: Label
var gomoku_mode_detail: Label
var match_modal: ColorRect
var modal_kind := ""
var modal_buttons: Array[Button] = []
var modal_timer_label: Label
var match_status := ""
var turn_remaining_at_snapshot_ms := 0
var turn_snapshot_ticks := 0
var in_reading_period := false
var last_warned_second := TURN_WARNING_SECONDS + 1
var offer_remaining_at_snapshot_ms := 0
var offer_snapshot_ticks := 0


func _ready() -> void:
	if OS.get_name() == "Android":
		get_viewport().size_changed.connect(_fit_phone)
	add_child(service)
	service.match_state_changed.connect(_on_match_state)
	service.connection_changed.connect(_on_connection)
	service.configure()
	if service.nickname.is_empty():
		_show_nickname()
	else:
		_show_lobby()


func _process(_delta: float) -> void:
	_refresh_live_timers()
	if (page in FORM_ACTIONS or join_dialog != null) and OS.get_name() == "Android":
		var keyboard := DisplayServer.virtual_keyboard_get_height()
		var pixels := maxi(1, DisplayServer.window_get_size().y)
		var covered := ceili(size.y * keyboard / pixels)
		if join_dialog:
			join_dialog.fit_keyboard(covered)
		else:
			_fit_form_keyboard(covered)


func _fit_form_keyboard(covered: int) -> void:
	var margins := screen_view.get_node("SafeMargins") as MarginContainer
	var bottom := -clampi(covered, 0, maxi(0, int(size.y) - 168))
	if is_equal_approx(margins.offset_bottom, bottom):
		return
	margins.offset_bottom = bottom
	var scroll := margins.get_node("Stack/Scroll") as ScrollContainer
	if bottom == 0:
		scroll.scroll_vertical = 0
		return
	# Wait for nested containers to reflow before revealing the submit button.
	await get_tree().process_frame
	if not is_instance_valid(margins) or not margins.is_inside_tree() or margins.offset_bottom != bottom:
		return
	scroll.ensure_control_visible(screen_view.get_node(FORM_ACTIONS[page]))
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit and scroll.is_ancestor_of(focus):
		scroll.ensure_control_visible(focus)


func _open_screen(name: String, layout: PackedScene) -> Control:
	_close_join()
	_close_match_modal()
	if is_instance_valid(screen_view):
		remove_child(screen_view)
		screen_view.queue_free()
	screen_view = layout.instantiate()
	add_child(screen_view)
	page = name
	notice = screen_view.get_node_or_null("%Notice") as Label
	if OS.get_name() == "Android":
		get_tree().quit_on_go_back = page not in ["rename", "lobby", "room", "practice", "arcade", "result", "profile", "notices"]
		_fit_phone()
	return screen_view


func _fit_phone() -> void:
	if not is_instance_valid(screen_view) or (page not in FORM_ACTIONS and page not in ["lobby", "room", "practice", "arcade", "result", "profile", "notices"]):
		return
	var margins := screen_view as MarginContainer if page == "notices" else screen_view.get_node_or_null("SafeMargins") as MarginContainer
	var window := Rect2i(DisplayServer.window_get_position(), DisplayServer.window_get_size())
	var safe := window.intersection(DisplayServer.get_display_safe_area())
	if not margins or not safe.has_area() or not window.has_area():
		return
	var unit := size / Vector2(window.size)
	var start := Vector2(safe.position - window.position) * unit
	var end := Vector2(window.end - safe.end) * unit
	var insets := {"margin_top": start.y, "margin_left": start.x, "margin_bottom": end.y, "margin_right": end.x}
	for edge in insets:
		if not margins.has_meta(edge):
			margins.set_meta(edge, margins.get_theme_constant(edge))
		margins.add_theme_constant_override(edge, maxi(int(margins.get_meta(edge)), ceili(insets[edge])))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree() and not get_tree().quit_on_go_back:
		_back()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and page not in ["guest", "match"]:
		get_viewport().set_input_as_handled()
		_back()


func _back() -> void:
	if join_dialog:
		_close_join()
	elif is_instance_valid(match_modal):
		_close_match_modal()
	elif page == "rename":
		_show_profile()
	elif page == "notices":
		screen_view.closed.emit()
	elif page == "lobby":
		if screen_view.editor.visible:
			screen_view.show_tab(true)
		elif not screen_view.get_node("%GameBox").visible:
			screen_view.show_tab(false)
		else:
			get_tree().quit()
	elif page == "practice":
		screen_view.closed.emit()
	elif page == "arcade":
		var exit_button := screen_view.get_node("%Resign") as Button
		if not exit_button.disabled:
			exit_button.pressed.emit()
	elif page in ["room", "result"]:
		_back_to_lobby()
	elif page == "profile":
		_show_lobby()


func _notice(message := "") -> void:
	if is_instance_valid(notice):
		notice.text = message
		notice.visible = not message.is_empty()


func _show_notices() -> void:
	var from_profile := page == "profile"
	var notices := _open_screen("notices", NOTICES_SCENE)
	notices.closed.connect(func():
		if from_profile:
			_show_profile()
		else:
			_show_nickname())


func _show_nickname(rename := false) -> void:
	var view := _open_screen("rename" if rename else "guest", GUEST_SCENE)
	var field := view.get_node("%Nickname") as LineEdit
	field.text = service.nickname
	if rename:
		view.get_node("%Heading").text = "修改昵称"
		view.get_node("%Intro").text = "好友在房间和对局里会看到这个名字"
		view.get_node("%Local").text = "只修改本机游客资料"
		view.get_node("%Submit").text = "保存昵称"
		view.get_node("%Back").text = "返回资料"
		view.get_node("%Back").pressed.connect(_show_profile)
	else:
		view.get_node("%Back").pressed.connect(_show_notices)
	var submit := func():
		if screen_view != view:
			return
		var error := service.enter_guest(field.text)
		if error:
			_notice(error)
		elif rename:
			_show_profile()
		else:
			_show_lobby()
	view.get_node("%Submit").pressed.connect(submit)
	field.text_submitted.connect(func(_text): submit.call())


func _show_lobby(message := "") -> void:
	var view := _open_screen("lobby", LOBBY_SCENE)
	view.get_node("%ProfileButton").pressed.connect(_show_profile)
	var details := view.get_node("%Details")
	gomoku_mode_title = details.get_node("%ModeTitle")
	gomoku_mode_detail = details.get_node("%ModeDetail")
	details.get_node("%PreviousMode").pressed.connect(_cycle_gomoku_mode.bind(-1))
	details.get_node("%NextMode").pressed.connect(_cycle_gomoku_mode.bind(1))
	_update_gomoku_mode_selector()
	view.create_requested.connect(func(key, pool): _room_request("", selected_gomoku_mode, key, pool))
	view.practice_requested.connect(_show_practice)
	view.tab_changed.connect(func(party): party_tab = party)
	view.confirm_delete.connect(func(title, remove):
		_show_match_modal("delete", "删除游戏组", "删除本机游戏组「%s」？" % title,
			"取消", _close_match_modal, "确认删除", func():
				_close_match_modal()
				remove.call()))
	view.configure(service.shelf_key, party_tab, service.nickname)
	view.get_node("%ProfileButton").icon = PlayerProfile.texture(service.player.avatar)
	view.get_node("%JoinRoom").pressed.connect(_show_lobby_join)
	_notice(message)


func _show_practice(key: String, pool: Array) -> void:
	if join_dialog:
		return
	var view := _open_screen("practice",PRACTICE_SCENE)
	view.closed.connect(func():
		_show_lobby()
		if key != "party":
			screen_view.show_details(key))
	view.start(key,pool,service.player.avatar)


func _cycle_gomoku_mode(direction: int) -> void:
	var modes := ["fast", "normal"]
	var current := modes.find(selected_gomoku_mode)
	selected_gomoku_mode = modes[posmod(current + direction, modes.size())]
	_update_gomoku_mode_selector()


func _update_gomoku_mode_selector() -> void:
	if not is_instance_valid(gomoku_mode_title) or not is_instance_valid(gomoku_mode_detail):
		return
	var fast := selected_gomoku_mode == "fast"
	gomoku_mode_title.text = "快棋" if fast else "正常"
	gomoku_mode_detail.text = "每步 5 秒 · 3 次读秒" if fast else "每步 20 秒 · 3 次读秒"


func _show_lobby_join() -> void:
	if page != "lobby" or join_dialog:
		return
	screen_view.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	join_dialog = LAN_JOIN_SCENE.instantiate()
	join_dialog.port = service.lan.port
	join_dialog.local_test = service.lan.local_test
	join_dialog.submitted.connect(_room_request)
	join_dialog.cancelled.connect(_close_join)
	add_child(join_dialog)


func _close_join() -> void:
	if not join_dialog:
		return
	remove_child(join_dialog)
	join_dialog.queue_free()
	join_dialog = null
	screen_view.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	screen_view.get_node("%JoinRoom").grab_focus()


func _show_profile() -> void:
	var view := _open_screen("profile", PROFILE_SCENE)
	view.configure(service.player, service.nickname)
	view.get_node("%Rename").pressed.connect(_show_nickname.bind(true))
	view.get_node("%About").pressed.connect(_show_notices)
	view.get_node("%Back").pressed.connect(_show_lobby)
	view.avatar_chosen.connect(func(id: String):
		_notice(service.choose_avatar(id))
		view.show_avatar(service.player.avatar))
	view.game_chosen.connect(func(key: String):
		party_tab = false
		_show_lobby()
		screen_view.show_details(key))


func _room_request(ip: String, mode := "normal", game := "gomoku", pool: Array = []) -> void:
	var error := service.open_lan(ip, mode, game, pool)
	if error:
		if join_dialog:
			join_dialog.retry(error)
		else:
			_notice(error)
		return
	state = {}
	waiting_for_action = false
	_show_room()
	_update_room()


func _back_to_lobby() -> void:
	service.leave_room()
	state = {}
	_show_lobby()


func _show_room() -> void:
	var view := _open_screen("room", FRIEND_ROOM_SCENE)
	view.get_node("%Back").pressed.connect(_back_to_lobby)
	room_mode_label = view.get_node("%RoomMode")
	_setup_lan_room(view)
	_bind_players(view)
	status = view.get_node("%Status")
	action = view.get_node("%Action")
	action.pressed.connect(_send_ready)


func _setup_lan_room(view: Control) -> void:
	view.get_node("%Heading").text = "局域网房间"
	var hosting := service.lan.hosting
	var ips := Discovery.addresses() if hosting else PackedStringArray([service.lan.address])
	if service.lan.local_test:
		ips = PackedStringArray([Discovery.LOOPBACK])
	var caption := view.get_node("%CodeCaption") as Label
	caption.text = "好友可在同一 Wi-Fi 或热点里搜房，或输入房主 IP" if hosting else "房主 IP"
	if hosting and not service.lan.discovery_ok:
		caption.text = "自动搜索不可用，请让好友手动输入房主 IP"
	var code := view.get_node("%RoomCode") as Label
	code.add_theme_font_size_override("font_size",24)
	code.text = "\n".join(ips)
	var copy := view.get_node("%CopyCode") as Button
	copy.visible = hosting and not ips.is_empty()
	copy.text = "复制房主 IP"
	copy.pressed.connect(func():
		DisplayServer.clipboard_set(code.text)
		_notice("已复制 " + code.text))
	if ips.size() > 1:
		code.text = ips[0]
		caption.text = "有多个网络，请选择与好友同网段的房主 IP"
		var change := view.get_node("%NextAddress") as Button
		change.visible = true
		change.pressed.connect(func():
			code.text = ips[(ips.find(code.text)+1)%ips.size()]
			_notice())


func _bind_players(view: Control) -> void:
	players = [view.get_node("%PlayerOneName"), view.get_node("%PlayerTwoName")]
	player_faces = [view.get_node("%PlayerOneAvatar"), view.get_node("%PlayerTwoAvatar")]
	player_roles = [view.get_node("%PlayerOneRole"), view.get_node("%PlayerTwoRole")]
	player_presence = [view.get_node("%PlayerOnePresence"), view.get_node("%PlayerTwoPresence")]


func _show_match() -> void:
	var view := _open_screen("match", GOMOKU_MATCH_SCENE)
	if str(state.get("mode", "normal")) == "fast":
		view.get_node("%Heading").text = "五子棋 · 快棋"
	if state.get("series") != null:
		var s: Dictionary = state.series
		var own := int(state.seat)
		view.get_node("%Heading").text = "快棋 %d/5 · %d 比 %d" % [s.index, s.scores[own], s.scores[1-own]]
	view.get_node("%Back").pressed.connect(_back_to_lobby)
	_bind_players(view)
	status = view.get_node("%Status")
	turn_timer = view.get_node("%TurnTimer")
	turn_cue = view.get_node("%TurnCue")
	turn_warning = view.get_node("%TurnWarning")
	board = view.get_node("%Board")
	board.played.connect(_play)
	match_controls = view.get_node("%MatchControls")
	undo_button = view.get_node("%Undo")
	draw_button = view.get_node("%Draw")
	resign_button = view.get_node("%Resign")
	undo_button.pressed.connect(func(): _send_match_action({"type": "offer", "offer": "undo"}))
	draw_button.pressed.connect(func(): _send_match_action({"type": "offer", "offer": "draw"}))
	resign_button.pressed.connect(_confirm_resignation)
	action = view.get_node("%Action")
	action.pressed.connect(_send_ready)


func _show_arcade() -> void:
	var view := _open_screen("arcade", ARCADE_MATCH_SCENE)
	view.played.connect(service.send_action)
	view.get_node("%Resign").pressed.connect(func():
		if service.lan.status == "paused":
			_show_match_modal("leave-lan", "退出局域网房间", "退出后无法恢复这局游戏。", "等待重连",
				_close_match_modal, "确认退出", _back_to_lobby)
			return
		var shared: bool = state.game_id in Catalog.SHARED
		var message := "两人将提前结束这次活动。" if shared else "本局结束，对方获胜。"
		_show_match_modal("mini-resign", "结束本局" if shared else "确认认输", message,
			"继续游戏", _close_match_modal, "确认结束" if shared else "确认认输", func():
				_close_match_modal()
				_send_match_action({"type": "resign"})))


func _show_result() -> void:
	var view := _open_screen("result", RESULT_SCENE)
	view.present(state)
	view.get_node("%Back").pressed.connect(_back_to_lobby)
	view.get_node("%Action").pressed.connect(_send_ready)


func _on_match_state(snapshot: Dictionary) -> void:
	var gomoku: bool = snapshot.get("game_id", "gomoku") == "gomoku"
	var changed: bool = (state.get("code") != snapshot.get("code")
		or state.get("round_id") != snapshot.get("round_id")
		or state.get("abandoned") != snapshot.get("abandoned")
		or state.get("seat") != snapshot.get("seat"))
	if gomoku:
		_track_reading_period(snapshot)
	state = snapshot
	party_tab = state.get("series") != null
	turn_remaining_at_snapshot_ms = int(state.get("turn_remaining_ms", 0))
	turn_snapshot_ticks = Time.get_ticks_msec()
	offer_remaining_at_snapshot_ms = int(state.get("offer_remaining_ms", 0))
	offer_snapshot_ticks = Time.get_ticks_msec()
	waiting_for_action = false
	if state.get("started", false):
		if not state.finished and not state.get("countdown", false):
			service.player.remember(state.get("game_id", "gomoku"))
		if state.finished and (not gomoku or state.get("series") != null):
			if page != "result" or changed:
				_show_result()
		elif not gomoku:
			if page != "arcade" or changed:
				_show_arcade()
		elif page != "match" or changed:
			_show_match()
	_notice()
	_update_room()


func _track_reading_period(snapshot: Dictionary) -> void:
	var same_turn: bool = (
		state.get("started", false) and snapshot.get("started", false)
		and not state.get("finished", true) and not snapshot.get("finished", true)
		and state.get("code") == snapshot.get("code")
		and state.get("turn") == snapshot.get("turn")
		and state.get("last_move") == snapshot.get("last_move")
	)
	if not same_turn:
		in_reading_period = false
		last_warned_second = TURN_WARNING_SECONDS + 1
		return
	var turn := int(snapshot.get("turn", -1))
	var previous: Array = state.get("reading_periods", [])
	var remaining: Array = snapshot.get("reading_periods", [])
	if turn >= 0 and turn < mini(previous.size(), remaining.size()) and int(remaining[turn]) < int(previous[turn]):
		in_reading_period = true
		last_warned_second = TURN_WARNING_SECONDS + 1


func _update_room() -> void:
	if page == "arcade":
		screen_view.sync(state, service.match_connected)
		if not service.match_connected and service.lan.status == "paused":
			var leave := screen_view.get_node("%Resign") as Button
			leave.text = "退出"
			leave.disabled = false
		elif modal_kind == "leave-lan":
			_close_match_modal()
		return
	if page == "result":
		screen_view.sync(state, service.match_connected and state.online.size() == 2, waiting_for_action)
		return
	if page == "room" and is_instance_valid(room_mode_label) and not state.is_empty():
		var key: String = state.get("game_id", "gomoku")
		var fast := str(state.get("mode", "normal")) == "fast"
		var series: Variant = state.get("series")
		screen_view.get_node("%GameIcon").texture = Catalog.icon(key)
		screen_view.get_node("%GameTitle").text = ("首局 · " if party_tab else "") + Catalog.title(key)
		if party_tab:
			screen_view.get_node("%Heading").text = "自选派对 · 5 局" if series.custom else "快节奏派对 · 5 局"
		if key == "gomoku":
			room_mode_label.text = "快棋 · 每步 5 秒 · 每人 3 次读秒" if fast else "正常 · 每步 20 秒 · 每人 3 次读秒"
		else:
			var version := int(state.get("catalog", 1))
			room_mode_label.text = Catalog.tag(key, version) + "\n" + Catalog.rules(key, version)
	var names: Array = state.get("players", [])
	var online: Array = state.get("online", []).map(func(seat): return int(seat))
	var own := int(state.get("seat", -1))
	var ready: Array = state.get("ready", []).map(func(seat): return int(seat))
	var both := service.match_connected and online.size() == 2
	for i in players.size():
		var name_text := str(names[i]) if i < names.size() else "等待加入"
		var presence := ""
		if i < names.size():
			if page == "match" and i == own:
				name_text = "我 · " + name_text
			presence = "已准备" if i in ready else ("在线" if i in online else "离线")
			if page == "match":
				var periods: Array = state.get("reading_periods", [3, 3])
				presence += " · 读秒剩 %d 次" % int(periods[i])
		players[i].text = name_text
		player_faces[i].visible = i < names.size()
		if player_faces[i].visible:
			player_faces[i].texture = PlayerProfile.seat_texture(state, i)
		player_roles[i].visible = i < names.size()
		if page == "room":
			player_roles[i].text = "我" if i==own else "好友"
			if i==0:
				player_roles[i].text += " · 房主"
		elif page == "match":
			player_roles[i].text = "黑棋" if i == int(state.black) else "白棋"
		player_presence[i].text = presence
	action.disabled = not both or own in ready or waiting_for_action
	if page == "room":
		status.text = "双方准备即可开局" if both else ("正在连接房间…" if state.is_empty() else "等待好友加入")
		action.text = "等待好友准备" if own in ready else "准备"
		return
	var finished: bool = state.finished
	var turn := int(state.turn)
	var pending: Variant = state.get("offer")
	var last_move: Variant = state.get("last_move")
	match_controls.visible = not finished and pending == null
	undo_button.disabled = not both or waiting_for_action or pending != null or last_move == null or int(last_move[0]) != own
	draw_button.disabled = not both or waiting_for_action or pending != null
	resign_button.disabled = not service.match_connected or waiting_for_action
	action.visible = finished
	action.text = "等待好友确认" if own in ready else "再来一局"
	if state.abandoned:
		_set_match_status("连接超时，本局结束")
	elif state.get("end_reason") == "agreement":
		_set_match_status("双方同意和棋")
	elif finished:
		if state.winner == null:
			_set_match_status("本局平局")
		else:
			var color := "黑棋" if int(state.winner) == int(state.black) else "白棋"
			var won := int(state.winner) == own
			var cause := ""
			if state.get("end_reason") in ["resignation","timeout"]:
				cause = ("对方" if won else "你") + ("投降" if state.end_reason == "resignation" else "超时") + " · "
			_set_match_status(cause + ("你" if won else "对方") + "（" + color + "）获胜")
	elif pending != null and both:
		var kind := "悔棋" if pending.kind == "undo" else "求和"
		_set_match_status("等待对方答复" if int(pending.seat) == own else "对方请求%s，请答复" % kind)
	elif not both:
		_set_match_status("等待双方重新连接")
	else:
		var turn_role := "黑棋" if turn == int(state.black) else "白棋"
		_set_match_status("轮到你落子" if own == turn else "等待%s落子" % turn_role)
		var result: Variant = state.get("offer_result")
		if result != null:
			var kind := "悔棋" if result.kind == "undo" else "求和"
			_set_match_status("%s%s · %s" % [kind, "已同意" if result.accepted else "已拒绝", match_status])
	board.set_position_data(state.board, both and not finished and pending == null and own == turn and not waiting_for_action, last_move)
	_update_offer(pending, own, both)
	_refresh_live_timers()


func _set_match_status(message: String) -> void:
	match_status = message
	status.text = message


func _remaining_seconds(base_ms: int, anchor_ticks: int) -> int:
	var elapsed := maxi(0, Time.get_ticks_msec() - anchor_ticks)
	return maxi(0, ceili(float(base_ms - elapsed) / 1000.0))


func _refresh_live_timers() -> void:
	if page != "match" or not is_instance_valid(status):
		return
	var display := match_status
	var turn_seconds := -1
	var own := int(state.get("seat", -1))
	var pending: Variant = state.get("offer")
	if pending != null:
		var seconds := _remaining_seconds(offer_remaining_at_snapshot_ms, offer_snapshot_ticks)
		if int(pending.seat) == own:
			display += " · %d 秒后自动拒绝" % seconds
		if is_instance_valid(modal_timer_label):
			var countdown := "%d 秒后自动拒绝" % seconds
			if modal_timer_label.text != countdown:
				modal_timer_label.text = countdown
	elif state.get("started", false) and not state.get("finished", true) and service.match_connected and state.get("online", []).size() == 2:
		turn_seconds = _remaining_seconds(turn_remaining_at_snapshot_ms, turn_snapshot_ticks)
	_show_turn_clock(turn_seconds, own == int(state.get("turn", -1)))
	if status.text != display:
		status.text = display


func _show_turn_clock(seconds: int, own_turn: bool) -> void:
	turn_timer.visible = seconds >= 0
	turn_cue.visible = turn_timer.visible
	if seconds < 0:
		return
	var urgent := seconds <= TURN_WARNING_SECONDS
	var cue := "读秒补时" if in_reading_period else "本手剩余"
	if urgent:
		cue = "补时将尽" if in_reading_period else "时间将尽"
	var time := "%02d:%02d" % [seconds / 60, seconds % 60]
	if turn_timer.text != time:
		turn_timer.text = time
	if turn_cue.text != cue:
		turn_cue.text = cue
		for label in [turn_cue, turn_timer]:
			if urgent:
				label.add_theme_color_override("font_color", TURN_WARNING_COLOR)
			else:
				label.remove_theme_color_override("font_color")
	if own_turn and urgent and seconds > 0 and seconds < last_warned_second:
		last_warned_second = seconds
		turn_warning.play()


func _update_offer(pending: Variant, own: int, both: bool) -> void:
	if pending != null and int(pending.seat) != own:
		var key := "offer-" + str(pending.kind)
		if modal_kind != key:
			var undo: bool = pending.kind == "undo"
			_show_match_modal(key, "对方请求悔棋" if undo else "对方请求和棋",
				"同意后撤回对方最后一手。" if undo else "同意后本局以平局结束。",
				"拒绝", func(): _send_match_action({"type": "answer", "accept": false}),
				"同意", func(): _send_match_action({"type": "answer", "accept": true}))
		for button in modal_buttons:
			button.disabled = waiting_for_action or not both
	elif modal_kind.begins_with("offer-") or (modal_kind == "resign" and (state.finished or not service.match_connected)):
		_close_match_modal()


func _send_match_action(payload: Dictionary) -> void:
	if page not in ["match", "arcade"] or waiting_for_action or state.finished:
		return
	payload.version = int(state.version)
	payload.round_id = int(state.get("round_id", 1))
	if service.send_action(payload):
		waiting_for_action = true
		_update_room()


func _confirm_resignation() -> void:
	_show_match_modal("resign", "确认投降", "投降后本局结束，对方获胜。",
		"继续对局", _close_match_modal, "确认投降", func():
			_close_match_modal()
			_send_match_action({"type": "resign"})
	)


func _show_match_modal(kind: String, title: String, message: String,
		cancel_text: String, cancel: Callable, confirm_text: String, confirm: Callable) -> void:
	_close_match_modal()
	modal_kind = kind
	match_modal = MATCH_DIALOG_SCENE.instantiate()
	add_child(match_modal)
	match_modal.get_node("%DialogTitle").text = title
	match_modal.get_node("%Message").text = message
	var cancel_button := match_modal.get_node("%Cancel") as Button
	cancel_button.text = cancel_text
	cancel_button.pressed.connect(cancel)
	var confirm_button := match_modal.get_node("%Confirm") as Button
	confirm_button.text = confirm_text
	confirm_button.pressed.connect(confirm)
	modal_buttons = [cancel_button, confirm_button]
	var countdown := match_modal.get_node("%Timer") as Label
	countdown.visible = kind.begins_with("offer-")
	if countdown.visible:
		modal_timer_label = countdown
	cancel_button.grab_focus()


func _close_match_modal() -> void:
	if is_instance_valid(match_modal):
		remove_child(match_modal)
		match_modal.queue_free()
	match_modal = null
	modal_kind = ""
	modal_buttons.clear()
	modal_timer_label = null


func _on_connection(_connected: bool, message: String) -> void:
	if page not in ["room", "match", "arcade", "result"]:
		return
	waiting_for_action = false
	if not service.in_room:
		state = {}
		_show_lobby(message)
		return
	_update_room()
	_notice("" if page == "arcade" and service.lan.status == "paused" else message)


func _play(row: int, column: int) -> void:
	_send_match_action({"type": "move", "row": row, "col": column})


func _send_ready() -> void:
	if service.send_action({"type": "ready", "round_id": int(state.get("round_id", 1))}):
		waiting_for_action = true
		_update_room()
