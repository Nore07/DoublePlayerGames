extends "res://lan/game.gd"

const DENS := [59,3]
const TRAPS := [[58,60,52],[2,4,10]]
const RIVER := [22,23,25,26,29,30,32,33,36,37,39,40]
const HOME := {0:7,6:6,8:4,12:2,14:1,16:5,18:3,20:8}
var board := filled(63,0)
var ply := 0
var turn := 0
var last := []
var visits := {}


func setup() -> void:
	for pos in HOME:
		board[pos] = -HOME[pos]
		board[62-pos] = HOME[pos]
	turn = first
	visits[str(turn,board)] = 1
	stage("play",20000)


func _capture(src: int, dest: int) -> bool:
	if (src in RIVER) != (dest in RIVER):
		return false
	var attack := absi(board[src])
	var target := absi(board[dest])
	if dest in TRAPS[turn] or (attack==1 and target==8):
		return true
	return attack>=target and not (attack==8 and target==1)


func _moves() -> Array:
	var result := []
	var own := 1 if turn==0 else -1
	for src in board.size():
		var animal: int = board[src]*own
		if animal<=0:
			continue
		for offset: int in [-7,-1,1,7]:
			var dest := src+offset
			if dest<0 or dest>=63 or absi(dest%7-src%7)>1:
				continue
			if animal in [6,7]:
				while dest in RIVER and not board[dest]:
					dest += offset
			if dest==DENS[turn] or own*board[dest]>0 or (dest in RIVER and animal!=1):
				continue
			if not board[dest] or _capture(src,dest):
				result.append([src,dest])
	return result


func act(seat: int, d: Dictionary, _time: int) -> bool:
	if seat!=turn or not valid(d.get("src"),0,62) or not valid(d.get("dest"),0,62) or [d.src,d.dest] not in _moves():
		return false
	if board[d.dest]:
		scores[seat] += 1
	board[d.dest] = board[d.src]
	board[d.src] = 0
	last = [d.src,d.dest]
	ply += 1
	if d.dest == DENS[1-seat]:
		finish("den")
		winner = seat
		return true
	turn = 1-turn
	if _moves().is_empty():
		var remains := board.any(func(x):return x!=0 and (x<0)==bool(turn))
		finish("blocked" if remains else "eliminated")
		winner = seat
		return true
	var position := str(turn,board)
	visits[position] = visits.get(position,0)+1
	if visits[position]>=3 or ply>=100:
		finish("repetition" if visits[position]>=3 else "limit")
		winner = null
	else:
		stage("play",20000)
	return true


func expire() -> void:
	finish("timeout")
	winner = 1-turn


func details(_seat: int) -> Dictionary:
	return {"turn":turn,"ply":ply,"board":board,"moves":[] if finished else _moves(),"last":last}
