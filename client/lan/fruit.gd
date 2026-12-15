extends "res://lan/game.gd"

var lines := []
var pairs := []
var neighbors := []
var boards := []
var drops := [RandomNumberGenerator.new(),RandomNumberGenerator.new()]
var ice := [[],[]]
var revisions := [0,0]
var effects := [{},{}]


func setup() -> void:
	for i in 6:
		lines.append(range(i*6,i*6+6))
	for i in 6:
		lines.append(range(i,36,6))
	for i in 36:
		neighbors.append([])
	for line in lines:
		for j in 5:
			var a: int = line[j]
			var b: int = line[j+1]
			pairs.append([a,b])
			neighbors[a].append(b)
			neighbors[b].append(a)
	drops[0].seed = randi()
	var board := _fresh(drops[0])
	drops[1].state = drops[0].state
	boards = [board,board.duplicate()]
	stage("play",60000)


func _runs(board: Array) -> Array:
	var runs := []
	for line in lines:
		var begin := 0
		for i in range(1,7):
			if i==6 or board[line[i]]!=board[line[begin]]:
				if i-begin>=3:
					runs.append(line.slice(begin,i))
				begin = i
	return runs


func _swap(board: Array, a: int, b: int) -> Array:
	var copy := board.duplicate()
	copy[a] = board[b]
	copy[b] = board[a]
	return copy


func _moves(board: Array, frozen: Array) -> Array:
	var result := []
	for pair in pairs:
		var a: int = pair[0]
		var b: int = pair[1]
		if a not in frozen and b not in frozen and board[a]!=board[b] and not _runs(_swap(board,a,b)).is_empty():
			result.append(pair)
	return result


func _fresh(rng: RandomNumberGenerator) -> Array:
	var board := []
	while true:
		board = []
		for i in 36:
			var choices := range(5)
			if i%6>=2 and board[-1]==board[-2]:
				choices.erase(board[-1])
			if i>=12 and board[-6]==board[-12]:
				choices.erase(board[-6])
			board.append(choices[rng.randi_range(0,choices.size()-1)])
		if not _moves(board,[]).is_empty():
			break
	return board


func _freeze(seat: int, count: int, bonus: bool) -> void:
	if not count and not bonus:
		return
	var frozen: Array = ice[seat]
	var safe: Array = _moves(boards[seat],frozen).pick_random()
	var choices := range(36).filter(func(i):return i not in frozen and i not in safe)
	if bonus and not choices.is_empty():
		var row: int = choices.pick_random()/6
		frozen.append_array(sample(choices.filter(func(i):return i/6==row),3))
		choices = choices.filter(func(i):return i not in frozen)
	frozen.append_array(sample(choices,count))
	frozen.sort()


func _collapse(seat: int, removed: Array) -> void:
	var board: Array = boards[seat]
	for column in lines.slice(6):
		var kept := []
		for cell in column:
			if cell not in removed:
				kept.append(board[cell])
		var count := 6-kept.size()
		for i in 6:
			board[column[i]] = drops[seat].randi_range(0,4) if i<count else kept[i-count]


func act(seat: int, d: Dictionary, _time: int) -> bool:
	if d.get("revision")!=revisions[seat] or not valid(d.get("a"),0,35) or not valid(d.get("b"),0,35):
		return false
	var frozen: Array = ice[seat]
	if d.b not in neighbors[d.a] or d.a in frozen or d.b in frozen:
		return false
	var board := _swap(boards[seat],d.a,d.b)
	var runs := _runs(board)
	if runs.is_empty():
		return false
	boards[seat] = board
	var points := 0
	var attack := 0
	var chain := 0
	var pops := []
	while not runs.is_empty() and chain<32:
		chain += 1
		var removed := []
		for line in runs:
			attack += 3 if line.size()>=5 else int(line.size()==4)
			for i in line:
				if i not in removed:
					removed.append(i)
					frozen.erase(i)
					for n in neighbors[i]:
						frozen.erase(n)
		if chain==1:
			pops = removed.duplicate()
			pops.sort()
		points += removed.size()
		_collapse(seat,removed)
		runs = _runs(board)
	var reshuffled := false
	if not runs.is_empty() or _moves(board,frozen).is_empty():
		frozen.clear()
		if not runs.is_empty() or _moves(board,[]).is_empty():
			boards[seat] = _fresh(drops[seat])
			reshuffled = true
	_freeze(1-seat,attack,chain>=3)
	revisions[seat] += 1
	scores[seat] += points
	effects[seat] = {"pops":pops,"points":points,"chain":chain,"reshuffled":reshuffled}
	return true


func details(seat: int) -> Dictionary:
	return {"board":boards[seat],"opponent":boards[1-seat],"ice":ice[seat],"opponent_ice":ice[1-seat],
		"revision":revisions[seat],"effect":effects[seat]}
