extends SceneTree
# 一台电脑同时运行两名游客，只在回环地址握手和交换动作。

const APP = preload("res://main.tscn")
const Catalog = preload("res://arcade/catalog.gd")
const SERIES := ["party", "custom", "mixed", "expansion", "third", "fourth", "revised", "challenge"]
const EXPANSION_POOL := ["crane", "digits", "penguin", "snake", "penalty"]
var a
var b
var folder := OS.get_environment("PARTY_CAPTURE_DIR")
var current := ""
var reconnected := false
var completed: Array = []


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, what: String) -> void:
	if not ok:
		printerr("FAIL: ", current, ": ", what)
		quit(1)


func _until(test: Callable, what: String, timeout := 9.0) -> void:
	var until := Time.get_ticks_msec() + int(timeout * 1000)
	while not test.call():
		if Time.get_ticks_msec() >= until:
			for user in [a, b]:
				if user != null:
					printerr(user.page, " ", user.state.get("game_id", "-"), " v", user.state.get("version", -1),
						" ", user.notice.text if is_instance_valid(user.notice) else "")
			_check(false, "timeout " + what)
			await process_frame
			return
		await process_frame


func _capture(label: String) -> void:
	if not folder.is_empty() and DisplayServer.get_name() != "headless":
		for _i in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder.path_join(label + ".png"))


func _click(user, button: Button) -> void:
	_check(not button.disabled, "disabled button " + button.name)
	if user == a:
		await process_frame
		await process_frame
		_check(button.is_visible_in_tree(), "invisible " + button.name)
		_pointer(button.get_global_rect().get_center(), true)
		_pointer(button.get_global_rect().get_center(), false)
	else:
		button.pressed.emit()


func _pointer(pos: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = pos
	root.push_input(event, true)


func _point(user, pos: Vector2, down: bool) -> void:
	var field: Control = user.screen_view.field
	var area: Rect2 = field.surface()
	var local: Vector2 = area.position + pos * area.size.x / 400.0
	_check(area.size.x > 0, "both players have a laid out playfield")
	if user == a:
		_pointer(field.global_position + local, down)
	else:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = local
		field._gui_input(event)


func _tap(user, pos: Vector2) -> void:
	_point(user, pos, true)
	_point(user, pos, false)


func _run() -> void:
	var local_port := randi_range(47000, 59000)
	a = APP.instantiate()
	a.service.profile = "qa-" + str(randi())
	a.service.lan.port = local_port
	a.service.lan.local_test = true
	root.add_child(a)
	for i in 5:
		await process_frame
	a.screen_view.get_node("%Nickname").text = "云朵小猫"
	await _click(a, a.screen_view.get_node("%Submit"))
	b = APP.instantiate()
	b.service.profile = a.service.profile + "-friend"
	b.service.lan.port = local_port
	b.service.lan.local_test = true
	root.add_child(b)
	root.move_child(b,0)
	_check(b.service.enter_guest("快乐小兔") == "", "guest nickname")
	_check(b.service.choose_avatar("frog") == "", "guest local avatar")
	b._show_lobby()
	var only := OS.get_environment("PARTY_ONLY")
	var tests: Array = ["maze", "puzzle", "odd", "kitchen", "jump", "ice", "chat", "quiz", "draw", "light", "rhythm"]
	tests.append_array(Catalog.NEW_ICONS)
	tests.append("random")
	tests.append_array(SERIES)
	if not only.is_empty():
		tests = Array(only.split(","))
	for which in tests:
		current = which
		await _enter(which)
		var series: bool = which in SERIES
		var played := []
		for i in (5 if series else 1):
			current = which + " #" + str(i+1)
			await _start()
			var key: String = a.state.game_id
			_check(a.service.player.recent[0] == key and b.service.player.recent[0] == key, "history tracks played game")
			if key != "gomoku":
				_check(a.screen_view.get_node("%RoleTwo").texture == b.screen_view.get_node("%RoleOne").texture,
					"opponent avatar matches their own")
			if key in ["maze", "jump"]:
				for player in [a, b]:
					var view = player.screen_view
					_check(view.field.pieces[8 + view.seat] == view.get_node("%RoleOne").texture, "own board character matches profile")
					_check(view.field.pieces[9 - view.seat] == view.get_node("%RoleTwo").texture, "opponent board character matches profile")
			played.append(key)
			print("PLAY ", current, " ", key)
			if series:
				_check(a.state.series == b.state.series and a.state.series.index == i+1, "synchronised series")
			await _play(key)
			await _until(func(): return a.page == "result" and b.page == "result", "both results")
			_check(a.state.winner == b.state.winner, "same winner")
			if key != "gomoku":
				_check(a.state.mini.scores == b.state.mini.scores, "same outcome")
			_check(a.state.end_reason != "resignation" and not a.state.abandoned, "natural completion")
			if series:
				_check(a.state.series == b.state.series and a.state.series.history.size() == i+1, "one result per game")
				_check(a.state.series.done == (i == 4), "finish on game five")
				await _capture(which + "-result-" + str(i+1))
			elif key in Catalog.FESTIVAL_KEYS:
				await _capture(key + "-end")
			print("RESULT ", current, " ", key, " scores ", a.state.get("mini", {}).get("scores", []), " winner ", a.state.winner)
		if which == "mixed":
			_check("gomoku" in played and "chat" in played and "draw" in played, "mixed pool")
			_check(a.state.series.scores[0] + a.state.series.scores[1] == 3, "only ranked games score")
		if which == "expansion":
			_check(EXPANSION_POOL.all(func(id): return played.count(id) == 1), "expanded playlist")
			_check(a.state.series.scores == [4.0, 0.0], "crane is shared and four competitive games score")
		if which in ["third", "fourth", "revised"]:
			var expected: Array = Catalog.REVISED if which == "revised" else (Catalog.THIRD if which == "third" else Catalog.FOURTH)
			_check(expected.all(func(id): return played.count(id) == 1), "each new game exactly once")
			var total := [0.0, 0.0]
			for item in a.state.series.history:
				_check(item.ranked == (item.game_id != "locks"), "only the lock is shared")
				if item.winner != null:
					_check(item.ranked, "cooperation never awards a win")
					total[int(item.winner)] += 1
			_check(a.state.series.scores == total, "score equals both players' wins")
		if which == "challenge":
			_check(Catalog.CHALLENGE.all(func(id): return id in played.slice(0, 3)), "play all three before refill")
			_check(played[2] != played[3] and played[3] != played[4], "no adjacent duplicate after refill")
			_check(a.state.series.scores == [5.0, 0.0], "five ranked challenges")
		if which == "custom":
			_check(played[0] == played[2] and played[1] == played[3] and played[0] == played[4] and played[1] != played[0], "alternating pool")
			_check("maze" in played and "puzzle" in played, "custom pool only")
		if which == "party":
			for key in played:
				_check(key in Catalog.FAST and played.count(key) == 1, "unique fast games only")
		if which in ["puzzle", "party", "custom"] or which in Catalog.FESTIVAL_KEYS or which in Catalog.CHALLENGE:
			await _start()
			_check(int(a.state.last_seq) == 0 and int(b.state.last_seq) == 0, "reset both input counters")
			if a.state.game_id not in ["race", "chase"]:
				_check(a.state.mini.scores == [0.0, 0.0], "reset scores")
			if series:
				_check(a.state.series.index == 1 and a.state.series.history.is_empty() and a.state.series.scores == [0.0, 0.0], "reset party")
			elif which in Catalog.FESTIVAL_KEYS or which in Catalog.CHALLENGE:
				_check_restart(which)
			await _click(a, a.screen_view.get_node("%Resign"))
			await _click(a, a.match_modal.get_node("%Confirm"))
			await _until(func(): return b.page == "result" and a.page == "result", "concede on restart")
		await _click(a, a.screen_view.get_node("%Back"))
		await _until(func(): return a.page == "lobby" and b.page == "lobby", "back to lobby")
		completed.append(which)
	print("PASS: both clients completed ", completed)
	quit(0)


func _disconnect() -> void:
	b.service.lan.peer.close()


func _check_restart(which: String) -> void:
	var g: Dictionary = a.state.mini
	_check(a.state.game_id == which and b.state.game_id == which and not a.state.finished and not b.state.finished, "same game reopened")
	if which in ["bomb", "dots", "jungle", "cake"]:
		_check(g.turn == 1, "guest starts the second game")
	match which:
		"maze": _check(g.positions == [0.0, 0.0] and g.moves == [0.0, 0.0] and g.trail == [0.0], "fresh maze")
		"rhythm": _check(g.hits.count(-1.0) == 48 and g.last == null, "fresh rhythm chart")
		"jump": _check(g.total == 8 and g.jumps.is_empty() and g.held == null, "no pending jump")
		"bomb": _check(g.low == 1 and g.high == 99 and g.history.is_empty() and not g.has("secret"), "closed secret")
		"dots": _check(PackedInt32Array(g.edges).count(-1) == 24, "all edges cleared")
		"cake": _check(g.count == 9 and g.phase == "hide" and g.mine == null and b.state.mini.mine == null and g.eaten == [[], []], "fresh trays")
		"dive": _check(g.number == 1 and g.bag == [2.0, 2.0] and g.locked == [false, false], "new dive")
		"paint": _check(g.pos == [37.0, 43.0] and PackedInt32Array(g.tiles).count(-1) == 81, "fresh floor")
		"blocks": _check(g.revision == 0 and PackedInt32Array(g.opponent).count(0) == 200 and g.raised == [0.0, 0.0], "empty boards")
		"race": _check(g.lanes == [1.0, 1.0] and g.ticks >= 98 and g.scores[0] == g.scores[1], "starting lanes")
		"chase": _check(g.cat == 1 and g.leg == 1 and g.ticks >= 58 and not g.caught, "guest chases first")
		"jungle": _check(g.ply == 0 and g.last.is_empty(), "animals back home")
		"locks": _check(g.number == 1 and g.side == 3 and g.lit.is_empty() and g.tiles == b.state.mini.tiles, "new circuit")


func _enter(which: String) -> void:
	var home: Control = a.screen_view
	var picked := which
	if which in SERIES:
		if not home.party.visible:
			await _click(a, home.get_node("%PartyTab"))
		if which != "party":
			await _click(a, home.party.get_node("%CreateGroup"))
			home.editor.get_node("%GroupName").text = "双人竞速" if which == "custom" else "休闲大杂烩"
			var picks := ["maze", "puzzle"] if which == "custom" else ["chat", "draw", "gomoku", "quiz", "puzzle"]
			if which == "expansion":
				picks = EXPANSION_POOL
				home.editor.get_node("%GroupName").text = "新游戏派对"
			if which in ["third", "fourth"]:
				picks = Catalog.THIRD if which == "third" else Catalog.FOURTH
				home.editor.get_node("%GroupName").text = "第三批" if which == "third" else "第四批"
			if which == "revised":
				picks = Catalog.REVISED
				home.editor.get_node("%GroupName").text = "本轮试玩"
			if which == "challenge":
				picks = Catalog.CHALLENGE
				home.editor.get_node("%GroupName").text = "进阶挑战"
			for key in picks:
				await _click(a, home.editor.get_node("%Grid/" + key))
			await _click(a, home.editor.get_node("%Save"))
		elif home.current != 0:
			while home.current != 0:
				await _click(a, home.party.get_node("%Previous"))
		await _click(a, home.party.get_node("%CreateParty"))
	else:
		if not home.get_node("%GameBox").visible:
			await _click(a, home.get_node("%BoxTab"))
		var box := home.get_node("%GameBox")
		if which == "random":
			for id in ["penalty", "penguin"]:
				await _click(a, box.get_node("%Grid/" + id))
				await _click(a, home.details.get_node("%Favorite"))
				await _click(a, home.details.get_node("%Back"))
			await _click(a, box.get_node("%Filters").get_child(6))
			await _click(a, box.get_node("%Random"))
			var first: String = home.selected_game
			await _click(a, home.details.get_node("%Again"))
			picked = home.selected_game
			_check(first != picked and picked in ["penalty", "penguin"], "random favorites and reroll")
			await _capture("random-pick")
		else:
			await _click(a, box.get_node("%Grid/" + which))
		await _click(a, home.details.get_node("%CreateRoom"))
	await _until(func(): return a.page == "room" and a.state.has("game_id"), "created room")
	await _click(b, b.screen_view.get_node("%JoinRoom"))
	var code: LineEdit = b.join_dialog.get_node("%RoomCode")
	if completed.is_empty():
		await _until(func(): return b.join_dialog.get_node("%List").get_child_count()==1, "discover host")
		await _click(b,b.join_dialog.get_node("%List").get_child(0))
	else:
		code.text = "127.0.0.1"
		code.text_submitted.emit(code.text)
	await _until(func(): return a.state.online.size() == 2 and b.state.get("online", []).size() == 2, "friend joins")
	_check(a.state.game_id == b.state.game_id, "same selection")
	_check(a.state.players == ["云朵小猫","快乐小兔"] and a.state.players == b.state.players, "guest nicknames")
	if which in Catalog.CHALLENGE or which in ["party", "custom", "challenge"]:
		_check(a.state.catalog == 5 and b.state.catalog == 5, "both clients negotiated the new challenge rules")
	_check(a.state.avatars == [a.service.player.avatar, "frog"] and b.state.avatars == a.state.avatars, "avatar sync")
	_check(a.player_faces[1].texture == b.screen_view.get_node("%PlayerTwoAvatar").texture, "both see guest avatar")
	_check(a.player_faces[1].visible and a.player_faces[1].texture != a.player_faces[0].texture, "room identities")
	if which not in SERIES:
		_check(a.state.game_id == picked and a.state.series == null, "selected game launched")
	await _capture(which + "-room")


func _start() -> void:
	await _click(a, a.screen_view.get_node("%Action"))
	await _until(func(): return b.state.ready.size() == 1, "first ready")
	_check(a.page in ["room","result"], "wait for both")
	await _click(b, b.screen_view.get_node("%Action"))
	await _until(func(): return a.page in ["arcade", "match"] and b.page == a.page, "opened game")
	if a.page == "match":
		_check(a.state.game_id == "gomoku" and a.state.mode == "fast", "party uses fast chess")
		await _capture("party-gomoku")
		return
	_check(a.state.countdown and b.state.countdown, "synchronised countdown")
	await _capture("countdown")
	await _until(func(): return not a.state.countdown and not b.state.countdown, "countdown")
	for i in 3:
		await process_frame
	await _capture(a.state.game_id)


func _updated(version: int) -> void:
	await _until(func(): return a.state.version > version and b.state.version > version, "replicated input", 4.0)


func _play(key: String) -> void:
	match key:
		"maze": await _maze()
		"puzzle": await _puzzle()
		"odd": await _odd()
		"kitchen": await _kitchen()
		"chat", "quiz": await _cards(key)
		"draw": await _draw_words()
		"jump": await _jump()
		"ice": await _ice()
		"light": await _light()
		"rhythm": await _rhythm()
		"gomoku": await _gomoku()
		"digits": await _digits()
		"memory": await _memory()
		"penalty", "auction": await _duels(key)
		"snake": await _snake()
		"crane": await _crane()
		"penguin": await _penguin()
		"fruit": await _fruit()
		"bomb": await _bomb()
		"dots": await _dots()
		"cake": await _cake()
		"dive": await _dive()
		"paint": await _paint()
		"chase": await _chase()
		"jungle": await _jungle()
		"locks": await _locks()
		"blocks": await _blocks()
		"race": await _race()
		_: _check(false, "unhandled game " + key)


func _advance_both(step: int, label: String, seconds := 6.0) -> void:
	await _until(func(): return (a.state.finished and b.state.finished) or (
		int(a.state.mini.step) > step and int(b.state.mini.step) > step), label, seconds)


func _press_pad(user, pad: Button) -> void:
	if user == a:
		await _click(user, pad)
	else:
		_check(not pad.disabled, "active touch key " + pad.text)
		pad.button_down.emit()


func _bomb() -> void:
	for i in 7:
		var g: Dictionary = a.state.mini
		_check(not g.has("secret") and not b.state.mini.has("secret"), "no number before the hit")
		var user = a if int(g.turn) == 0 else b
		var field = user.screen_view.field
		var number := (int(g.low) + int(g.high)) / 2
		if i == 0:
			_check(field.pads.size() == 10 and field.submit.disabled, "start with a blank keypad")
			await _click(user, field.pads[3])
			await _click(user, field.erase)
			_check(field.entry.is_empty(), "manual correction")
		for digit in str(number):
			await _click(user, field.pads[posmod(int(digit)-1, 10)])
		_check(field.entry == str(number), "input in current range")
		await _click(user, field.submit)
		await _advance_both(int(g.step), "narrowed range")
		if a.state.finished:
			_check(a.state.mini.secret == number and b.state.mini.secret == number, "same revealed number")
			_check(int(a.state.winner) == 1 - int(g.turn), "the player who hits loses")
			return
		_check(a.state.mini.high-a.state.mini.low < g.high-g.low, "range shrinks")
	_check(false, "binary search ends within seven turns")


func _dots() -> void:
	for edge in [0,1,3,4,12,14,13,2,5,6,7,8,9,10,11,15,16,17,18,19,20,21,22,23]:
		var g: Dictionary = a.state.mini
		var user = a if int(g.turn) == 0 else b
		var field = user.screen_view.field
		if edge == 0:
			_point(user, field._dot(1), true)
			_point(user, field._dot(0), false)
		else:
			_tap(user, field._center(edge))
		await _advance_both(int(g.step), "drawn edge " + str(edge))
		_check(a.state.mini.edges[edge] == g.turn and a.state.mini.edges == b.state.mini.edges, "edge ownership")
		if edge == 13:
			_check(a.state.mini.scores[int(g.turn)] == 2 and a.state.mini.turn == g.turn, "two boxes and another turn")
			await _capture("dots-double")
	_check(a.state.finished and a.state.mini.scores[0] + a.state.mini.scores[1] == 9, "all nine squares claimed")


func _cake() -> void:
	var field = a.screen_view.field
	_point(a, field._center(7), true)
	_point(a, field._center(8), false)
	_tap(a, (field._center(6) + field._center(7)) * 0.5)
	_check(not field.sending and a.screen_view.seq == 0, "drag and gap do not place wasabi")
	_tap(a, field._center(1))
	await _until(func(): return a.state.mini.mine == 1 and b.state.mini.locked[0], "wasabi placed")
	_check(b.state.mini.mine == null and not b.state.mini.has("secrets"), "hidden wasabi location")
	_tap(b, b.screen_view.field._center(8))
	await _until(func(): return a.state.mini.phase == "pick" and b.state.mini.phase == "pick", "start eating")
	for bite in 4:
		var g: Dictionary = a.state.mini
		var user = a if int(g.turn) == 0 else b
		if bite >= 2:
			_tap(user, user.screen_view.field._center(0))
			_check(not user.screen_view.field.sending, "already eaten slice ignored")
		var index := 0 if bite < 2 else (8 if user == a else 2)
		_tap(user, user.screen_view.field._center(index))
		await _advance_both(int(g.step), "taste animation")
		_check(a.state.mini.phase == "taste" and not a.state.finished, "every bite gets an animation")
		if index == 8:
			await _capture("cake-wasabi")
		await _advance_both(int(a.state.mini.step), "next bite")
	_check(a.state.finished and a.state.winner == 1 and a.state.mini.scores == [1.0,2.0], "equal chances on both trays")


func _dive() -> void:
	for i in 3:
		var g: Dictionary = a.state.mini
		await _click(a, a.screen_view.field.bank)
		await _until(func(): return b.state.mini.locked[0], "private banking")
		_check(b.state.mini.mine == null and b.state.mini.bag[0] == 2 and not b.state.mini.has("choices"), "hidden dive decision")
		await _click(b, b.screen_view.field.further)
		await _advance_both(int(g.step), "reveal dive")
		_check(a.state.mini.danger == b.state.mini.danger and a.state.mini.scores[0] == 2 * (i + 1), "same hazard and safe bank")
		var safe: bool = not a.state.mini.danger
		await _advance_both(int(a.state.mini.step), "surface or stay underwater")
		if safe:
			_check(a.screen_view.field.further.disabled and b.state.mini.bag[1] == 5, "only diver can continue")
			await _click(b, b.screen_view.field.bank)
			await _advance_both(int(g.step)+2, "lone diver banks")
			await _advance_both(int(g.step)+3, "next trip")
	_check(a.state.finished and a.state.mini.scores[0] == 6, "all three dives")


func _paint() -> void:
	_point(a, Vector2(140, 180), true)
	_point(a, Vector2(235, 180), false)
	await _press_pad(b, b.screen_view.field.pads[0])
	await _until(func(): return a.state.mini.clash and b.state.mini.clash, "paint collision")
	_check(a.state.mini.pos[0] != a.state.mini.pos[1], "no painter overlap")
	await _press_pad(b, b.screen_view.field.pads[4])
	await _until(func(): return a.state.mini.tiles[41] == 0 and b.state.mini.tiles[41] == 0, "overpaint opponent trail")
	var before := int(a.screen_view.seq)
	_tap(a, Vector2(90, 200))
	_check(a.screen_view.seq == before, "tiny taps never stop motion")
	await _click(a, a.screen_view.field.pads[2])
	await _until(func(): return b.state.mini.directions[0] == "stop", "separate stop button")
	await _press_pad(a, a.screen_view.field.pads[1])
	await _capture("paint-takeover")
	await _until(func(): return a.state.finished and b.state.finished, "territory clock", 44)
	for i in 2:
		_check(PackedInt32Array(a.state.mini.tiles).count(i) == a.state.mini.scores[i], "result counts actual tiles")


func _chase() -> void:
	for leg in 2:
		var cat := int(a.state.mini.cat)
		var user = a if cat == 0 else b
		await _press_pad(user, user.screen_view.field.pads[4])
		await _advance_both(int(a.state.mini.step), "cat caught mouse")
		_check(a.state.mini.caught and a.state.mini.scores[1-cat] > 0, "time measured for the mouse")
		if leg == 0:
			_check(a.state.mini.phase == "switch", "switch intermission")
			await _capture("chase-switch")
			await _advance_both(int(a.state.mini.step), "second pursuit")
			_check(a.state.mini.cat == 1-cat and b.state.mini.cat == 1-cat, "roles reverse")
	_check(a.state.finished and a.state.mini.leg == 2, "both have been mouse")


func _jungle() -> void:
	var path := [50, 51, 52, 45, 38, 31, 24, 17, 10, 3]
	var first := int(a.state.mini.turn)
	for turn in 17:
		var g: Dictionary = a.state.mini
		var user = a if int(g.turn) == 0 else b
		var field = user.screen_view.field
		var i := turn / 2
		var src := int(path[i]) if turn % 2 == 0 else (7 if i % 2 else 0)
		var dest := int(path[i+1]) if turn % 2 == 0 else 7-src
		if first == 1:
			src = 62-src
			dest = 62-dest
		if turn == 1:
			_point(user, field._center(src), true)
			_point(user, field._center(dest), false)
		else:
			_tap(user, field._center(src))
			_check(field.selected == src and dest in field.targets, "legal targets from own perspective")
			if turn == 0:
				await _capture("jungle-targets")
			_tap(user, field._center(dest))
		await _advance_both(int(g.step), "animal moved")
		_check(a.state.mini.board == b.state.mini.board and a.state.mini.board[dest] == g.board[src], "same animal moved")
	_check(a.state.end_reason == "den" and a.state.winner == first, "reached opposing den")


func _locks() -> void:
	for number in range(1, 4):
		var g: Dictionary = a.state.mini
		var n := int(g.side)
		_check(n == number + 2 and g.tiles == b.state.mini.tiles and g.lit.is_empty(), "shared unpowered board")
		var path: Array[int] = []
		var current_cell := int(g.start)
		for x in n:
			var column: Array[int] = []
			for j in range(x, n * n, n):
				if int(g.tiles[j]) != 0:
					column.append(j)
			if current_cell == column.back():
				column.reverse()
			_check(current_cell == column.front(), "traceable wire")
			path.append_array(column)
			current_cell = column.back() + 1
		var dirs := {-n: 1, 1: 2, n: 4, -1: 8}
		var field = a.screen_view.field
		var before := int(a.screen_view.seq)
		_tap(a, field._center(g.owners.find(1.0)))
		_tap(a, field._center(g.owners.find(-1.0)))
		_point(a, field._center(g.owners.find(0.0)), true)
		_point(a, field._center(g.owners.find(1.0)), false)
		_check(a.screen_view.seq == before, "peer, fixed bolt and off-tile release ignored")
		for i in path.size():
			var cell := path[i]
			var user = a if int(g.owners[cell]) == 0 else b
			var mask: int = dirs[path[i-1] - cell] if i > 0 else 8
			mask |= int(dirs[path[i+1] - cell]) if i+1 < path.size() else 2
			for attempt in 3:
				if int(a.state.mini.tiles[cell]) == mask:
					break
				var version := int(a.state.version)
				_tap(user, user.screen_view.field._center(cell))
				await _updated(version)
			_check(cell in PackedInt32Array(a.state.mini.lit) and a.state.mini.lit == b.state.mini.lit, "continuous power")
			if i == 0 and number == 1 and a.state.series == null:
				var lit: Array = a.state.mini.lit.duplicate()
				var tiles: Array = a.state.mini.tiles.duplicate()
				_disconnect()
				await _until(func(): return b.state.online.size() == 1, "pause while connecting")
				await _until(func(): return b.state.online.size() == 2 and a.service.match_connected and a.state.online.size() == 2, "rejoin circuit")
				for client in [a, b]:
					_check(client.state.mini.tiles == tiles and client.state.mini.lit == lit, "wires preserved")
			if number == 3 and i == path.size() / 2:
				await _capture("locks-partner")
		if number < 3:
			_check(a.state.mini.phase == "open" and int(a.state.mini.scores[0]) == number, "powered lock")
			await _advance_both(int(a.state.mini.step), "next circuit")
	_check(a.state.end_reason == "complete" and a.state.winner == null and a.state.mini.scores == [3.0, 3.0], "team unlocks three locks")


func _blocks() -> void:
	_check(a.state.mini.kind == b.state.mini.kind and a.state.mini.next == b.state.mini.next, "identical bag")
	_check(a.state.mini.board.size() == 200 and a.state.mini.fall.size() == 4, "full playfield")
	_check(a.screen_view.seq == 0, "fresh block input")
	_tap(a, Vector2(316, 88))
	_check(a.screen_view.seq == 0, "touching preview ignored")
	_point(a, Vector2(128, 120), true)
	_point(a, Vector2(150, 166), false)
	_check(a.screen_view.seq == 0, "short diagonal ignored")
	var drop: Button = a.screen_view.field.pads[3]
	_pointer(drop.get_global_rect().get_center(), true)
	_check(a.screen_view.seq == 0, "drop on release only")
	_pointer(drop.get_global_rect().position - Vector2(10,10), false)
	_check(a.screen_view.seq == 0, "preview and stray release cannot drop")
	_tap(a, Vector2(128, 88))
	_point(a, Vector2(128, 120), true)
	_point(a, Vector2(128, 270), false)
	await _until(func(): return a.state.mini.revision == 1 and a.state.mini.board == b.state.mini.opponent, "swipe to land")
	for i in 24:
		await _until(func(): return b.state.finished or not b.screen_view.field.pads[3].disabled, "hard drop guard expires")
		if b.state.finished:
			break
		var revision := int(b.state.mini.revision)
		var pad: Button = b.screen_view.field.pads[3]
		pad.button_down.emit()
		_check(b.state.mini.revision == revision, "no drop before release")
		pad.pressed.emit()
		var sent := int(b.screen_view.seq)
		pad.pressed.emit()
		_check(sent == int(b.screen_view.seq), "double release ignored")
		await _until(func(): return int(b.state.mini.revision) > revision and b.state.mini.board == a.state.mini.opponent, "opponent lands")
		if i == 3:
			await _capture("blocks-stack")
		if b.state.finished:
			break
	await _until(func(): return a.state.finished and b.state.finished, "stack settled on both clients")
	_check(a.state.end_reason == "overflow" and a.state.winner == 0, "higher stack loses")


func _race() -> void:
	var g: Dictionary = a.state.mini
	var obstacle := -1
	var fuel := -1
	for event in g.road:
		if event[0] >= 0 and event[1] >= 0:
			obstacle = int(event[0])
			fuel = int(event[1])
			break
	_check(fuel >= 0 and fuel != obstacle, "both lanes visible before first event")
	_tap(a, Vector2(102, 260))
	var rect: Rect2 = a.screen_view.field.steering[0].get_global_rect()
	_pointer(rect.get_center(), true)
	_pointer(rect.end + Vector2(4, 2), false)
	_check(a.screen_view.seq == 0 and a.screen_view.field.steering.size() == 2, "road taps and cancelled presses never change lanes")
	if fuel != 1:
		await _click(a, a.screen_view.field.steering[0 if fuel == 0 else 1])
	if obstacle != 1:
		await _click(b, b.screen_view.field.steering[0 if obstacle == 0 else 1])
	await _until(func(): return a.state.mini.boost[0] > 0 and b.state.mini.cooldown[1] > 0, "speed boost and road barrier")
	await _capture("race-boost")
	await _until(func(): return a.state.finished and b.state.finished, "finish line", 52.0)
	var scores: Array = a.state.mini.scores
	_check(a.state.end_reason == "finish" and scores.max() == g.goal, "complete 70 sections")
	_check(a.state.winner == null if scores[0] == scores[1] else a.state.winner == scores.find(scores.max()), "leading car wins")


func _fruit() -> void:
	_check(a.state.mini.board == b.state.mini.board, "fair initial board")
	var iced := false
	for i in 48:
		var user = b if i % 3 == 2 else a
		var other = a if user == b else b
		var field: Control = user.screen_view.field
		var pair: Array = field.hint_pair
		_check(pair.size() == 2, "at least one legal swap")
		var v := int(a.state.version)
		var before := int(user.state.mini.revision)
		if i % 2 == 0:
			_tap(user, field._center(pair[0]))
			_tap(user, field._center(pair[1]))
		else:
			_point(user, field._center(pair[0]), true)
			_point(user, field._center(pair[1]), false)
		await _updated(v)
		_check(user.state.mini.revision == before + 1, "exactly one accepted swap")
		_check(other.state.mini.opponent == user.state.mini.board and user.state.mini.opponent_ice == other.state.mini.ice, "mirror and ice")
		if not iced and not a.state.mini.ice.is_empty():
			iced = true
			await _capture("fruit-frozen")
		await create_timer(0.14).timeout
	await _capture("fruit-points")
	await _until(func(): return a.state.finished and b.state.finished, "fruit clock", 65)
	_check(a.state.end_reason == "timeout" and a.state.mini.scores[0] >= 96 and a.state.mini.scores[1] >= 48, "fruit totals")


func _snake() -> void:
	_point(a, Vector2(140, 140), true)
	_point(a, Vector2(140, 210), false)
	b.screen_view.field.pads[2].button_down.emit()
	await _until(func(): return a.state.mini.headings == ["down", "down"] and b.state.mini.headings == ["down", "down"], "snake turn")
	await _capture("snake-turn")
	await _until(func(): return a.state.finished and b.state.finished, "snake collision")
	_check(a.state.winner == 0 and a.state.end_reason == "collision", "wall crash")


func _penguin() -> void:
	_point(a, Vector2(120, 202), true)
	_point(a, Vector2(300, 202), false)
	await _until(func(): return b.state.mini.locked[0], "aim lock")
	_check(not b.state.mini.has("aim") and b.state.mini.frames.is_empty(), "secret force")
	await _click(b, b.screen_view.field.stay)
	await _until(func(): return a.state.mini.phase == "replay" and b.state.mini.phase == "replay", "penguin impact")
	_check(a.state.mini.frames == b.state.mini.frames, "same collision physics")
	await create_timer(0.45).timeout
	await _capture("penguin-replay")
	await _until(func(): return a.state.finished and b.state.finished, "splash")
	_check(a.state.winner == 0 and a.state.end_reason == "splash", "knockout")


func _crane() -> void:
	for i in 5:
		var g: Dictionary = a.state.mini
		var start := int(g.pos)
		var target := int(g.target)
		var obstacles := PackedInt32Array(g.blocks)
		var queue := [start]
		var parents := {start: -1}
		while not queue.is_empty():
			var p := int(queue.pop_front())
			for delta: int in [-1, 1, -7, 7]:
				var to := p + delta
				if to >= 0 and to < 49 and absi(to % 7 - p % 7) <= 1 and to not in obstacles and not parents.has(to):
					parents[to] = p
					queue.append(to)
		var route := []
		var cell := target
		while cell != start:
			route.push_front(cell - parents[cell])
			cell = parents[cell]
		for delta: int in route:
			var v := int(a.state.version)
			var user = a if (absi(delta) == 1) == (int(g.horizontal) == 0) else b
			await _click(user, user.screen_view.field.pads[0 if delta < 0 else 1])
			await _updated(v)
		_check(a.state.mini.scores == [float(i+1), float(i+1)], "delivered by both axes")
	_check(a.state.finished and a.state.winner == null, "cooperative completion")


func _digits() -> void:
	for i in 3:
		var step := int(a.state.mini.step)
		for user in [a, b]:
			var value: String = ["0038", "8850", "8851"][i] if user == a else ["8851", "3333", "1234"][i]
			var field: Control = user.screen_view.field
			for digit in value:
				await _click(user, field.pads[posmod(int(digit) - 1, 10)])
			await _click(user, field.submit)
			if user == a:
				await _until(func(): return b.state.mini.locked[0], "locked digits")
				_check(b.state.mini.mine == null and b.state.mini.history.size() == maxi(0, i-1), "no leaked digits")
				if i == 0 and a.state.series == null:
					_disconnect()
					await _until(func(): return b.state.online.size() == 1, "pause with a private choice")
					await _until(func(): return b.state.online.size() == 2 and a.service.match_connected and a.state.online.size() == 2, "private rejoin")
					_check(a.state.mini.mine == value and b.state.mini.mine == null and b.state.mini.secret == null, "recover secret for its owner only")
		if i < 2:
			await _until(func(): return a.state.mini.step > step and b.state.mini.step > step, "next guess")
		if i == 1:
			_check(a.state.mini.history[0] == ["8850", 3.0] and b.state.mini.history[0][1] == 1, "each sees own exact hits")
			await _capture("digits-feedback")
	await _until(func(): return a.state.finished, "cracked digits")
	_check(a.state.winner == 0, "first cracker wins")


func _memory() -> void:
	var known := {}
	for _turn in 32:
		if a.state.finished:
			break
		var user = a if int(a.state.mini.turn) == 0 else b
		var step := int(a.state.mini.step)
		for move in 2:
			var faces: Array = a.state.mini.faces
			var picked := -1
			var first := -1
			for i in 16:
				if int(faces[i]) >= 0 and int(a.state.mini.owners[i]) < 0:
					first = i
			for i in 16:
				if int(faces[i]) >= 0 or not known.has(i):
					continue
				if first >= 0 and known[i] == faces[first]:
					picked = i
					break
				if first < 0 and known.values().count(known[i]) == 2:
					picked = i
					break
			if picked == -1:
				for i in 16:
					if int(faces[i]) < 0 and (picked == -1 or not known.has(i)):
						picked = i
			var v := int(a.state.version)
			_tap(user, Vector2(50 + 100 * (picked % 4), 50 + 100 * (picked / 4)))
			await _updated(v)
			known[picked] = a.state.mini.faces[picked]
			_check(known[picked] >= 0 and a.state.mini.faces == b.state.mini.faces, "both see revealed card")
		if a.state.mini.phase == "reveal":
			await _until(func(): return a.state.mini.step >= step+2 and b.state.mini.step >= step+2, "hide mismatch")
	_check(a.state.finished and a.state.mini.scores[0] + a.state.mini.scores[1] == 8, "all eight pairs")


func _duels(key: String) -> void:
	var count := 7 if key == "auction" else 6
	for i in count:
		var step := int(a.state.mini.step)
		for user in [a, b]:
			var pick := i if user == a else 6-i
			if key == "penalty":
				pick = 0 if user == a or int(a.state.mini.kicker) == 1 else 2
			await _click(user, user.screen_view.field.pads[pick])
			if user == a:
				await _until(func(): return b.state.mini.locked[0], "private choice")
				_check(not b.state.mini.has("answers") and b.state.mini.mine == null, "no leak")
		await _until(func(): return a.state.mini.phase == "reveal" and b.state.mini.phase == "reveal", "reveal")
		_check(a.state.mini.answers == b.state.mini.answers, "same duel")
		if i == 2:
			await _capture(key + "-reveal")
		await _until(func(): return a.state.finished and b.state.finished or a.state.mini.step >= step+2 and b.state.mini.step >= step+2, "next duel")
	if key == "penalty":
		_check(a.state.mini.scores == [3.0, 0.0], "three goals")
	else:
		_check(a.state.mini.hands == [[], []], "spent every card")


func _gomoku() -> void:
	var black := int(a.state.black)
	for i in 9:
		var user = a if a.state.turn == 0 else b
		var v := int(a.state.version)
		user._play(i % 2, i / 2)
		await _updated(v)
	_check(a.state.winner == black, "gomoku won by black")

func _maze() -> void:
	var links: Array = a.state.mini.links
	var queue := [0]
	var parents := {0: -1}
	while not queue.is_empty():
		var cell := int(queue.pop_front())
		for link in links[cell]:
			var other := int(link)
			if not parents.has(other):
				parents[other] = cell
				queue.append(other)
	var path := []
	var p := links.size() - 1
	_check(links.size() == 169 and a.state.mini.links == b.state.mini.links, "same 13 x 13 puzzle")
	while p != 0:
		path.push_front(p)
		p = parents[p]
	_check(path.size() >= 34 and path.size() <= 52, "distance bounds")
	var alternate := 1 if path[0] == 13 else 13
	_tap(b, b.screen_view.field._center(alternate))
	await _until(func(): return a.state.mini.positions[1] == alternate, "second starting direction")
	var delta := int(path.front())
	var run := 1
	while run < path.size() and links[path[run - 1]].size() == 2 and path[run] - path[run - 1] == delta:
		run += 1
	var pad: Button = a.screen_view.field.arrows[2 if delta == 13 else 3]
	var point := pad.get_global_rect().get_center()
	_pointer(point, true)
	await _until(func(): return a.state.mini.moves[0] >= run, "walk long press")
	await create_timer(0.36).timeout
	_pointer(point, false)
	await create_timer(0.23).timeout
	_check(a.state.mini.moves[0] == run and a.state.mini.positions[0] == path[run - 1], "stop at first branch or corner")
	for target in path.slice(run):
		var v := int(a.state.version)
		_tap(a, a.screen_view.field._center(target))
		await _updated(v)
		_check(b.state.mini.positions[0] == target, "maze movement")
		if not reconnected:
			reconnected = true
			_disconnect()
			await _until(func(): return a.state.online.size() == 1, "pause")
			var frozen := int(a.state.turn_remaining_ms)
			_check(not a.screen_view.get_node("%Resign").disabled and a.screen_view.get_node("%Resign").text=="退出", "leave while paused")
			await _capture("maze-paused")
			await _until(func(): return a.state.online.size() == 2 and b.service.match_connected, "reconnect")
			_check(b.state.mini.positions[0] == target and absf(b.state.turn_remaining_ms - frozen) < 150, "position and clock on reconnect")
			_check(b.state.mini.trail == [0.0, float(alternate)] and a.state.mini.trail[-1] == target, "seat trails restored separately")
	_check(a.state.winner == 0, "maze finish")


func _puzzle() -> void:
	for i in 9:
		var tiles: Array = a.state.mini.tiles.map(func(t): return int(t))
		if tiles[i] == i:
			continue
		var v := int(a.state.version)
		for index in [i, tiles.find(i)]:
			_tap(a, Vector2(index % 3 + 0.5, index / 3 + 0.5) * (400.0 / 3.0))
		await _updated(v)
	_check(a.state.winner == 0 and a.state.mini.scores[0] == 9, "puzzle finish")


func _odd() -> void:
	for i in 10:
		if i == 2:
			var wrong := (int(b.state.mini.odd) + 3) % 16
			var v := int(a.state.version)
			_tap(b, Vector2(wrong % 4, wrong / 4) * 100 + Vector2(50, 50))
			await _updated(v)
		for user in [a, b]:
			var odd := int(user.state.mini.odd)
			_tap(user, Vector2(odd % 4, odd / 4) * 100 + Vector2(50, 50))
		await _until(func(): return a.state.mini.level > i and b.state.mini.level > i, "odd response")
	_check(a.state.mini.scores == [20.0, 19.0], "odd scoring")


func _kitchen() -> void:
	for i in 8:
		for item in a.state.mini.order:
			var v := int(a.state.version)
			_tap(a, a.screen_view.field._ingredient_rect(int(item)).get_center())
			await _updated(v)
		_check(b.state.mini.served[0] == i + 1, "served order")
	_check(a.state.winner == 0, "kitchen finish")


func _cards(key: String) -> void:
	for i in 5:
		var step := int(a.state.mini.step)
		for user in [a, b]:
			var field: Control = user.screen_view.field
			if key == "quiz":
				await _click(user, field.get_node("%MineA" if user == a else "%MineB"))
				await _click(user, field.get_node("%GuessB"))
			else:
				var line: LineEdit = field.get_node("%Answer")
				line.text = "今天去吹海风" if user == a else "去爬山"
				line.text_changed.emit(line.text)
			if user == a and i == 0:
				var rect: Rect2 = field.get_node("%Submit").get_global_rect()
				_pointer(rect.get_center(), true)
				_pointer(rect.end + Vector2(6, 6), false)
				_check(a.screen_view.seq == 0, "slide off to cancel card submit")
			await _click(user, field.get_node("%Submit"))
			if user == a:
				await _until(func(): return b.state.mini.locked[0], "hidden answer")
				_check(not b.state.mini.has("answers") and not str(b.state.mini).contains("今天去吹海风"), "no early answer")
		await _until(func(): return a.state.mini.phase == "reveal" and b.state.mini.phase == "reveal", "reveal")
		if i == 0:
			await _capture(key + "-revealed")
		if key == "chat":
			for user in [a, b]:
				await _click(user, user.screen_view.field.get_node("%Submit"))
		await _until(func(): return (a.state.finished and b.state.finished) or (a.state.mini.step > step+1 and b.state.mini.step > step+1), "next card")
	if key == "quiz":
		_check(a.state.mini.scores == [5.0, 0.0], "guessing score")
	else:
		_check(a.state.winner == null, "casual game")


func _draw_words() -> void:
	for i in 4:
		var expected := (int(a.state.round_id) - 1 + i) % 2
		_check(int(a.state.mini.artist) == expected and int(b.state.mini.artist) == expected, "alternate artist")
		var artist = a if expected == 0 else b
		var guesser = b if artist == a else a
		var step := int(a.state.mini.step)
		_check(not guesser.state.mini.has("answer") and artist.state.mini.has("answer"), "role secrecy")
		_point(artist, Vector2(110, 230), true)
		_point(artist, Vector2(270, 170), false)
		await _until(func(): return guesser.state.mini.lines.size() > 0, "shared ink")
		if i == 0:
			_point(artist, Vector2(90, 280), true)
			_point(artist, Vector2(305, 280), false)
			await _until(func(): return guesser.state.mini.lines.size() == 2, "incremental ink")
			_disconnect()
			await _until(func(): return artist.state.online.size() == 1, "artist sees pause")
			await _until(func(): return artist.state.online.size() == 2 and guesser.service.match_connected, "guesser reconnected")
			_check(guesser.state.mini.lines.size() == 2 and not guesser.state.mini.has("answer"), "private canvas replay")
			var reset: Button = artist.screen_view.field.reset
			await _click(artist, reset)
			await create_timer(0.32).timeout
			_check(guesser.state.mini.lines.size() == 2 and reset.text.contains("再按"), "single accidental tap preserves drawing")
			await _click(artist, reset)
			await _until(func(): return guesser.state.mini.lines.is_empty(), "clear canvas")
			_point(artist, Vector2(90, 100), true)
			_point(artist, Vector2(240, 200), false)
			await _until(func(): return guesser.state.mini.lines.size() == 1, "draw again")
		var index: int = guesser.state.mini.words.find(artist.state.mini.answer)
		var controls: Control = guesser.screen_view.get_node("%Controls")
		await _click(guesser, controls.get_child(index / 3).get_child(index % 3))
		await _until(func(): return a.state.mini.phase == "reveal" and b.state.mini.phase == "reveal", "guess reveal")
		await _until(func(): return (a.state.finished and b.state.finished) or (a.state.mini.step > step+1 and b.state.mini.step > step+1), "next word")
	_check(a.state.mini.scores == [4.0, 4.0], "drawing goal")


func _jump() -> void:
	_check(a.state.mini.total == 8, "eight jumps")
	for i in 8:
		await _until(func(): return not a.screen_view.field.pads[0].disabled and not b.screen_view.field.pads[0].disabled, "jump available")
		var g: Dictionary = a.state.mini
		var target: float = float(g.target) * g.charge_ms / (1400.0 - g.target_end + g.target)
		_check(g.target == b.state.mini.target and g.target_end == b.state.mini.target_end, "identical motion")
		_check((g.target == g.target_end) == (i < 2), "two stationary platforms first")
		_check(a.screen_view.field._target(1400) == g.target_end, "client cloud reaches endpoint")
		var button: Button = a.screen_view.field.pads[0]
		_pointer(button.get_global_rect().get_center(), true)
		b.screen_view.field.pads[0].button_down.emit()
		b.screen_view.field.pads[0].button_up.emit()
		await create_timer(maxf((target - 8) / 1000, 0.1)).timeout
		_pointer(button.get_global_rect().get_center(), false)
		await _until(func(): return a.state.mini.jumps.size() == i+1 and b.state.mini.jumps.size() == i+1, "jump")
	_check(a.state.mini.scores[0] >= 12 and a.state.mini.scores[1] == 0, "charge timing and short taps")


func _ice() -> void:
	for i in 6:
		var user = a if int(a.state.mini.turn) == 0 else b
		_point(user, Vector2(200, 180), true)
		_point(user, Vector2(200 + 8 * (i % 3 - 1), 273), false)
		await _until(func(): return a.state.mini.phase == "replay" and b.state.mini.phase == "replay", "ice replay")
		_check(a.state.mini.frames == b.state.mini.frames, "same simulation")
		if i == 2:
			await _capture("ice-replay")
		await _until(func(): return a.state.mini.shot > i and b.state.mini.shot > i, "next shot")
	_check(a.state.mini.discs.size() == 6, "six pucks")


func _light() -> void:
	for i in 5:
		b.screen_view.field.pads[0].button_down.emit()
		await _until(func(): return a.state.mini.phase == "go", "green light")
		var button: Button = a.screen_view.field.pads[0]
		_pointer(button.get_global_rect().get_center(), true)
		_pointer(button.get_global_rect().get_center(), false)
		await _until(func(): return a.state.mini.phase == "reveal", "reaction scored")
		await _until(func(): return (a.state.finished and b.state.finished) or (a.state.mini.phase == "wait" and b.state.mini.phase == "wait"), "next light")
	_check(a.state.winner == 0 and a.state.mini.scores[1] == 0, "false starts")


func _rhythm() -> void:
	print("Measured rhythm round trip: ", a.state.latency_ms, " ms")
	_check(a.state.mini.notes == b.state.mini.notes and a.state.mini.notes.size() == 48, "shared chart")
	var i := 0
	var slips := []
	for note in a.state.mini.notes:
		await _until(func(): return a.screen_view.field.elapsed >= note[0] - 15, "note")
		var lane := int(note[1])
		slips.append(a.screen_view.field.elapsed - note[0])
		var button: Button = a.screen_view.field.pads[lane]
		_pointer(button.get_global_rect().get_center(), true)
		_pointer(button.get_global_rect().get_center(), false)
		var sent := int(a.screen_view.seq)
		_pointer(button.get_global_rect().get_center(), true)
		_pointer(button.get_global_rect().get_center(), false)
		_check(a.screen_view.seq == sent, "one tap per note")
		b.screen_view.field.pads[1-lane].button_down.emit()
		i += 1
		if i == 34:
			_check(a.screen_view.field.stage == 2, "final tempo crossed")
	await _until(func(): return a.state.finished and b.state.finished, "song ends")
	print("Rhythm frame offsets: ", slips.min(), "–", slips.max(), " ms, perfect/good/missed ", a.state.mini.hits.count(2.0), "/", a.state.mini.hits.count(1.0), "/", a.state.mini.hits.count(-1.0))
	if a.state.mini.scores[0] < 80 or b.state.mini.hits.count(0.0) < 40:
		print("Timing samples ", slips, " scored ", a.state.mini.hits, " guest ", b.state.mini.hits)
	_check(a.state.mini.scores[0] >= 80 and a.state.mini.scores[1] == 0, "rhythm score")
	_check(b.state.mini.hits.count(0.0) >= 40, "wrong hand consumes note")
