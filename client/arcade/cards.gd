extends "res://arcade/playfield.gd"

var mine := -1
var guess := -1
var sending := false
var keyboard_height := 0


func setup() -> void:
	%Art.texture = Catalog.icon(key)
	%Submit.pressed.connect(_submit)
	%Skip.pressed.connect(_post.bind({"op": "skip"}))
	%Answer.text_changed.connect(func(_text): _enabled())
	%Answer.text_submitted.connect(func(_text): _submit())
	for i in 2:
		[%MineA, %MineB][i].pressed.connect(_choose.bind(true, i))
		[%GuessA, %GuessB][i].pressed.connect(_choose.bind(false, i))


func tick(ms: int) -> void:
	super.tick(ms)
	if key != "chat" or OS.get_name() != "Android":
		return
	var keyboard := DisplayServer.virtual_keyboard_get_height() if %Answer.has_focus() else 0
	if keyboard == keyboard_height:
		return
	keyboard_height = keyboard
	var viewport_height := get_viewport_rect().size.y
	var available := viewport_height * (1.0 - float(keyboard) / maxi(1, DisplayServer.window_get_size().y))
	%Scroll.offset_bottom = clampf(available - get_global_rect().end.y, minf(0, 112 - size.y), 0)
	if keyboard > 0:
		%Scroll.ensure_control_visible.call_deferred(%Answer)


func update_play(old: Dictionary) -> void:
	var quiz := key == "quiz"
	var reveal: bool = g.phase == "reveal"
	var locked: bool = g.locked[seat]
	if old.get("step") != g.step:
		mine = -1
		guess = -1
		%Answer.clear()
		%Answer.release_focus()
		%Scroll.scroll_vertical = 0
		if reveal:
			cue.emit(5)
	sending = false
	%Prompt.text = g.prompt
	%Questions.visible = quiz and not reveal
	%Answer.visible = not quiz and not reveal and not locked
	%Reveal.visible = reveal or (not quiz and locked)
	%Skip.visible = not quiz and not reveal and not locked
	%Submit.visible = not (quiz and reveal)
	%Submit.text = "锁定答案" if quiz else "提交回答"
	if reveal:
		_show_answers(quiz)
	elif locked:
		%Submit.text = "已提交，等待好友"
		if quiz:
			mine = int(g.mine[0])
			guess = int(g.mine[1])
		else:
			%Me.text = "我  ·  " + _answer(g.mine)
			%Friend.text = "好友还在思考…"
	elif g.locked[1-seat]:
		%Submit.text = "锁定并揭晓"
	if quiz:
		_select_style()
	var title := "第 %d / %d " % [g.number, g.total] + ("题" if quiz else "张")
	var bottom := "猜中好友的选择得 1 分" if quiz else "双方提交才会公开，也可以跳过"
	if reveal:
		bottom = "稍后自动翻页" if quiz else "两人都确认后继续"
	elif g.locked[1-seat]:
		bottom = "好友已经提交，正在等你"
	message.emit(title, bottom)
	_enabled()


func _show_answers(quiz: bool) -> void:
	var other := 1 - seat
	if quiz:
		%Me.text = _answer_line("我", seat)
		%Friend.text = _answer_line("好友", other)
	else:
		%Me.text = "我  ·  " + _answer(g.answers[seat])
		%Friend.text = "好友  ·  " + _answer(g.answers[other])
		%Submit.text = "结束聊天" if g.number == g.total else "翻下一张"
		if g.confirmed[seat]:
			%Submit.text = "等待好友确认"


func _answer(value: Variant) -> String:
	return "跳过了" if value == null else str(value)


func _answer_line(title: String, who: int) -> String:
	var other := 1 - who
	if g.answers[who] == null:
		return title + "没有提交"
	var answer: String = g.choices[int(g.answers[who])]
	var prediction: String = g.choices[int(g.guesses[who])]
	var result := "猜中 +1" if g.guesses[who] == g.answers[other] else "未猜中"
	if g.answers[other] == null:
		result = "对方未答"
	return "%s选了「%s」\n猜对方选「%s」 · %s" % [title, answer, prediction, result]


func _choose(own: bool, index: int) -> void:
	if own:
		mine = index
	else:
		guess = index
	_select_style()
	_enabled()
	cue.emit(3 if own else 4)


func _select_style() -> void:
	for i in 2:
		var a: Button = [%MineA, %MineB][i]
		var b: Button = [%GuessA, %GuessB][i]
		a.text = g.choices[i]
		b.text = g.choices[i]
		var selected := &"ActiveTab" if g.locked[seat] else &"ArcadeStart"
		a.theme_type_variation = selected if i == mine else &"ArcadeTab"
		b.theme_type_variation = selected if i == guess else &"ArcadeTab"
		a.disabled = not active or g.locked[seat]
		b.disabled = a.disabled


func _enabled() -> void:
	if g.is_empty():
		return
	var enabled := active and not sending
	%Skip.disabled = not enabled
	if g.phase == "reveal":
		enabled = enabled and key == "chat" and not g.confirmed[seat]
	elif key == "quiz":
		enabled = enabled and not g.locked[seat] and mine >= 0 and guess >= 0
	else:
		enabled = enabled and not g.locked[seat] and not %Answer.text.strip_edges().is_empty()
	%Submit.disabled = not enabled


func _submit() -> void:
	if %Submit.disabled:
		return
	if g.phase == "reveal":
		_post({"op": "next"})
	elif key == "quiz":
		_post({"answer": mine, "guess": guess})
	else:
		_post({"text": %Answer.text.strip_edges()})


func _post(data: Dictionary) -> void:
	if sending or not active:
		return
	%Answer.release_focus()
	sending = true
	_enabled()
	played.emit(data)
