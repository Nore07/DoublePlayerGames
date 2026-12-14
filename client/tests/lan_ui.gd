extends SceneTree

const Lobby := preload("res://ui/lobby.tscn")
var host
var guest
var port := 0
var errors := 0
var shots := OS.get_environment("SHOWCASE_SCREENSHOTS")


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, what: String) -> void:
	if not ok:
		errors += 1
		printerr("FAIL: ", what)


func _frames(count := 4) -> void:
	for i in count:
		await process_frame


func _tap(point: Vector2) -> void:
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = point
		root.push_input(event,true)


func _show(home) -> void:
	guest.visible = home == guest
	host.visible = home == host
	await _frames()


func _click(button: Button) -> void:
	_check(button.is_visible_in_tree() and not button.disabled, "按钮可点击 " + button.name)
	var rect := button.get_global_rect()
	_check(root.get_visible_rect().encloses(rect), "按钮在屏幕内 " + button.name)
	_tap(rect.get_center())
	await _frames()


func _shot(label: String) -> void:
	await _frames()
	if not shots.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png(shots.path_join(label+".png")) == OK, label)


func _setup(home, nick: String) -> void:
	await _show(home)
	await _click(home.get_node("%LanTab"))
	home.lan.link.local_test = true
	home.lan.link.port = port
	home.lan.get_node("%Nickname").text = nick
	home.lan.avatar = -1
	home.lan._change_avatar()


func _run() -> void:
	seed(41)
	port = randi_range(50000,59000)
	host = Lobby.instantiate()
	guest = Lobby.instantiate()
	root.add_child(host)
	root.add_child(guest)
	if not host.has_node("%LanTab"):
		printerr("FAIL: 大厅缺少局域网入口")
		quit(1)
		return
	await _show(host)
	await _click(host.get_node("%GameBox").get_node("%Grid").get_node("draw"))
	await _click(host.details.get_node("%LanGame"))
	_check(host.lan.choice == "draw", "详情带入选中游戏")
	await _click(host.lan.get_node("%Back"))
	await _click(host.details.get_node("%Back"))
	await _click(host.get_node("%PartyTab"))
	host.groups.append({"title":"只玩两种","games":["draw","quiz"]})
	host._refresh_party()
	await _frames()
	await _click(host.party.get_node("%Next"))
	await _frames()
	await _click(host.party.get_node("%LanParty"))
	_check(host.lan.choice == "party" and host.lan.pool == ["draw","quiz"], "派对带入自选组")
	await _click(host.lan.get_node("%Back"))
	await _click(host.get_node("%BoxTab"))
	await _setup(host,"小橘")
	_check(host.lan.get_node("%PrevGame").size.x >= 48 and host.lan.get_node("%NextGame").size.x >= 48, "切换游戏触控宽度")
	await _click(host.lan.get_node("%PrevGame"))
	await _click(host.lan.get_node("%NextGame"))
	_check(host.lan.choice == "gomoku", "循环选游戏")
	await _shot("lan")
	await _click(host.lan.get_node("%Create"))
	await _shot("host")
	await _setup(guest,"奶糖")
	await _click(guest.lan.get_node("%Avatar"))
	await _click(guest.lan.get_node("%Search"))
	for i in 90:
		if guest.lan.get_node("%Rooms").get_child_count() > 0:
			break
		await process_frame
	var listing: Control = guest.lan.get_node("%Rooms")
	if listing.get_child_count() == 0:
		printerr("FAIL: 局域网搜索")
		quit(1)
		return
	await _shot("search")
	await _click(listing.get_child(0))
	await _frames(14)
	_check(guest.lan.link.status == "online", "好友加入")
	await _click(guest.lan.get_node("%Ready"))
	await _show(host)
	await _shot("room")
	await _click(host.lan.get_node("%Ready"))
	await _shot("countdown")
	host.lan.link.room.tick(3000)
	host.lan.link._publish()
	await _frames(10)
	for i in 9:
		var home = host if i%2 == 0 else guest
		await _show(home)
		var board: Control = home.lan.match_view.field
		_check(board.active, "轮流操作")
		var rect := board.get_global_rect()
		var step := minf(rect.size.x,rect.size.y)*0.868/14
		_tap(rect.get_center()+Vector2(i/2 - 2,i%2)*step)
		await _frames(8)
		if i == 4:
			await _show(guest)
			await _shot("board-lan")
			guest.lan.link.peer.close()
			await _frames(10)
			_check(guest.lan.question == "pause" and not guest.lan.match_view.field.active, "断线提示与输入冻结")
			await _shot("paused")
			# 模拟自动重试时机，保留本局双方状态和真实连接过程。
			guest.lan.link._retry_at = 0
			await _frames(18)
			_check(guest.lan.question.is_empty() and guest.lan.link.status == "online", "自动重连后关闭提示")
	await _shot("result")
	_check(host.lan.link.state.history.size() == 1 and host.lan.link.state.history[0].winner == 0, "双方胜负")
	await _click(host.lan.get_node("%Again"))
	await _show(guest)
	await _click(guest.lan.get_node("%Again"))
	await _frames(8)
	_check(guest.lan.link.state.starter == 1, "再来一局换先")
	guest.lan.link.stop()
	await _frames(12)
	host.lan.link.stop()
	if errors == 0:
		print("PASS · LAN UI · actual taps across two lobbies, discovery, board, rematch ",root.size)
	quit(1 if errors else 0)
