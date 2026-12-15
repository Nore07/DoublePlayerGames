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
	var profile := "qa-" + str(randi())
	app = APP.instantiate()
	app.service.profile = profile
	root.add_child(app)
	await _settle()
	_check(app.page == "guest" and app.service.nickname.is_empty(), "new profile")
	await _capture("guest")
	await _click(app.screen_view.get_node("%Back"))
	_check(app.page == "notices", "licenses before entry")
	var markers := ["1.5.0", "Nore07", "Adobe", "TakWolf", "Godot Engine", "Copyright", "MIT"]
	for i in markers.size():
		var body: String = app.screen_view.get_node("%Body").text
		_check(app.screen_view.page == i and markers[i] in body, "legal page " + str(i))
		await _click(app.screen_view.get_node("%NextPage"))
	await _click(app.screen_view.get_node("%Done"))
	for invalid in ["   ", "昵称!", "12345678901"]:
		app.screen_view.get_node("%Nickname").text = invalid
		await _click(app.screen_view.get_node("%Submit"))
		_check(app.page == "guest" and app.notice.visible and app.service.nickname.is_empty(), "reject nickname")
	app.screen_view.get_node("%Nickname").text = "  云朵小猫  "
	await _click(app.screen_view.get_node("%Submit"))
	_check(app.page == "lobby" and app.service.nickname == "云朵小猫", "local nickname")
	await _capture("box")
	var home = app.screen_view
	await _click(home.box.get_node("%Grid/maze"))
	await _click(home.details.get_node("%Favorite"))
	await _capture("detail")
	await _click(home.details.get_node("%Back"))
	await _click(home.get_node("%PartyTab"))
	await _capture("party")
	await _click(home.party.get_node("%CreateGroup"))
	home.editor.get_node("%GroupName").text = "周末挑战"
	for id in ["maze", "puzzle", "jump", "blocks", "race"]:
		await _click(home.editor.get_node("%Grid/" + id))
	await _capture("picker")
	await _click(home.editor.get_node("%Save"))
	_check(home.groups.size() == 1 and home.current == 1, "custom playlist")
	await _click(home.get_node("%BoxTab"))
	await _click(home.get_node("%ProfileButton"))
	await _click(app.screen_view.get_node("%AvatarGrid/frog"))
	_check(app.service.player.avatar == "frog", "choose avatar")
	await _capture("profile")
	await _click(app.screen_view.get_node("%About"))
	app._back()
	await _settle()
	_check(app.page == "profile", "back from notices")
	await _click(app.screen_view.get_node("%Rename"))
	app.screen_view.get_node("%Nickname").text = "游戏小青蛙_01"
	await _click(app.screen_view.get_node("%Submit"))
	_check(app.page == "profile" and app.service.nickname == "游戏小青蛙_01", "rename")
	_check(not app.service.in_room and app.service.lan.peer == null, "offline")
	app.queue_free()
	await _settle()
	app = APP.instantiate()
	app.service.profile = profile
	root.add_child(app)
	await _settle()
	_check(app.page == "lobby" and app.service.nickname == "游戏小青蛙_01", "restore on launch")
	_check(app.service.player.avatar == "frog" and app.screen_view.favorites == ["maze"], "same shelf")
	_check(app.screen_view.groups.size() == 1 and app.screen_view.groups[0].title == "周末挑战", "playlist persisted")
	var other := APP.instantiate()
	other.service.profile = profile + "-friend"
	root.add_child(other)
	await _settle()
	_check(other.page == "guest" and other.service.nickname.is_empty(), "isolated profiles")
	other.queue_free()
	await _settle()
	if failures == 0:
		print("PASS: local guest, validation, rename, avatar, favorites, playlist, persistence, isolated profiles and seven notices")
	quit(1 if failures else 0)
