@tool
extends RefCounted

const KEYS := preload("res://art/pixel/arcade-keys.png")
const GOMOKU := preload("res://art/pixel/gomoku-icon.png")
const CUP := preload("res://art/pixel/party-cup.png")
const PUZZLES := preload("res://art/pixel/puzzle-scenes.png")
const PIECES := preload("res://art/pixel/arcade-pieces.png")
const EXPANSION := preload("res://art/pixel/expansion.svg")
const FESTIVAL := preload("res://art/pixel/festival.svg")
const SECOND := ["memory", "penalty", "auction", "penguin", "snake", "fruit", "digits", "crane"]
const THIRD := ["bomb", "dots", "paint", "cake", "dive"]
const FOURTH := ["blocks", "race", "chase", "locks", "jungle"]
const FESTIVAL_KEYS := THIRD + FOURTH
const REVISED := ["bomb", "cake", "blocks", "race", "locks"]
const HOTSEAT := ["gomoku", "bomb", "memory", "dots", "jungle", "ice"]
const CHALLENGE := ["maze", "rhythm", "jump"]
const CLASSIC_RULES := {
	"maze": ["竞速 · 40 秒", "点相邻的路或按方向键，先到旗子获胜。时间到时，离终点更近的人赢。"],
	"rhythm": ["节奏 · 24 拍", "音符碰到金线时按对应的左键或右键。踩准得 2 分，擦边得 1 分，每拍只有一次机会。"],
	"jump": ["蓄力 · 25 秒", "按住蓄力，指针到达彩色区域时松手。落在中心得 2 分，边缘得 1 分，共跳 6 次。"],
}
const NEW_ICONS := SECOND + FESTIVAL_KEYS
const FAST := ["maze", "puzzle", "odd", "kitchen", "rhythm", "jump", "light", "ice",
	"memory", "penalty", "auction", "penguin", "snake", "fruit",
	"bomb", "paint", "cake", "dive", "blocks", "race", "chase"]
const GAMES := {
	"maze": ["森林迷宫", "竞速 · 60 秒", "在 13×13 的迷宫里寻找近路。按住方向键直走，岔口停下。先到旗子获胜，时间到比谁离终点更近。"],
	"puzzle": ["拼图对决", "竞速 · 40 秒", "点两块拼图交换位置。先拼好整幅图获胜，超时比归位的块数。"],
	"odd": ["闪电找茬", "眼力 · 25 秒", "在 16 个图案里点出不同的一个。共 10 关，点对加 2 分，点错扣 1 分，最低 0 分。"],
	"kitchen": ["双人厨房", "手速 · 35 秒", "照订单从左到右点食材，点错重做这一单。先交完 8 单获胜，超时比完成的食材数。"],
	"rhythm": ["节拍达人", "节奏 · 48 个音符", "分三段加速。音符碰到金线时按左拍或右拍，注意停顿和连拍。完美 2 分，擦边 1 分，按错或漏拍 0 分。"],
	"jump": ["云端跳跳", "蓄力 · 8 跳", "25 秒内完成 8 跳。按住蓄力，对准金心松手。第 3 跳起云台会移动，后面蓄力更快。正中 2 分，落稳 1 分。"],
	"light": ["抢拍灯", "反应 · 5 轮", "绿灯亮起再点，越快得分越高。每轮只能点一次，抢跑或错过都不得分。"],
	"ice": ["弹射冰球", "轮流 · 各 3 球", "在冰面向下拉，松手发球。球能撞开对手。最后按球心所在的环计分，内圈 3 分，中圈 2 分，外圈 1 分。"],
	"quiz": ["默契问答", "猜心 · 5 题", "先选自己的答案，再猜对方的选择。两人提交或时间到后揭晓，每猜中一次得 1 分。"],
	"draw": ["画画猜词", "合作 · 4 题", "轮流画图和猜词。画手看到题目，猜手从六个词中选一个。每题 40 秒，共同挑战全对。"],
	"chat": ["聊天卡", "休闲 · 5 张", "输入回答或跳过。两个人都选好后才会公开，双方确认再翻下一张。不限时，不计胜负。"],
	"gomoku": ["五子棋", "对战 · 15 × 15", "黑棋先行，横、竖或斜线连成五子或更多就赢。可请求悔棋、求和，重开后交换先手。"],
	"memory": ["记忆翻翻乐", "记忆 · 60 秒", "每次有 6 秒翻两张牌。配成一对得 1 分并继续翻，没配对或超时换人。全部配对或时间到时比得分。"],
	"penalty": ["点球大战", "攻守 · 各 3 球", "轮流射门和守门，双方秘密选左、中、右。方向相同就扑出，否则进 1 球。超时视为没出手，进球多者胜。"],
	"auction": ["宝藏拍卖", "博弈 · 7 轮", "秘密出价，高价者拿走宝藏分数，同价作废。1 至 7 每张牌只能用一次，超时自动打出最小牌。总分高者胜。"],
	"penguin": ["企鹅碰碰碰", "碰撞 · 最多 7 轮", "拖动瞄准，松手锁定，双方同时弹出。每轮浮冰缩小，先落水输，同时落水平局。七轮后离中心更近者胜。"],
	"snake": ["贪吃蛇对决", "围堵 · 60 秒", "滑动或按方向键转弯，吃果子变长。撞墙、撞到自己或好友就输，同时撞击平局。时间到时比吃到的果子数。"],
	"fruit": ["消除捣蛋王", "消除 · 60 秒", "交换相邻水果，连成 3 个就消除，每个 1 分。四连、五连和连消会冻住对手的格子。在冰块旁消除可解冻。"],
	"digits": ["猜数字", "推理 · 最多 12 轮", "各设四位数，可重复或以 0 开头。同步猜对方的数字，只提示同位猜中的个数。先全中获胜，同轮猜中或都未中平局。"],
	"crane": ["双人吊车", "合作 · 60 秒", "一人左右，一人上下。绕开路障，把货箱移到标记处就能交货。一起挑战 5 箱，重开交换分工。"],
	"bomb": ["数字炸弹", "猜数 · 每步 7 秒", "1 到 99 中藏着一个危险数字。轮流猜数，每次安全猜测都会缩小范围，猜中危险数字就输。超时从当前范围随机抽一个数。"],
	"dots": ["点格棋", "策略 · 9 个方格", "轮流点两个点之间的虚线，也可以拖动连线。围成方格每个得 1 分并继续。超时自动连边，全部围满后比得分。"],
	"paint": ["领地争夺", "涂色 · 36 秒", "滑动或按键改变方向，走过的地砖都会染上你的颜色。可以覆盖对方的颜色，迎面相遇会停住。时间到时占地多者胜。"],
	"cake": ["偷吃蛋糕", "猜心 · 最多 9 轮", "先从自己的九块蛋糕里选一块藏芥末，再轮流偷吃对方的蛋糕。每人各吃一块再判定，吃到芥末就输，同轮中招平局。超时随机选。"],
	"dive": ["深海寻宝", "冒险 · 3 次下海", "每次带着 2 颗珍珠出发。上浮可存入背包，下潜有更多奖励，遇到暗流会丢掉本次所得。两人面对相同暗流。超时或到底自动上浮，比谁存得多。"],
	"blocks": ["方块对决", "消行 · 60 秒", "填满一行就消除。每消一行，先降自己的底座一层，多出的每行让对方升一层。先堆到顶就输，时间到比消行数。"],
	"race": ["像素赛车", "竞速 · 70 格", "按左移或右移，每次换一条车道，避开路障，收集闪电加速。先冲过终点获胜，同时到达平局，时间到时比距离。"],
	"chase": ["猫鼠追逐", "追逐 · 各 18 秒", "猫追老鼠，每四步能多走一格。相遇或擦身交换位置都算抓到。两人交换角色各玩一次，当老鼠时坚持更久的人赢。"],
	"locks": ["双人开锁", "合作 · 75 秒", "一人管蓝线，一人管橙线。点击自己的线路顺时针转动，电流从左侧电池接到右侧锁头就能开锁。一起点亮三条电路。"],
	"jungle": ["斗兽棋", "棋局 · 每步 20 秒", "点己方棋子查看走法。大吃小，陆地上鼠吃象、象不吃鼠。狮虎跳河，鼠能挡路。入敌方陷阱会变弱。占敌穴、吃光或困住对方获胜，超时输。"],
}
const SHARED := ["chat", "draw", "crane", "locks"]
const FILTERS := {
	"全部游戏": [],
	"快节奏": FAST,
	"双人对抗": ["ice", "gomoku", "memory", "penalty", "auction", "penguin", "snake", "fruit",
		"bomb", "dots", "paint", "cake", "dive", "blocks", "race", "chase", "jungle"],
	"烧脑策略": ["puzzle", "gomoku", "memory", "auction", "digits", "bomb", "dots", "cake", "dive", "blocks", "jungle"],
	"合作挑战": ["draw", "crane", "locks"],
	"默契互动": ["quiz", "draw", "chat", "locks"],
	"我的收藏": [],
}


static func title(key: String) -> String:
	return GAMES[key][0]


static func tag(key: String, version := 5) -> String:
	return CLASSIC_RULES[key][0] if version < 5 and key in CLASSIC_RULES else GAMES[key][1]


static func rules(key: String, version := 5) -> String:
	return CLASSIC_RULES[key][1] if version < 5 and key in CLASSIC_RULES else GAMES[key][2]


static func festival_sprite(key: String, framed := false) -> AtlasTexture:
	var atlas := AtlasTexture.new()
	var i := FESTIVAL_KEYS.find(key) + (0 if framed else 10)
	var side := FESTIVAL.get_width() / 5
	atlas.atlas = FESTIVAL
	atlas.region = Rect2(i % 5 * side, i / 5 * side, side, side)
	atlas.filter_clip = true
	return atlas


static func icon(key: String) -> Texture2D:
	if key == "gomoku":
		return GOMOKU
	if key in FESTIVAL_KEYS:
		return festival_sprite(key, true)
	var atlas := AtlasTexture.new()
	if key in SECOND:
		var index := SECOND.find(key)
		var side := EXPANSION.get_width() / 4
		atlas.atlas = EXPANSION
		atlas.region = Rect2(index % 4 * side, index / 4 * side, side, side)
	else:
		var i := 11 if key == "party" else GAMES.keys().find(key)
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
