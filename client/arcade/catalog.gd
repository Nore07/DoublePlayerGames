@tool
extends RefCounted

const KEYS := preload("res://art/pixel/arcade-keys.png")
const GOMOKU := preload("res://art/pixel/gomoku-icon.png")
const PUZZLES := preload("res://art/pixel/puzzle-scenes.png")
const PIECES := preload("res://art/pixel/arcade-pieces.png")
const FAST := ["maze", "puzzle", "odd", "kitchen", "rhythm", "jump", "light", "ice"]
const GAMES := {
	"maze": ["森林迷宫", "寻路 · 7 × 7", "带小猫从左上角出发，沿小路走到右下角的旗子处。可以点相邻的路、滑动，或按下方方向键。"],
	"puzzle": ["拼图对决", "拼图 · 9 块", "点两块拼图交换位置，再点一次选中的图块可取消。长按按钮查看原图，让所有图块回到正确的位置。"],
	"odd": ["闪电找茬", "眼力 · 1 关", "在 16 只小猫中找到与众不同的一只。点错的位置会显示叉号，继续尝试即可。"],
	"kitchen": ["双人厨房", "手速 · 1 单", "照着订单从左到右点食材，做出一份汉堡。放错配料要从第一种食材重新开始。"],
	"rhythm": ["节拍达人", "节奏 · 8 拍", "音符碰到金线时按对应的左拍或右拍。踩准得 2 分，擦边得 1 分，每拍只有一次机会。"],
	"jump": ["云端跳跳", "蓄力 · 1 跳", "按住按钮蓄力，指针到达彩色区域时松手。落在金色中心得 2 分，绿色边缘得 1 分。"],
	"light": ["抢拍灯", "反应 · 1 轮", "绿灯亮起再按抢拍，看看你的反应用了多少毫秒。提前按下会被判为抢跑。"],
	"ice": ["弹射冰球", "瞄准 · 1 球", "在冰面上向下拉，松手发球。观察方向、力度和反弹怎样改变落点，试着把球停在最内圈。"],
	"quiz": ["默契问答", "猜心 · 1 题", "先选自己的答案，再猜小兔会选哪一个。揭晓后看看你们是否猜中了对方的选择。小兔使用预设答案。"],
	"draw": ["画画猜词", "画笔 · 5 色", "体验画手的操作。选一种颜色，在画纸上拖动画线，试着画一只小猫。可以换色或清空重画。"],
	"chat": ["聊天卡", "休闲 · 1 张", "写下回答或跳过，看看小兔的预设留言。回答只在当前预览中显示。"],
	"gomoku": ["五子棋", "同屏对战 · 15 × 15", "两人在同一块棋盘上轮流落子。黑棋先行，横、竖或斜线连成五子或更多就赢。满盘无五连则平局。"],
}


static func title(key: String) -> String:
	return GAMES[key][0]


static func tag(key: String) -> String:
	return GAMES[key][1]


static func rules(key: String) -> String:
	return GAMES[key][2]


static func icon(key: String) -> Texture2D:
	if key == "gomoku":
		return GOMOKU
	var i := GAMES.keys().find(key)
	var atlas := AtlasTexture.new()
	atlas.atlas = KEYS
	atlas.region = Rect2(17 + (i % 4) * 356, 18 + (i / 4) * 353, 346, 346)
	atlas.filter_clip = true
	return atlas


static func picture(index: int) -> AtlasTexture:
	var atlas := AtlasTexture.new()
	atlas.atlas = PUZZLES
	atlas.region = Rect2(3 + index % 2 * 627, 3 + index / 2 * 627, 621, 621)
	atlas.filter_clip = true
	return atlas


static func piece(index: int) -> AtlasTexture:
	var atlas := AtlasTexture.new()
	atlas.atlas = PIECES
	var side := PIECES.get_width() / 4
	atlas.region = Rect2(index % 4 * side, index / 4 * side, side, side)
	atlas.filter_clip = true
	return atlas
