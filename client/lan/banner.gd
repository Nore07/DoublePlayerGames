@tool
extends Control

const Catalog := preload("res://arcade/catalog.gd")


func _draw() -> void:
	var h := minf(150,size.y)
	var centre := (size*0.5).floor()
	var side := minf(h*0.82,size.x*0.27)
	for sign_x in [-1,1]:
		var point := centre+Vector2(sign_x*size.x*0.316,3)
		draw_rect(Rect2(point-Vector2(side*0.41,-side*0.39),Vector2(side*0.82,6)),Color("#0b201b"))
		var icon := Catalog.piece(8 if sign_x<0 else 9)
		draw_texture_rect(icon, Rect2((point-Vector2.ONE*side/2).floor(), Vector2.ONE*side),false)
	var waves := [
		"    #######    ", "  ##       ##  ", " #           # ", "#             #",
		"     #####     ", "   ##     ##   ", "  #         #  ", "               ",
		"      ###      ", "     #####     ", "      ###      "]
	var unit := clampi(floori(side/18),3,6)
	for j in waves.size():
		var ink := Color("#ffcb6a") if j>7 else Color("#a9df93")
		for i in waves[j].length():
			if waves[j][i] == "#":
				var pos := centre + Vector2(i-7.5,j-5.5)*unit
				draw_rect(Rect2(pos.floor(),Vector2.ONE*unit),ink)
