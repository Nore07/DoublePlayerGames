extends SceneTree
# Run in a fresh headless process. A failed assertion must never count as a passing run.
const Room = preload("res://lan/room.gd")
const Catalog = preload("res://arcade/catalog.gd")
const Wire = preload("res://lan/wire.gd")
const ONE := {"name":"栗子猫", "icon":0}
const TWO := {"name":"栗子猫", "icon":1}


func _initialize() -> void:
	seed(1769)
	var subset := OS.get_cmdline_user_args()
	var keys = Catalog.GAMES.keys() if subset.is_empty() else Array(subset)
	for key in keys:
		_check_game(key)
	if "locks" in keys:
		_party()
	if "fruit" in keys and "blocks" in keys:
		_duels()
	_gomoku()
	_hidden()
	_broken_views()
	print("PASS: LAN ", keys.size(), " games, timeout, replay, party, offers and private views")
	quit()


func _create(key, pool := []):
	var room = Room.new(key, pool, ONE, "fast")
	assert(not room.act(0, {"type":"ready","round_id":1}))
	room.join(TWO)
	return room


func _begin(room) -> void:
	var ready := {"type":"ready", "round_id":room.round_id}
	assert(room.act(0, ready))
	assert(not room.act(0, ready))
	assert(room.act(1, ready))
	if room.current() != "gomoku":
		assert(room.countdown and not room.tick(2999))
		assert(room.tick(1) and not room.countdown)


func _check_game(key) -> void:
	var room = _create(key)
	_begin(room)
	var first: Dictionary = room.view(1)
	assert(first.players == [ONE.name,TWO.name] and first.avatars == ["tabby","bunny"])
	assert(first.game_id == key and first.started and not first.finished)
	assert(Wire.valid_state(Wire.decode(Wire.encode(first),Wire.MAX_STATE)), key)
	var invalid := first.duplicate(true)
	if key != "gomoku":
		var detail_keys: Array = invalid.mini.keys()
		for field in ["phase","scores","step","duration_ms"]:
			detail_keys.erase(field)
		for field in detail_keys:
			invalid.mini.erase(field)
		assert(not Wire.valid_state(invalid), "missing fields for " + key)
	assert(not room.act(0, {"type":"resign","round_id":0}))
	if key != "gomoku":
		assert(not room.act(1, {"type":"play","round_id":1,"step":first.mini.step,"seq":0}))
		assert(not room.act(0, {"type":"play","round_id":1,"step":-2,"seq":1}))
	if key == "chat":
		assert(room.act(0, {"type":"resign","round_id":1}))
	else:
		for _i in 350:
			if room.game.finished:
				break
			assert(room.tick(90000), key)
			assert(Wire.valid_state(Wire.decode(Wire.encode(room.view(1)),Wire.MAX_STATE)), key)
	assert(room.game.finished, key)
	var end: Dictionary = room.view(1)
	assert(end.finished and (end.winner == null or key not in Catalog.SHARED))
	assert(not room.act(1, {"type":"resign","round_id":1}))
	_begin(room)
	assert(room.round_id == 2 and not room.game.finished and room.view(1).last_seq == 0)
	assert(not room.act(0, {"type":"resign","round_id":1}))


func _party() -> void:
	var room = _create("party", ["locks","maze"])
	for i in 5:
		_begin(room)
		var info: Dictionary = room.view(0)
		assert(info.series.total == 5 and info.series.index == i+1)
		assert(info.series.history.size() == i)
		if i:
			assert(info.series.history[-1].game_id != info.game_id)
		assert(room.act(0, {"type":"resign","round_id":i+1}))
	assert(room.view(0).series.done and room.view(0).series.winner == 1)
	_begin(room)
	assert(room.view(0).series.history.is_empty() and room.view(0).series.scores == [0,0])


func _gomoku() -> void:
	var room = _create("gomoku")
	_begin(room)
	var v: int = room.version
	var move := {"type":"move","row":4,"col":2,"version":v,"round_id":1}
	assert(not room.act(1,move) and room.act(0,move) and not room.act(0,move))
	for kind in ["undo","draw"]:
		assert(room.act(0,{"type":"offer","offer":kind,"round_id":1,"version":room.version}))
		assert(room.act(1,{"type":"answer","accept":true,"round_id":1,"version":room.version}))
		assert(room.view(0).board[4][2] == 0)
	assert(room.game.finished and room.view(1).end_reason == "agreement")
	_begin(room)
	assert(room.view(0).turn == 1)
	for i in 4:
		assert(room.tick(5000))
	assert(room.game.finished and room.view(0).winner == 0)


func _duels() -> void:
	var room = _create("blocks")
	_begin(room)
	var g = room.game
	assert(g.kinds[0]==g.kinds[1])
	for i in 2:
		assert(g.boards[i].size()==200)
		g.forms[i] = g.FORMS[1]
		g.kinds[i] = 1
		g.origins[i] = Vector2i(0,0)
	for x in range(4,10):
		g.boards[0][190+x] = 1
	assert(g.act(0,{"op":"drop","revision":0},0))
	assert(g.raised == [0,1] and g.sent == [1,0] and g.scores==[1,0])
	assert(not g.act(0,{"op":"drop","revision":0},0))
	for x in range(4,10):
		g.boards[1][180+x] = 1
	assert(g.act(1,{"op":"drop","revision":0},0))
	assert(g.raised==[0,0] and g.cancelled==[0,1] and g.sent[1]==0 and g.kinds[0]==g.kinds[1])
	assert(g.boards[1].count(0)==200)
	room = _create("fruit")
	_begin(room)
	g = room.game
	assert(g.boards[0]==g.boards[1])
	var pair: Array = g._moves(g.boards[0],[])[0]
	var swap := {"a":pair[0],"b":pair[1],"revision":0}
	assert(g.act(0,swap,0) and not g.act(0,swap,0))
	g.ice[1].clear()
	assert(g.act(1,swap,0) and g.boards[0]==g.boards[1])
	for i in 30:
		var s := i%2
		g._freeze(s,5,true)
		var choices: Array = g._moves(g.boards[s],g.ice[s])
		assert(not choices.is_empty())
		assert(g.act(s,{"a":choices[0][0],"b":choices[0][1],"revision":g.revisions[s]},0))
	room = _create("maze")
	_begin(room)
	assert(room.game.distance.min() >= 0 and room.game.distance[0] >= 34 and room.game.distance[0] <= 52)
	assert(room.game.links[0].size() == 2 and room.game.links[168].size() == 2)


func _hidden() -> void:
	var room = _create("draw")
	_begin(room)
	assert(room.view(0).mini.has("answer") and not room.view(1).mini.has("answer"))
	room = _create("quiz")
	_begin(room)
	var action := {"type":"play","seq":1,"round_id":1,"step":room.view(0).mini.step,"answer":1,"guess":0}
	assert(room.act(0,action) and not room.act(0,action))
	assert(room.view(0).mini.mine == [1,0])
	assert(not room.view(1).mini.has("mine") and not room.view(1).mini.has("answers"))


func _broken_views() -> void:
	for key in ["bomb", "cake", "snake", "digits", "memory", "locks", "draw", "jump", "rhythm"]:
		var room = _create(key)
		_begin(room)
		var s: Dictionary = room.view(1)
		s.mini.phase = "unknown"
		assert(not Wire.valid_state(s), "invalid phase for "+key)
	var bomb = _create("bomb")
	_begin(bomb)
	var s: Dictionary = bomb.view(1)
	s.finished = true
	s.winner = 0
	s.end_reason = "hit"
	assert(not Wire.valid_state(s),"result must contain the revealed number")
	s.mini.secret = 10
	assert(Wire.valid_state(s))
	var cake = _create("cake")
	_begin(cake)
	s = cake.view(1)
	s.mini.phase = "taste"
	assert(not Wire.valid_state(s),"no bite to display")
	var snake = _create("snake")
	_begin(snake)
	s = snake.view(1)
	s.finished = true
	s.end_reason = "collision"
	s.winner = 0
	assert(not Wire.valid_state(s),"missing collision cause")
	var maze = _create("maze")
	_begin(maze)
	s = maze.view(1)
	s.mini.links[0]=[1,58]
	assert(not Wire.valid_state(s),"invalid non-adjacent maze move")
	var quiz = _create("quiz")
	_begin(quiz)
	s = quiz.view(1)
	s.mini.locked[1]=true
	assert(not Wire.valid_state(s),"missing local sealed choice")
