extends RefCounted

# 0 表示空交点，1 为黑，2 为白。每局各自持有一份棋盘。
const SIZE := 15
const DIRECTIONS := [Vector2i.RIGHT, Vector2i.DOWN, Vector2i(1, 1), Vector2i(-1, 1)]

var grid := []
var turn := 1
var result := -1  # -1 进行中，0 平局，1 / 2 为获胜方。
var last_move: Variant
var moves := 0


func _init() -> void:
	for row in SIZE:
		var line := []
		line.resize(SIZE)
		line.fill(0)
		grid.append(line)


func place(row: int, col: int) -> bool:
	var cell := Vector2i(col, row)
	if result != -1 or not _inside(cell) or grid[row][col] != 0:
		return false
	grid[row][col] = turn
	last_move = [turn, row, col]
	moves += 1
	for direction in DIRECTIONS:
		if 1 + _count(cell, direction) + _count(cell, -direction) >= 5:
			result = turn
			break
	if result == -1:
		if moves == SIZE * SIZE:
			result = 0
		else:
			turn = 3 - turn
	return true


func _count(cell: Vector2i, step: Vector2i) -> int:
	var total := 0
	cell += step
	while _inside(cell) and grid[cell.y][cell.x] == turn:
		total += 1
		cell += step
	return total


func _inside(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < SIZE and cell.y < SIZE
