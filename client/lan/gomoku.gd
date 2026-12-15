extends "res://lan/game.gd"

var board := []
var moves := []
var turn := 0
var periods := [3, 3]
var offer: Variant
var response: Variant
var offer_left := 0
var fast := true


func setup() -> void:
	for y in 15:
		board.append(filled(15, 0))
	turn = first
	stage("play", 5000 if fast else 20000)


func tick(delta: int) -> bool:
	if offer == null:
		return super.tick(delta)
	offer_left -= delta
	if offer_left > 0:
		return false
	_answer(false)
	return true


func expire() -> void:
	if periods[turn]:
		periods[turn] -= 1
	else:
		finish("timeout")
		winner = 1 - turn


func _answer(yes: bool) -> void:
	response = {"kind":offer.kind, "seat":offer.seat, "accepted":yes}
	offer = null
	offer_left = 0
	if not yes:
		return
	if response.kind == "draw":
		finish("agreement")
		return
	var last: Array = moves.pop_back()
	board[last[1]][last[2]] = 0
	turn = last[0]
	elapsed = 0


func act(seat: int, d: Dictionary, _time: int) -> bool:
	if offer != null:
		if d.type != "answer" or seat == offer.seat or not d.get("accept") is bool:
			return false
		_answer(d.accept)
		return true
	if d.type == "offer" and d.get("offer") in ["undo", "draw"]:
		if d.offer == "undo" and (moves.is_empty() or moves[-1][0] != seat):
			return false
		offer = {"kind":d.offer, "seat":seat}
		response = null
		offer_left = 10000
		return true
	if d.type != "move" or seat != turn or not valid(d.get("row"), 0, 14) or not valid(d.get("col"), 0, 14):
		return false
	if board[d.row][d.col] != 0:
		return false
	moves.append([seat, d.row, d.col])
	var piece := 1 if seat == first else 2
	board[d.row][d.col] = piece
	response = null
	for axis: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i(1,1), Vector2i(-1,1)]:
		var count := 1
		for sign_dir: int in [-1, 1]:
			var p := Vector2i(d.col,d.row) + axis*sign_dir
			while Rect2i(0,0,15,15).has_point(p) and board[p.y][p.x] == piece:
				count += 1
				p += axis*sign_dir
		if count >= 5:
			finish()
			winner = seat
			return true
	if moves.size() == 225:
		finish()
	else:
		turn = 1 - turn
		elapsed = 0
	return true


func details(_seat: int) -> Dictionary:
	return {"board":board, "black":first, "turn":turn, "reading_periods":periods,
		"last_move":null if moves.is_empty() else moves.back(), "offer":offer, "offer_result":response,
		"offer_remaining_ms":offer_left, "mode":"fast" if fast else "normal"}
