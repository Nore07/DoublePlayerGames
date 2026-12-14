extends "res://arcade/playfield.gd"

var mine := -1
var guess := -1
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
	if g.get("lan",false):
		_update_pair(old)
		return
	var quiz := key == "quiz"
	var reveal: bool = g.phase == "reveal"
	%Prompt.text = g.prompt
	%Questions.visible = quiz and not reveal
	%Answer.visible = not quiz and not reveal
	%Reveal.visible = reveal
	%Skip.visible = not quiz and not reveal
	%Submit.visible = not reveal
	%Submit.text = "揭晓答案" if quiz else "查看回答"
	if reveal:
		cue.emit(5)
		%Scroll.scroll_vertical = 0
		%Answer.clear()
		if quiz:
			%Me.text = _answer_line("我", seat)
			%Friend.text = _answer_line("小兔", 1 - seat)
		else:
			%Me.text = "我  ·  " + _answer(g.answers[seat])
			%Friend.text = "小兔  ·  " + _answer(g.answers[1 - seat])
	elif quiz:
		_select_style()
	message.emit("选择并竞猜" if quiz else "写下回答或跳过", "小兔使用预设答案 · 内容仅在本次预览中显示")
	_enabled()


func _update_pair(old: Dictionary) -> void:
	var quiz := key == "quiz"
	var reveal: bool = g.phase == "reveal"
	var submitted: bool = g.confirmed[seat] if reveal else g.locked[seat]
	if g.step != old.get("step"):
		mine = -1
		guess = -1
		%Answer.release_focus()
		%Answer.clear()
		%Scroll.scroll_vertical = 0
		if reveal:
			cue.emit(5)
	%Prompt.text = g.prompt
	%GuessTitle.text = "猜好友会选"
	%Questions.visible = quiz and not reveal
	%Answer.visible = not quiz and not reveal
	%Answer.editable = active and not submitted
	%Reveal.visible = reveal
	%Skip.visible = not quiz and not reveal and not submitted
	%Submit.visible = true
	var action := "锁定答案" if quiz else "提交回答"
	if reveal:
		action = "查看成绩" if g.number == g.total else "下一张"
		if quiz:
			%Me.text = _answer_line("我",seat)
			%Friend.text = _answer_line("好友",1-seat)
		else:
			%Me.text = "我  ·  " + _answer(g.answers[seat])
			%Friend.text = "好友  ·  " + _answer(g.answers[1-seat])
	elif quiz:
		_select_style()
	elif submitted and g.get("mine") == null:
		%Answer.placeholder_text = "已跳过"
	else:
		%Answer.placeholder_text = "在这里写下你的回答"
	%Submit.text = "等待好友" if submitted else action
	var subject := "一起揭晓" if reveal else ("选择并竞猜" if quiz else "说说你的想法")
	var tip := "双方提交后，一起查看回答" if not quiz else "先选自己的答案，再猜好友的选择"
	if reveal:
		tip = "双方确认后继续"
	elif submitted:
		tip = "已提交，等待好友作答" if not quiz else "已锁定，等待好友或倒计时结束"
	message.emit("%d / %d  ·  %s" % [g.number,g.total,subject],tip)
	_enabled()


func _answer(value: Variant) -> String:
	return "跳过了" if value == null else str(value)


func _answer_line(title: String, who: int) -> String:
	if g.answers[who] == null:
		return title + "未作答"
	var other := 1 - who
	var answer: String = g.choices[int(g.answers[who])]
	var prediction: String = g.choices[int(g.guesses[who])]
	var result := "猜中 +1" if g.guesses[who] == g.answers[other] else "未猜中"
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
		var selected := &"ArcadeStart"
		a.theme_type_variation = selected if i == mine else &"ArcadeTab"
		b.theme_type_variation = selected if i == guess else &"ArcadeTab"
		a.disabled = not active or (g.get("lan",false) and g.locked[seat])
		b.disabled = a.disabled


func _enabled() -> void:
	if g.get("lan",false):
		if g.phase == "reveal":
			%Submit.disabled = not active or g.confirmed[seat]
			return
		if g.locked[seat]:
			%Submit.disabled = true
			%Skip.disabled = true
			return
	var filled: bool = mine >= 0 and guess >= 0 if key == "quiz" else not %Answer.text.strip_edges().is_empty()
	%Submit.disabled = not active or not filled
	%Skip.disabled = not active


func _submit() -> void:
	if %Submit.disabled:
		return
	if g.get("lan",false) and g.phase == "reveal":
		_post({"op":"next"})
	elif key == "quiz":
		_post({"answer": mine, "guess": guess})
	else:
		_post({"text": %Answer.text.strip_edges()})


func _post(data: Dictionary) -> void:
	if active:
		%Answer.release_focus()
		%Submit.disabled = true
		%Skip.disabled = true
		played.emit(data)
