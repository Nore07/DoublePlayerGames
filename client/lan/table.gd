extends RefCounted

const Game := preload("res://lan/game.gd")


class Digits extends Game:
	var secrets := [null,null]
	var history := [[],[]]
	var answers := [null,null]
	var number := 0


	func setup() -> void:
		answers = [null,null]
		stage("guess" if number else "secret",20000)


	func act(seat: int, d: Dictionary, _time: int) -> bool:
		if answers[seat] != null or not d.get("digits") is String or d.digits.length()!=4:
			return false
		for digit in d.digits:
			if digit not in "0123456789":
				return false
		answers[seat] = d.digits
		if null not in answers:
			expire()
		return true


	func expire() -> void:
		if phase == "secret":
			for i in 2:
				secrets[i] = answers[i] if answers[i] != null else "%04d" % randi_range(0,9999)
		else:
			for i in 2:
				var hits := 0
				if answers[i] != null:
					for j in 4:
						hits += int(answers[i][j] == secrets[1-i][j])
				history[i].append([answers[i],hits])
				scores[i] = int(hits == 4)
			if 1 in scores or number == 12:
				finish("complete" if 1 in scores else "timeout")
				return
		number += 1
		setup()


	func details(seat: int) -> Dictionary:
		return {"secret":secrets[seat],"mine":answers[seat],"locked":answers.map(func(a):return a!=null),
			"number":number,"total":12,"history":history[seat]}


class Memory extends Game:
	var deck := sample(range(8)+range(8),16)
	var turn := 0
	var owners := filled(16,-1)
	var flips := []
	var left := 60000


	func setup() -> void:
		turn = first
		_new_turn()


	func _new_turn() -> void:
		flips.clear()
		stage("play",mini(6000,left))


	func act(seat: int, d: Dictionary, time: int) -> bool:
		if phase != "play" or turn != seat or not valid(d.get("index"),0,15) or owners[d.index] >= 0 or d.index in flips:
			return false
		flips.append(d.index)
		if flips.size() < 2:
			return true
		left -= time
		if deck[flips[0]] != deck[flips[1]]:
			stage("reveal",mini(left,1050))
			return true
		scores[seat] += 1
		for i in flips:
			owners[i] = seat
		if -1 not in owners:
			finish()
		else:
			_new_turn()
		return true


	func expire() -> void:
		left -= duration
		if left <= 0:
			finish("timeout")
		else:
			turn = 1-turn
			_new_turn()


	func details(_seat: int) -> Dictionary:
		var faces := range(16).map(func(i):return deck[i] if owners[i]>=0 or i in flips else -1)
		return {"turn":turn, "faces":faces, "owners":owners, "left_ms":left}


class Duel extends Game:
	var kicker := 0
	var answers := []
	var number := 0
	var hands := [range(1,8),range(1,8)]
	var history := []
	var deck := sample(range(1,8),7)


	func setup() -> void:
		kicker = (first+number)%2
		number += 1
		answers = [null,null]
		stage("play",5000 if key=="penalty" else 6000)


	func act(seat: int, d: Dictionary, _time: int) -> bool:
		if phase != "play" or answers[seat] != null:
			return false
		if key == "penalty":
			if not valid(d.get("lane"),0,2):
				return false
			answers[seat] = d.lane
		else:
			if not valid(d.get("bid"),1,7) or d.bid not in hands[seat]:
				return false
			answers[seat] = d.bid
		if null not in answers:
			expire()
		return true


	func expire() -> void:
		if phase == "reveal":
			if number == (6 if key=="penalty" else 7):
				finish()
			else:
				setup()
			return
		if key == "penalty":
			if answers[kicker]!=null and answers[kicker]!=answers[1-kicker]:
				scores[kicker] += 1
		else:
			for i in 2:
				if answers[i] == null:
					answers[i] = hands[i][0]
				hands[i].erase(answers[i])
			var prize: int = deck[number-1]
			if answers[0] != answers[1]:
				scores[int(answers[1] > answers[0])] += prize
			history.append([prize,answers[0],answers[1]])
		stage("reveal",1500)


	func details(seat: int) -> Dictionary:
		var info := {"number":number, "mine":answers[seat], "locked":answers.map(func(a):return a!=null)}
		if key == "penalty":
			info.merge({"kicker":kicker,"total":6})
		else:
			info.merge({"value":deck[number-1],"hands":hands,"history":history,"total":7})
		if phase == "reveal":
			info.answers = answers
		return info
