extends RefCounted

const Game := preload("res://lan/game.gd")


class Bomb extends Game:
	var low := 1
	var high := 99
	var secret := randi_range(1,99)
	var turn := 0
	var history := []


	func setup() -> void:
		turn = first
		stage("play",7000)


	func act(seat: int, d: Dictionary, _time: int) -> bool:
		if turn != seat or not valid(d.get("number"),low,high):
			return false
		_guess(d.number,false)
		return true


	func expire() -> void:
		_guess(randi_range(low,high),true)


	func _guess(n: int, automatic: bool) -> void:
		history.append([turn,n,automatic])
		if n == secret:
			scores[1-turn] = 1
			finish("hit")
			return
		if n < secret:
			low = n+1
		else:
			high = n-1
		turn = 1-turn
		stage("play",7000)


	func details(_seat: int) -> Dictionary:
		var info := {"turn":turn, "low":low, "high":high, "history":history.slice(-5), "number":history.size()}
		if end_reason == "hit":
			info.secret = secret
		return info


class Dots extends Game:
	var turn := 0
	var edges := filled(24,-1)
	var owners := filled(9,-1)
	var last := -1
	var gained := []


	func setup() -> void:
		turn = first
		stage("play",7000)


	func act(seat: int, d: Dictionary, _time: int) -> bool:
		if seat != turn or not valid(d.get("edge"),0,23) or edges[d.edge] != -1:
			return false
		_join(d.edge)
		return true


	func expire() -> void:
		_join(range(24).filter(func(i): return edges[i] < 0).pick_random())


	func _join(edge: int) -> void:
		last = edge
		edges[edge] = turn
		gained.clear()
		for i in 9:
			var side := 12 + 4*(i/3) + i%3
			if owners[i] == -1 and [i,i+3,side,side+1].all(func(e): return edges[e] >= 0):
				gained.append(i)
				owners[i] = turn
				scores[turn] += 1
		if -1 not in edges:
			finish()
			return
		if gained.is_empty():
			turn = 1-turn
		stage("play",7000)


	func details(_seat: int) -> Dictionary:
		return {"turn":turn,"edges":edges,"owners":owners,"last":last,"gained":gained}


class Cake extends Game:
	var secrets := [null,null]
	var eaten := [[],[]]
	var hit := [false,false]
	var turn := 0


	func setup() -> void:
		turn = first
		stage("hide",8000)


	func act(seat: int, d: Dictionary, _time: int) -> bool:
		if not valid(d.get("index"),0,8):
			return false
		if phase == "hide" and secrets[seat] == null:
			secrets[seat] = d.index
			if null not in secrets:
				stage("pick",7000)
		elif phase == "pick" and seat == turn and d.index not in eaten[seat]:
			_bite(d.index)
		else:
			return false
		return true


	func _bite(i: int) -> void:
		eaten[turn].append(i)
		hit[turn] = i == secrets[1-turn]
		if not hit[turn]:
			scores[turn] += 1
		stage("taste",1450)


	func expire() -> void:
		if phase == "hide":
			for i in 2:
				if secrets[i] == null:
					secrets[i] = randi_range(0,8)
		elif phase == "pick":
			_bite(range(9).filter(func(i): return i not in eaten[turn]).pick_random())
			return
		else:
			if turn != first and true in hit:
				finish("wasabi")
				return
			turn = 1-turn
		stage("pick",7000)


	func details(seat: int) -> Dictionary:
		var info := {"count":9,"mine":secrets[seat],"locked":secrets.map(func(n):return n != null),
			"turn":turn,"eaten":eaten,"hit":hit}
		if end_reason == "wasabi":
			info.secrets = secrets
		return info


class Dive extends Game:
	const RISKS := [15,30,45,60]
	const REWARDS := [3,4,6,9]
	var number := 0
	var depth := 0
	var bag := []
	var rolls := []
	var choices := []
	var banked := []
	var danger := false


	func setup() -> void:
		number += 1
		depth = 0
		bag = [2,2]
		rolls = RISKS.map(func(_risk):return randi_range(0,99))
		_ask()


	func _ask() -> void:
		choices = [null,null]
		stage("play",5000)


	func act(seat: int, d: Dictionary, _time: int) -> bool:
		if phase != "play" or bag[seat] == 0 or choices[seat] != null or d.get("choice") not in ["go","bank"]:
			return false
		choices[seat] = d.choice
		if not bag[1-seat] or choices[1-seat] != null:
			_reveal()
		return true


	func _reveal() -> void:
		danger = rolls[depth] < RISKS[depth]
		banked = [0,0]
		for i in 2:
			if not bag[i]:
				continue
			if choices[i] == null:
				choices[i] = "bank"
			if choices[i] == "go":
				if danger:
					bag[i] = 0
					continue
				bag[i] += REWARDS[depth]
				if depth < 3:
					continue
			banked[i] = bag[i]
			scores[i] += bag[i]
			bag[i] = 0
		stage("reveal",1400)


	func expire() -> void:
		if phase == "play":
			_reveal()
		elif bag != [0,0]:
			depth += 1
			_ask()
		elif number < 3:
			setup()
		else:
			finish()


	func details(seat: int) -> Dictionary:
		var info := {"number":number,"depth":depth,"risk":RISKS[depth],"reward":REWARDS[depth],"bag":bag,
			"mine":choices[seat],"locked":[choices[0]!=null or not bag[0],choices[1]!=null or not bag[1]]}
		if phase == "reveal":
			info.merge({"choices":choices,"danger":danger,"banked":banked})
		return info
