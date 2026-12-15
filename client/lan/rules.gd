extends RefCounted

const FACES := preload("res://lan/wire.gd").FACES
const Game := preload("res://lan/game.gd")
const Gomoku := preload("res://lan/gomoku.gd")
const Races := preload("res://lan/races.gd")
const Timing := preload("res://lan/timing.gd")
const Grid := preload("res://lan/grid.gd")
const Parlor := preload("res://lan/parlor.gd")
const Social := preload("res://lan/social.gd")
const Table := preload("res://lan/table.gd")
const Motion := preload("res://lan/motion.gd")
const GAMES := {
	"locks":preload("res://lan/locks.gd"), "jungle":preload("res://lan/jungle.gd"),
	"penguin":preload("res://lan/penguin.gd"), "fruit":preload("res://lan/fruit.gd"), "blocks":preload("res://lan/blocks.gd"),
	"digits":Table.Digits, "memory":Table.Memory, "auction":Table.Duel, "penalty":Table.Duel,
	"race":Motion.Race, "paint":Motion.Arena, "chase":Motion.Arena,
	"gomoku":Gomoku, "maze":preload("res://lan/maze.gd"), "puzzle":Races.Puzzle, "odd":Races.Odd, "kitchen":Races.Kitchen,
	"jump":Timing.Jump, "rhythm":Timing.Rhythm, "light":Timing.Light, "ice":preload("res://lan/ice.gd"),
	"chat":Social, "quiz":Social, "draw":Social, "snake":Grid.Snake, "crane":Grid.Crane,
	"bomb":Parlor.Bomb, "cake":Parlor.Cake, "dive":Parlor.Dive, "dots":Parlor.Dots,
}


static func make(id: String, fast: bool) -> Game:
	var game: Game = GAMES[id].new()
	if game is Gomoku:
		game.fast = fast
	return game
