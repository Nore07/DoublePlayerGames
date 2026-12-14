extends RefCounted

const Catalog := preload("res://arcade/catalog.gd")
const Schedule := preload("res://arcade/schedule.gd")
const Round := preload("res://lan/round.gd")
const Board := preload("res://lan/gomoku.gd")
const Races := preload("res://lan/races.gd")
const Timing := preload("res://lan/timing.gd")
const Ice := preload("res://lan/ice.gd")
const Social := preload("res://lan/social.gd")
# 简单手势不带 op。多阶段玩法只接收自己声明的命令。
const COMMANDS := {
	"gomoku":["","place"], "maze":[""], "puzzle":[""], "odd":[""], "kitchen":[""],
	"rhythm":[""], "jump":["hold","release"], "light":["tap"], "ice":[""],
	"draw":["ink","clear","guess"], "quiz":["","next"], "chat":["","skip","next"]
}

var players: Array
var pool: Array
var games: Array
var party: bool
var phase := "waiting"
var ready := [false, false]
var history := []
var total := [0, 0]
var starter := 0
var number := 0
var remaining := 0
var round_game: Round


func _init(id: String, choices: Array, owner: Dictionary) -> void:
	players = [owner, null]
	party = id == "party"
	pool = choices.duplicate() if choices.size() >= 2 else Catalog.FAST.duplicate()
	games = Schedule.draw_games(pool) if party else [id]


func join(friend: Dictionary) -> void:
	if phase == "waiting" and players[1] == null:
		players[1] = friend


func current() -> String:
	return games[history.size() - (1 if phase == "result" else 0)]


func stamp() -> String:
	# 阶段、局号和题号一起校验，避免上一局迟到的准备或输入影响下一局。
	return "%s/%d/%d" % [phase, number, round_game.step if round_game else 0]


func act(seat: int, action: Dictionary, expected: String, lag := 0) -> bool:
	if seat not in [0,1] or players[1] == null or expected != stamp():
		return false
	var op: Variant = action.get("op", "")
	if not op is String:
		return false
	if phase in ["waiting","result"]:
		if op != "ready" or ready[seat]:
			return false
		ready[seat] = true
		if ready[0] and ready[1]:
			_start()
		return true
	if phase != "play":
		return false
	if op == "resign":
		if current() in ["chat","draw"]:
			round_game.finish(Round.COOP, "本局提前结束")
		else:
			round_game.finish(1-seat, "对局认输")
	elif op not in COMMANDS[current()] or not round_game.play(seat, action, clampi(lag,0,120)):
		return false
	_settle()
	return true


func _start() -> void:
	if history.size() == games.size():
		history.clear()
		total = [0,0]
		if party:
			games = Schedule.draw_games(pool)
	starter = number % 2
	number += 1
	ready = [false,false]
	phase = "countdown"
	remaining = 3000
	match current():
		"gomoku": round_game = Board.new()
		"maze","puzzle","odd","kitchen": round_game = Races.new()
		"rhythm","jump","light": round_game = Timing.new()
		"ice": round_game = Ice.new()
		"quiz","chat","draw": round_game = Social.new()
	round_game.start(current(), starter)


func tick(delta: int) -> bool:
	if delta <= 0:
		return false
	if phase == "countdown":
		remaining = maxi(0, remaining - delta)
		if remaining == 0:
			phase = "play"
			return true
	elif phase == "play" and round_game.tick(delta):
		_settle()
		return true
	return false


func _settle() -> void:
	if phase != "play" or round_game.result == Round.PLAYING:
		return
	var winner := round_game.result
	if winner in [0,1]:
		total[winner] += 1
	history.append({"game":current(), "winner":winner,
		"scores":round_game.scores.duplicate(), "summary":round_game.summary})
	phase = "result"


func view(seat: int) -> Dictionary:
	var data := {}
	if phase == "play" or phase == "result":
		data = round_game.view(seat)
		data.scores = round_game.scores
		data.step = round_game.step
		data.lan = true
	var limit := round_game.duration if round_game else 0
	if current() == "light" and data.get("phase") == "wait":
		limit = 0
	var state := {"seat":seat, "players":players, "party":party, "phase":phase,
		"game":current(), "stamp":stamp(), "number":number, "starter":starter,
		"index":history.size() + (0 if phase == "result" else 1), "history":history,
		"ready":ready, "total":total, "remaining":remaining,
		"ms":round_game.ms if round_game else 0, "duration":limit,
		"data":data}
	return state.duplicate(true)
