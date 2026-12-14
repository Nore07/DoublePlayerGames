extends "res://lan/round.gd"

const Board := preload("res://arcade/local_board.gd")
var board := Board.new()


func play(seat: int, action: Dictionary, _lag: int) -> bool:
	if seat != ((board.turn - 1) ^ starter):
		return false
	if not valid(action.get("row"), 14) or not valid(action.get("col"), 14):
		return false
	if not board.place(action.row, action.col):
		return false
	step += 1
	if board.result == 0:
		finish(DRAW, "满盘无五连")
	elif board.result > 0:
		scores[seat] = 1
		finish(seat, "黑棋连五" if seat == starter else "白棋连五")
	return true


func view(_seat: int) -> Dictionary:
	return {"grid":board.grid, "last":board.last_move, "moves":board.moves,
		"turn":(board.turn - 1) ^ starter, "black":starter}
