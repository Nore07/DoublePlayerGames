extends RefCounted

const Game := preload("res://lan/game.gd")


class Puzzle extends Game:
	var picture := randi_range(0,3)
	var tiles := []


	func setup() -> void:
		var indices := sample(range(9),9)
		var board := range(9)
		for i in 9:
			board[indices[i]] = indices[i-1]
		tiles = [board, board.duplicate()]
		stage("play",40000)


	func act(seat: int, d: Dictionary, _time: int) -> bool:
		if not valid(d.get("a"),0,8) or not valid(d.get("b"),0,8) or d.a == d.b:
			return false
		var board: Array = tiles[seat]
		var swap: int = board[d.a]
		board[d.a] = board[d.b]
		board[d.b] = swap
		scores[seat] = range(9).filter(func(i):return board[i] == i).size()
		if scores[seat] == 9:
			finish()
		return true


	func details(seat: int) -> Dictionary:
		return {"tiles":tiles[seat],"picture":picture}


class Odd extends Game:
	var boards := []
	var levels := [0,0]
	var missed := [[],[]]


	func setup() -> void:
		for sprite in sample(range(12),10):
			boards.append([randi_range(0,15),sprite,randi_range(0,2)])
		stage("play",25000)


	func act(seat: int, d: Dictionary, _time: int) -> bool:
		if not valid(d.get("index"),0,15) or levels[seat] >= 10 or d.index in missed[seat]:
			return false
		if d.index == boards[levels[seat]][0]:
			levels[seat] += 1
			scores[seat] += 2
			missed[seat].clear()
			if levels == [10,10]:
				finish()
		else:
			missed[seat].append(d.index)
			scores[seat] = maxi(0,scores[seat]-1)
		return true


	func details(seat: int) -> Dictionary:
		var board: Array = boards[mini(9,levels[seat])]
		return {"odd":board[0],"sprite":board[1],"variant":board[2],"level":levels[seat],"total":10,"missed":missed[seat]}


class Kitchen extends Game:
	var orders := []
	var served := [0,0]
	var progress := [0,0]
	var mistakes := [0,0]


	func setup() -> void:
		for i in 8:
			orders.append(sample(range(6),3+i/3))
		stage("play",35000)


	func act(seat: int, d: Dictionary, _time: int) -> bool:
		if not valid(d.get("index"),0,5):
			return false
		var order: Array = orders[served[seat]]
		if order[progress[seat]] == d.index:
			progress[seat] += 1
			scores[seat] += 1
			if progress[seat] == order.size():
				served[seat] += 1
				progress[seat] = 0
			if served[seat] == orders.size():
				finish()
		else:
			scores[seat] -= progress[seat]
			progress[seat] = 0
			mistakes[seat] += 1
		return true


	func details(seat: int) -> Dictionary:
		return {"order":orders[mini(7,served[seat])],"filled":progress[seat],"served":served,"total":8,"mistakes":mistakes[seat]}
