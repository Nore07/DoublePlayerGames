extends RefCounted
# Each seat only receives the parts of the round visible to that player.
const Catalog := preload("res://arcade/catalog.gd")
const Game := preload("res://lan/game.gd")
const Rules := preload("res://lan/rules.gd")

var players := []
var party := false
var custom := false
var pool := []
var lineup := []
var index := 0
var scores := [0, 0]
var history := []
var ready := []
var last_seq := [0, 0]
var round_id := 1
var version := 1
var started := false
var countdown := false
var remaining := 0
var fast := true
var game: Game


func _init(id: String, choices: Array, owner: Dictionary, mode := "fast") -> void:
	players = [owner.duplicate()]
	party = id == "party"
	fast = party or mode == "fast"
	custom = not choices.is_empty()
	pool = choices.duplicate() if custom else Catalog.FAST.duplicate()
	lineup = pick_five(pool) if party else [id]
	_new_game()


static func pick_five(candidates: Array) -> Array:
	var result := []
	while result.size() < 5:
		var bag := candidates.duplicate()
		bag.shuffle()
		if not result.is_empty() and bag[0] == result.back():
			bag.reverse()
		result.append_array(bag)
	return result.slice(0,5)


func _new_game() -> void:
	game = Rules.make(current(), fast)
	game.start(current(), (round_id-1)%2)
	last_seq = [0, 0]


func join(profile: Dictionary) -> void:
	if players.size() == 1:
		players.append(profile.duplicate())
		version += 1


func current() -> String:
	return lineup[index]


func stamp() -> String:
	return "%d/%d/%d" % [round_id, game.step, int(game.finished)]


func _begin() -> void:
	if started:
		if index+1 == lineup.size():
			index = 0
			scores = [0,0]
			history.clear()
			if party:
				lineup = pick_five(pool)
		else:
			index += 1
		round_id += 1
		_new_game()
	ready.clear()
	started = true
	countdown = current() != "gomoku"
	remaining = 3000 if countdown else 0


func _publish() -> void:
	version += 1
	if not party or not game.finished or history.size() > index:
		return
	if game.winner != null:
		scores[game.winner] += 1
	var result: Variant = null if current() == "gomoku" else game.scores.duplicate()
	if current() == "maze":
		result = game.details(0).left
	history.append({"game_id":current(), "winner":game.winner, "scores":result,
		"ranked":current() not in Catalog.SHARED, "end_reason":game.end_reason})


func act(seat: int, data: Dictionary, lag := 0) -> bool:
	if players.size() != 2 or seat not in [0, 1] or data.get("round_id") != round_id or not data.get("type") is String:
		return false
	if not started or game.finished:
		if data.type != "ready" or seat in ready:
			return false
		ready.append(seat)
		if ready.size() == 2:
			_begin()
	elif countdown:
		return false
	elif current() == "gomoku" and data.get("version") != version:
		return false
	elif data.type == "resign":
		game.finish("resignation")
		if current() not in Catalog.SHARED:
			game.winner = 1 - seat
		if current() == "gomoku":
			game.offer = null
	elif current() == "gomoku":
		if not game.act(seat, data, game.elapsed):
			return false
	else:
		if data.type != "play" or not Game.valid(data.get("seq"), last_seq[seat]+1, 2147483647) or data.get("step") != game.step:
			return false
		var elapsed := game.elapsed
		if current() == "rhythm" or (current() == "light" and game.phase == "go"):
			elapsed = maxi(0, elapsed - lag*2)
		if not game.act(seat, data, elapsed):
			return false
		last_seq[seat] = data.seq
	_publish()
	return true


func tick(delta: int) -> bool:
	if not started or game.finished:
		return false
	if countdown:
		remaining = maxi(0, remaining-delta)
		if remaining:
			return false
		countdown = false
	elif not game.tick(delta):
		return false
	_publish()
	return true


func _series() -> Variant:
	if not party:
		return null
	var done := game.finished and index == 4
	return {"index":index+1, "custom":custom, "total":5, "scores":scores, "done":done, "history":history,
		"winner":int(scores[1]>scores[0]) if done and scores[0]!=scores[1] else null,
		"next_game":lineup[index+1] if game.finished and not done else null}


func view(seat: int, lag := 0) -> Dictionary:
	var left := remaining if countdown else maxi(0, game.duration-game.elapsed)
	var packet := {"type":"state", "code":"LAN", "seat":seat, "version":version, "game_id":current(),
		"players":players.map(func(p): return p.name), "avatars":players.map(func(p): return Rules.FACES[p.icon]),
		"online":range(players.size()), "ready":ready, "series":_series(), "started":started,
		"round_id":round_id, "catalog":5, "last_seq":last_seq[seat], "countdown":countdown,
		"winner":game.winner, "finished":game.finished, "end_reason":game.end_reason, "abandoned":false,
		"turn_remaining_ms":left if started and not game.finished else 0}
	if current() == "gomoku":
		packet.merge(game.details(seat))
	else:
		packet.mini = game.view(seat) if started and not countdown else null
		if current() in ["light", "rhythm"]:
			packet.latency_ms = lag*2
			if current() == "light" and game.phase == "wait" and packet.mini:
				packet.mini.duration_ms = 0
				packet.turn_remaining_ms = 0
	return packet.duplicate(true)
