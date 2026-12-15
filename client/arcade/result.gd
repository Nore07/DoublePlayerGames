extends Control

const Catalog := preload("res://arcade/catalog.gd")
const Sounds := preload("res://arcade/sounds.gd")
const ArcadeMatch := preload("res://arcade/match.gd")


func present(state: Dictionary) -> void:
	var key: String = state.game_id
	var own := int(state.seat)
	var s: Variant = state.get("series")
	var total: bool = s != null and s.done
	var ranked := key not in Catalog.SHARED
	var winner: Variant = state.winner
	var scores: Array = [0, 0]
	%Left.text = "我"
	%Right.text = state.players[1 - own]
	%Heading.text = Catalog.title(key)
	%Round.text = "本局结算"
	%Next.visible = s != null and not total
	%Banner.texture = Catalog.icon(key)
	%Banner.custom_minimum_size.y = 134
	%Detail.text = _detail(state)
	if key != "gomoku":
		scores = state.mini.left if key == "maze" else state.mini.scores
	if s != null:
		%Heading.text = "派对总成绩" if total else "五局派对"
		%Round.text = "第 %d / %d 局" % [s.index, s.total]
		scores = s.scores
		if total:
			%Banner.texture = Catalog.CUP
			winner = s.winner
			ranked = s.history.any(func(item): return item.ranked)
			%Detail.text = "五局累计积分" if ranked else "一起完成了 5 局休闲游戏"
		else:
			%Banner.custom_minimum_size.y = 82
			%NextGame.text = "下一局 · " + Catalog.title(s.next_game)
			%NextBadge.texture = Catalog.icon(s.next_game)
			%NextRules.text = Catalog.rules(s.next_game, int(state.get("catalog", 1)))
			if s.next_game == "gomoku":
				%NextRules.text = "快棋 · 每步 5 秒，3 次读秒。" + %NextRules.text
			%Detail.text = Catalog.title(key) + " · " + %Detail.text + "　|　累计积分"
		for item in s.history:
			_add_row(item, own)
	if state.abandoned:
		%Outcome.text = "连接超时"
		%Detail.text = "已中断派对，两人确认后重新抽取" if s != null else "两人确认后可重开"
	elif ranked:
		if winner == null:
			%Outcome.text = "派对平局" if total else "本局平局"
		elif int(winner) == own:
			%Outcome.text = "你赢得了派对！" if total else "这局你赢了！"
		else:
			%Outcome.text = "好友赢得了派对" if total else "好友赢了这局"
	else:
		%Outcome.text = "共同完成" if total or state.end_reason != "resignation" else "提前结束"
		if not total and key in ["crane", "locks"] and state.end_reason == "timeout":
			%Outcome.text = "时间到"
	%Score.text = "%d : %d" % [int(scores[own]), int(scores[1 - own])]
	if s == null and key == "maze":
		%Score.add_theme_font_size_override("font_size", 21)
		%Score.text = "余 %d 步  :  余 %d 步" % [scores[own], scores[1 - own]]
	if s == null and key == "chase":
		%Score.text = "%.1f : %.1f" % [scores[own] / 10.0, scores[1-own] / 10.0]
	%ScorePanel.visible = ranked or (s != null and not total)
	if s == null and (key in ["digits", "penguin", "bomb", "jungle", "cake"] or state.end_reason in ["collision", "overflow"]):
		%ScorePanel.hide()
	if s == null and (key in Catalog.NEW_ICONS or key in Catalog.CHALLENGE) and not state.abandoned and state.end_reason != "resignation":
		_show_position(state)
	var interrupted: bool = not total and (state.end_reason == "resignation" or (key in ["crane", "locks"] and state.end_reason == "timeout"))
	if not state.abandoned and not interrupted and (winner == null or int(winner) == own):
		_celebrate(total)


func _show_position(state: Dictionary) -> void:
	var mini: Dictionary = state.mini
	# Render the same seat's final snapshot without attaching network input or a clock.
	%Banner.custom_minimum_size.y = 82
	%Recap.show()
	var field := ArcadeMatch.create_field(state.game_id)
	%Recap.add_child(field)
	field.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var actions := VBoxContainer.new()
	actions.hide()
	field.add_child(actions)
	field.recap = true
	ArcadeMatch.configure_field(field, state, actions)
	field.receive(mini, false, int(mini.duration_ms))
	field.tick(int(mini.duration_ms))


func _celebrate(total: bool) -> void:
	var audio := Sounds.new()
	add_child(audio)
	var notes := [2, 3, 4, 6] if total else [3, 5]
	var chime := create_tween()
	for note in notes:
		chime.tween_callback(audio.cue.bind(note))
		chime.tween_interval(0.095)
	await get_tree().process_frame
	if is_inside_tree():
		%Outcome.pivot_offset = %Outcome.size / 2
		%Outcome.scale = Vector2.ONE * 0.85
		var pop := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		pop.tween_property(%Outcome, "scale", Vector2.ONE, 0.24)


func _detail(state: Dictionary) -> String:
	if state.abandoned:
		return ""
	if state.end_reason == "resignation":
		return "提前结束" if state.game_id in Catalog.SHARED else "认输结算"
	if state.series == null and state.game_id == "maze" and state.mini.has("solution"):
		return "我走了 %d 步 · 蓝线为最短路线（%d 步）" % [
			state.mini.moves[int(state.seat)], state.mini.solution.size() - 1]
	if state.series == null and state.game_id == "rhythm":
		return "我的最长连击  %d  ·  满分 %d 分" % [ArcadeMatch.Rhythm.best_combo(state.mini.hits), state.mini.notes.size() * 2]
	if state.series == null and state.game_id == "jump":
		var centers := 0
		for jump in state.mini.jumps:
			centers += int(jump[2] == 2)
		return "我正中 %d 次  ·  完成 %d / %d 跳" % [centers, state.mini.jumps.size(), state.mini.total]
	if state.game_id == "crane":
		return "共同送达 %d / 5 箱" % state.mini.scores[0]
	if state.game_id == "locks":
		return "共同解开 %d / 3 把锁" % state.mini.scores[0]
	if state.game_id == "bomb":
		return ("好友" if state.winner == state.seat else "你") + "猜中了 %d" % state.mini.secret
	if state.game_id == "cake":
		if state.winner == null:
			return "同轮都吃到了芥末"
		return ("好友" if state.winner == state.seat else "你") + "吃到了芥末"
	if state.game_id == "jungle":
		var loser := "好友" if state.winner == state.seat else "你"
		return {"timeout": "走棋超时", "limit": "满 100 步和棋", "repetition": "三次重复局面",
			"den": "攻入兽穴", "eliminated": loser + "的棋子被吃光", "blocked": loser + "无路可走"}.get(state.end_reason, "棋局结束")
	if state.game_id == "blocks" and state.end_reason == "overflow":
		if state.winner == null:
			return "双方同时堆到顶"
		return ("好友" if state.winner == state.seat else "你") + "的方块堆到顶"
	if state.game_id == "chase":
		return "老鼠存活时间（秒）" if state.series == null else "存活 %.1f 比 %.1f 秒" % [
			state.mini.scores[int(state.seat)] / 10.0, state.mini.scores[1 - int(state.seat)] / 10.0]
	if state.game_id == "digits":
		if state.winner == null:
			return "同轮猜中" if state.end_reason == "complete" else "12 轮都未猜中"
		return "第 %d 轮猜中谜底" % state.mini.number
	if state.game_id == "penguin":
		if state.end_reason == "center":
			return "七轮后距中心一样远" if state.winner == null else "第七轮比距中心远近"
		if state.winner == null:
			return "双方同时落水"
		return "好友落水" if state.winner == state.seat else "你落水了"
	if state.game_id == "snake" and state.end_reason == "collision":
		if state.winner == null:
			return "双方同时碰撞"
		var loser := 1 - int(state.winner)
		var causes := {"wall": "撞墙", "body": "撞到对手", "self": "撞到自己"}
		return ("你" if loser == int(state.seat) else "好友") + causes[state.mini.causes[loser]]
	if state.game_id == "chat":
		return "一起翻完了 5 张聊天卡"
	if state.game_id == "draw":
		return "共同猜中 %d / 4 题" % state.mini.scores[0]
	if state.game_id == "gomoku":
		return "和棋" if state.winner == null else "胜负已分"
	var a := int(state.seat)
	var scores: Array = state.mini.scores
	var reason := "时间到" if state.end_reason == "timeout" else "挑战完成"
	var units := {"race": "行驶格数", "paint": "占领地砖", "dots": "围成方格", "blocks": "累计消行", "dive": "存入珍珠"}
	if state.game_id in units:
		reason = units[state.game_id]
	if state.game_id == "maze":
		reason = "离终点的步数" if state.end_reason == "timeout" else "剩余步数"
		scores = state.mini.left
	if state.series == null:
		return "剩余步数 · 越少越好" if state.game_id == "maze" else reason + " · 本局得分"
	return "%s %d : %d" % [reason, int(scores[a]), int(scores[1 - a])]


func _add_row(item: Dictionary, own: int) -> void:
	var row := HBoxContainer.new()
	var image := TextureRect.new()
	image.texture = Catalog.icon(item.game_id)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size = Vector2(36, 36)
	row.add_child(image)
	var name_tag := Label.new()
	name_tag.text = Catalog.title(item.game_id)
	name_tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_tag)
	var tally := Label.new()
	tally.add_theme_color_override("font_color", Color("#bfd6a9"))
	tally.add_theme_font_size_override("font_size", 16)
	tally.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if item.end_reason == "resignation":
		tally.text = "认输" if item.ranked else "提前结束"
	elif item.game_id == "draw":
		tally.text = "猜中 %d / 4" % item.scores[0]
	elif item.game_id == "crane":
		tally.text = "送达 %d / 5" % item.scores[0]
	elif item.game_id == "locks":
		tally.text = "开锁 %d / 3" % item.scores[0]
	elif item.game_id == "chase":
		tally.text = "%.1f 比 %.1f 秒" % [item.scores[own] / 10.0, item.scores[1-own] / 10.0]
	elif item.game_id in ["jungle", "cake", "bomb"] or item.end_reason == "overflow":
		tally.text = {"hit": "猜中数字", "wasabi": "芥末揭晓", "den": "占领兽穴", "eliminated": "吃光棋子",
			"blocked": "无路可走", "timeout": "超时", "overflow": "堆到顶", "repetition": "重复局面",
			"limit": "满 100 步"}.get(item.end_reason, "已完成")
	elif item.end_reason == "collision":
		tally.text = "同时碰撞" if item.winner == null else "碰撞出局"
	elif item.game_id == "penguin":
		tally.text = "比距中心" if item.end_reason == "center" else "落水"
	elif item.game_id == "digits":
		tally.text = "无人猜中" if item.end_reason == "timeout" else ("同轮猜中" if item.winner == null else "猜中")
	elif item.scores != null and item.ranked:
		var points := "%d 比 %d" % [int(item.scores[own]), int(item.scores[1-own])]
		tally.text = "剩余 %s 步" % points if item.game_id == "maze" else points
	row.add_child(tally)
	var result := Label.new()
	result.custom_minimum_size.x = 82
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if not item.ranked:
		result.text = "不计分"
	elif item.winner == null:
		result.text = "平局"
	elif int(item.winner) == own:
		result.text = "我 +1"
		result.add_theme_color_override("font_color", Color("#ffcf7e"))
	else:
		result.text = "好友 +1"
	row.add_child(result)
	%History.add_child(row)


func sync(state: Dictionary, online: bool, busy: bool) -> void:
	var own := int(state.seat)
	var ready: Array = state.ready.map(func(i): return int(i))
	var series: Variant = state.get("series")
	var action := "再来一局"
	if series != null:
		action = "再来一轮" if series.done else "准备下一局"
	%Action.disabled = not online or own in ready or busy
	%Action.text = "已确认" if own in ready else action
	%ReadyStatus.text = "好友已确认" if 1 - own in ready else "双方确认后继续"
	if not online:
		%ReadyStatus.text = "等待好友重新连接"
	elif own in ready:
		%ReadyStatus.text = "等待好友确认"
