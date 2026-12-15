extends "res://lan/game.gd"

const Data := preload("res://lan/content.gd")
const Wire := preload("res://lan/wire.gd")
var deck := []
var number := 0
var locked := []
var answers := []
var guesses := []
var confirmed := []
var lines := []
var artist := 0
var words := []
var answer := ""
var guess: Variant


func setup() -> void:
	match key:
		"quiz": deck = sample(Data.QUIZ,5)
		"chat": deck = sample(Data.CHAT,5)
		"draw": deck = sample(Data.WORDS,4)
	_next()


func _next() -> void:
	if number == deck.size():
		finish()
		return
	number += 1
	locked = [false,false]
	answers = [null,null]
	guesses = [null,null]
	confirmed = [false,false]
	if key == "draw":
		words = sample(Array(deck[number-1].split(" ",false)),6)
		answer = words.pick_random()
		artist = (first+number-1)%2
		lines = []
		guess = null
		stage("play",40000)
	else:
		stage("play",15000 if key == "quiz" else 0)


func _reveal() -> void:
	match key:
		"quiz":
			for seat in 2:
				if guesses[seat] != null and guesses[seat] == answers[1-seat]:
					scores[seat] += 1
			stage("reveal",3800)
		"chat":
			stage("reveal",0)
		"draw":
			if guess == answer:
				scores[0] += 1
				scores[1] += 1
			stage("reveal",2800)


func expire() -> void:
	if phase == "play":
		_reveal()
	else:
		_next()


func act(seat: int, d: Dictionary, _time: int) -> bool:
	if phase == "reveal":
		if key != "chat" or d.get("op") != "next" or confirmed[seat]:
			return false
		confirmed[seat] = true
		if false not in confirmed:
			_next()
		return true
	if key == "draw":
		return _draw_action(seat,d)
	if locked[seat]:
		return false
	if key == "quiz":
		if not valid(d.get("answer"),0,1) or not valid(d.get("guess"),0,1):
			return false
		answers[seat] = d.answer
		guesses[seat] = d.guess
	elif d.get("op") != "skip":
		if not Wire.valid_text(d.get("text"),80):
			return false
		answers[seat] = d.text.strip_edges()
	locked[seat] = true
	if false not in locked:
		_reveal()
	return true


func _draw_action(seat: int, d: Dictionary) -> bool:
	if seat != artist:
		if d.get("op") != "guess" or not valid(d.get("index"),0,5):
			return false
		guess = words[d.index]
		_reveal()
	elif d.get("op") == "clear":
		lines.clear()
	elif d.get("op") == "ink" and d.get("points") is Array and lines.size() < 400:
		var line: Array = [d.get("color")]+d.points
		if not Wire.valid_line(line):
			return false
		lines.append(line)
	else:
		return false
	return true


func details(seat: int) -> Dictionary:
	var info := {"number":number, "total":deck.size()}
	if key == "draw":
		info.merge({"artist":artist, "lines":lines})
		if artist == seat or phase == "reveal":
			info.answer = answer
		if artist != seat:
			info.words = words
		if phase == "reveal":
			info.guess = guess
		return info
	info.locked = locked
	if key == "chat":
		info.merge({"prompt":deck[number-1], "confirmed":confirmed, "mine":answers[seat]})
	else:
		info.merge({"prompt":deck[number-1][0], "choices":deck[number-1].slice(1)})
		if phase == "reveal":
			info.guesses = guesses
		elif locked[seat]:
			info.mine = [answers[seat],guesses[seat]]
	if phase == "reveal":
		info.answers = answers
	return info
