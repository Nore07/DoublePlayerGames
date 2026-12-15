extends SceneTree

const APP := preload("res://main.tscn")
var app
var failures := 0
var folder := OS.get_environment("PARTY_CAPTURE_DIR")


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", detail)


func _settle() -> void:
	for i in 5:
		await process_frame


func _capture(label: String) -> void:
	await _settle()
	if not folder.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder.path_join(label + ".png"))


func _click(button: Button) -> void:
	var rect := button.get_global_rect()
	_check(button.is_visible_in_tree() and not button.disabled, "not available " + button.name)
	_check(app.get_global_rect().encloses(rect), "outside screen " + button.name)
	var e := InputEventMouseButton.new()
	e.position = rect.get_center()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	root.push_input(e, true)
	e.pressed = false
	root.push_input(e, true)
	await _settle()


func _run() -> void:
	app = APP.instantiate()
	app.service.profile = "qa-" + str(randi())
	root.add_child(app)
	if not app.service.profile.begins_with("qa-"):
		quit(1)
		return
	_check(app.service.enter_guest("小青蛙")=="","local player")
	app._show_lobby()
	await _settle()
	var home = app.screen_view
	if not home.details.has_node("%Practice"):
		printerr("FAIL: offline mode lost its single device entrance")
		quit(1)
		return
	for id in app.Catalog.GAMES:
		home = app.screen_view
		home.show_details(id)
		await _settle()
		if id=="gomoku" or id=="jump":
			await _capture(id+"-entry")
		await _click(home.details.get_node("%Practice"))
		_check(app.page=="practice" and not app.service.in_room and app.service.lan.peer==null,"no room "+id)
		var sample = app.screen_view
		_check(sample.key==id and sample.field != null,"field "+id)
		await _capture(id)
		if id=="gomoku":
			sample.field.played.emit(2,3)
			sample.field.played.emit(2,3)
			_check(sample.game.moves.size()==1 and sample.game.turn==1,"reject occupied")
			for i in range(1,9):
				sample.field.played.emit(2+i%2,3+i/2)
			_check(sample.game.finished and sample.game.winner==0 and sample.get_node("%Hint").text.contains("黑棋获胜"),"shared board")
			await _capture("gomoku-won")
		elif id=="odd":
			for i in 10:
				sample.field.played.emit({"index":sample.game.boards[i][0]})
				await process_frame
			_check(sample.game.finished and sample.game.scores[0]==20,"finish solo odd without a second player")
		elif id=="chat":
			sample.field.played.emit({"text":"今天很开心"})
			await _settle()
			_check(sample.game.phase=="reveal" and sample.game.answers[1]!=null,"local example response")
			sample.field.played.emit({"op":"next"})
			await _settle()
			_check(sample.game.number==2,"chat advances offline")
		elif id in ["crane","locks"]:
			_check(sample.seat==0,"default seat")
			await _click(sample.get_node("%Swap"))
			_check(sample.seat==1 and sample.field.seat==1,"control both sides")
		elif id=="bomb":
			sample.field.played.emit({"number":1 if sample.game.secret!=1 else 99})
			await _settle()
			_check(sample.seat==1 and sample.game.turn==1,"pass phone for next turn")
		elif id=="cake":
			sample.field.played.emit({"index":3})
			await _settle()
			_check(sample.game.phase=="pick" and sample.game.secrets[1]!=null,"simulated choice")
		elif id=="draw":
			sample.field.played.emit({"op":"ink","color":1,"points":[1,2,3,4]})
			await _settle()
			_check(sample.game.lines.size()==1,"offline drawing")
		var before = sample.game
		await _click(sample.get_node("%Reset"))
		_check(sample.game!=before and not sample.game.finished and sample.seat==0, "fresh "+id)
		await _click(sample.get_node("%Back"))
		_check(app.page=="lobby" and app.screen_view.details.visible and app.screen_view.selected_game==id,"return "+id)
	home = app.screen_view
	home.show_tab(true)
	await _settle()
	await _capture("party-entry")
	await _click(home.party.get_node("%PreviewParty"))
	for i in 5:
		_check(app.page=="practice" and app.screen_view.index==i and app.screen_view.games.size()==5,"five games")
		await _click(app.screen_view.get_node("%Next"))
	_check(app.page=="lobby" and app.screen_view.party.visible and not app.service.in_room,"end preview")
	if not failures:
		print("PASS: all 30 offline practice screens, hotseat, cooperative control, prompts, reset and five-game preview")
	quit(1 if failures else 0)
