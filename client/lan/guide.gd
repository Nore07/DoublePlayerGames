extends RefCounted

const Catalog := preload("res://arcade/catalog.gd")
const CUP := preload("res://art/pixel/party-cup.png")
const RULES := {
	"gomoku":"黑棋先行，五子连线获胜。再战时换先。",
	"maze":"40 秒 · 先到旗子获胜。超时比较到终点的剩余步数，越少越好。",
	"puzzle":"40 秒 · 选两块交换位置。先拼完九块获胜，超时比归位块数。",
	"odd":"25 秒 · 共十关。找出不同的图案，答对加 2 分，点错扣 1 分。",
	"kitchen":"35 秒 · 从左到右点食材，放错重做当前单。先完成八单获胜，超时比进度。",
	"rhythm":"24 拍 · 音符碰到金线时点击对应的左拍或右拍，按准得 2 分，擦边得 1 分。",
	"jump":"25 秒 · 各跳六次。按住蓄力，指针对准金色中心松开得 2 分，绿色得 1 分。",
	"light":"五轮 · 等绿灯亮起再按，反应越快得分越高。抢跑或错过不得分。",
	"ice":"各三球 · 轮流下拉发球，可撞开其他球。按最终位置计分，内圈 3 分，中圈 2 分，外圈 1 分。",
	"quiz":"五题 · 先选自己的答案，再猜好友会选什么。猜对得 1 分，每题限时 30 秒。",
	"draw":"四题 · 轮流当画手，另一人从六个词里猜一次。每题 40 秒，一起挑战全对。",
	"chat":"五张卡 · 输入回答或跳过。双方提交后一起查看，再确认翻页。不计胜负。",
	"party":"按所选游戏组抽取五局。对战胜一局积 1 分，平局、合作与聊天不加分。"
}


static func title(key: String) -> String:
	return "五局派对" if key == "party" else Catalog.title(key)


static func icon(key: String) -> Texture2D:
	return CUP if key == "party" else Catalog.icon(key)


static func result(winner: int, seat: int) -> String:
	if winner == 2:
		return "共同完成"
	if winner == -1:
		return "平局"
	return "你赢了！" if winner == seat else "好友获胜"
