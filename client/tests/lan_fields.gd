extends "res://tests/lan_ui.gd"

# 在两套实际界面间切换。只加速房主的倒计时，操作仍从控件发往 ENet。
func _run() -> void:
	seed(707)
	port = randi_range(49000,57000)
	host = Lobby.instantiate()
	guest = Lobby.instantiate()
	root.add_child(host)
	root.add_child(guest)
	await _setup(host,"小橘")
	await _setup(guest,"奶糖")
	await _click(guest.lan.get_node("%Avatar"))
	for game in ["quiz","chat","draw","maze","puzzle","odd","kitchen","jump","rhythm","light","ice","party"]:
		await _open(game)
		if host.lan.match_view == null or guest.lan.match_view == null:
			printerr("FAIL: 无法开始 ",game)
			quit(1)
			return
		match game:
			"quiz","chat": await _cards(game)
			"draw": await _draw_both()
			"party": await _party()
			_: await _touch(game)
		await _close()
	if errors == 0:
		print("PASS · LAN fields · manual join, 11 games, party results and exit ",root.size)
	quit(1 if errors else 0)


func _open(game: String) -> void:
	port += 2
	host.lan.link.port = port
	guest.lan.link.port = port
	host.lan.configure(game,["maze","puzzle","kitchen","light","ice"],"五项挑战")
	await _show(host)
	await _click(host.lan.get_node("%Create"))
	await _show(guest)
	await _click(guest.lan.get_node("%Search"))
	if game == "quiz":
		guest.lan.get_node("%Address").text = "203.0.113.1"
		await _click(guest.lan.get_node("%Connect"))
		_check(guest.lan.link.status == "idle", "拒绝公网地址")
	guest.lan.get_node("%Address").text = "127.0.0.1"
	await _click(guest.lan.get_node("%Connect"))
	await _frames(12)
	await _click(guest.lan.get_node("%Ready"))
	await _show(host)
	await _click(host.lan.get_node("%Ready"))
	await _advance(3000)


func _advance(amount: int) -> void:
	host.lan.link.room.tick(amount)
	host.lan.link._publish()
	await _frames(8)


func _close() -> void:
	await _show(host)
	host.lan.back()
	await _frames()
	await _click(host.lan.get_node("%Confirm"))
	await _frames(10)
	_check(host.lan.page == "Setup" and guest.lan.page == "Setup","离开后双方回到设置页")


func _cards(game: String) -> void:
	var a = host.lan.match_view.field
	var b = guest.lan.match_view.field
	if game == "quiz":
		await _click(a.get_node("%MineA"))
		await _click(a.get_node("%GuessB"))
		await _shot("quiz")
	else:
		a.get_node("%Answer").text = "一起吃冰淇淋"
		a.get_node("%Answer").text_changed.emit("一起吃冰淇淋")
	await _click(a.get_node("%Submit"))
	await _frames()
	_check(a.get_node("%Submit").disabled and not b.g.has("answers"),"锁定后等好友")
	await _show(guest)
	if game == "quiz":
		await _click(b.get_node("%MineB"))
		await _click(b.get_node("%GuessA"))
		await _click(b.get_node("%Submit"))
	else:
		await _click(b.get_node("%Skip"))
	await _frames(8)
	await _shot(game+"-reveal")
	_check(b.get_node("%Submit").visible and b.g.phase == "reveal", "揭晓后可确认翻页")
	if not b.get_node("%Submit").visible:
		return
	await _click(b.get_node("%Submit"))
	await _show(host)
	await _click(a.get_node("%Submit"))
	await _frames(10)
	_check(a.g.number == 2 and b.g.number == 2 and a.get_node("%Submit").disabled,"翻页后重置")
	if game == "quiz":
		await _advance(30000)
		_check("未作答" in a.get_node("%Me").text, "超时空答案")


func _drag(a: Vector2, b: Vector2) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = a if down else b
		root.push_input(event,true)


func _point(field: Control, p: Vector2) -> Vector2:
	var area: Rect2 = field.surface()
	return field.global_position + area.position + area.size * p / 400.0


func _draw_both() -> void:
	for artist in [host,guest]:
		var friend = guest if artist == host else host
		await _show(artist)
		var a = artist.lan.match_view.field
		var b = friend.lan.match_view.field
		var path := [Vector2(84,148),Vector2(165,50),Vector2(250,128),Vector2(315,75)]
		for i in 3:
			_drag(_point(a,path[i]),_point(a,path[i+1]))
		await _frames(8)
		await _show(friend)
		_check(b.g.lines.size() > 0 and not b.g.has("answer"), "实时画布和隐藏词")
		if b.controls.get_child_count() != 2:
			_check(false, "两排猜词按钮")
			return
		var idx: int = b.g.words.find(a.g.answer)
		await _shot("guess")
		await _click(b.controls.get_child(idx/3).get_child(idx%3))
		await _frames(8)
		_check(a.g.phase == "reveal" and b.g.guess == b.g.answer, "共同猜对")
		await _advance(2100)
		_check(a.g.lines.is_empty() and b.g.lines.is_empty(), "换画手清空画布")


func _touch(game: String) -> void:
	await _show(guest)
	var view = guest.lan.match_view
	var field = view.field
	var g: Dictionary = field.g
	_check("示例" not in view.get_node("%Footer").text and "静止" not in view.get_node("%Footer").text and "演示" not in view.get_node("%Footer").text, game+" 双人提示")
	await _shot(game+"-lan")
	match game:
		"maze":
			var target: int = g.links[0][0]
			await _click(field.arrows[field.DIRS.find(target)])
			await _frames()
			_check(field.g.positions[1] == target,"客方移动")
		"puzzle":
			_tap(_point(field,Vector2(45,45)))
			_tap(_point(field,Vector2(185,45)))
			await _frames(8)
			_check(field.g.tiles[0] == g.tiles[1], "客方交换拼图")
		"odd":
			_tap(_point(field,Vector2(g.odd%4,g.odd/4)*100+Vector2(50,50)))
			await _frames(8)
			_check(field.g.level == 1, "找出不同图块")
		"kitchen":
			_tap(_point(field,field._ingredient_rect(g.order[0]).get_center()))
			await _frames(8)
			_check(field.g.filled == 1, "放入食材")
		"jump":
			await _click(field.pads[0])
			await _frames(8)
			_check(field.g.jumps.size() == 1, "按下并松开蓄力")
		"rhythm":
			await _advance(1800-host.lan.link.room.round_game.ms)
			await _click(field.pads[g.notes[0][1]])
			await _frames(8)
			_check(field.g.hits[0] > 0,"命中第一拍")
		"light":
			await _click(field.pads[0])
			await _frames(8)
			_check(field.g.times[1] == -1, "判定抢跑")
			await _advance(4000)
			await _advance(1900)
			await _show(host)
			_check(host.lan.match_view.field.pads[0].disabled, "抢拍揭晓时禁用")
		"ice":
			_check(not field.my_turn(),"客方等待")
			await _show(host)
			var first = host.lan.match_view.field
			_drag(_point(first,Vector2(200,130)),_point(first,Vector2(200,270)))
			await _frames(8)
			_check(field.g.phase == "replay","双方看到回放")
			await _advance(15000)
			_check(field.my_turn(),"轮到好友发球")


func _party() -> void:
	for i in 5:
		var player = guest if i%2 == 0 else host
		await _show(player)
		await _click(player.lan.match_view.get_node("%Back"))
		await _click(player.lan.get_node("%Confirm"))
		await _frames(10)
		await _show(host)
		_check(guest.lan.link.state.total == [(i+2)/2,(i+1)/2],"派对累计积分")
		if i == 4:
			await _shot("party-final")
		await _click(host.lan.get_node("%Again"))
		await _show(guest)
		await _click(guest.lan.get_node("%Again"))
		await _frames(6)
		await _advance(3000)
	_check(guest.lan.link.state.total == [0,0] and guest.lan.link.state.history.is_empty(), "重开清空五局积分")
