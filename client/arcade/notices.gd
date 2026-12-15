extends Control

signal closed

const PAGES := ["游玩与隐私","项目代码 · MIT","Noto Sans SC","方舟像素字体","Godot 引擎","引擎组件版权","引擎组件许可"]
const INTRO := """两台设备如何联机

一部手机开热点，另一部连上。也可以一起连接允许设备互访的 Wi-Fi。房主选好游戏并建房，好友点「找房间」。搜不到时，手动输入房主屏幕上的 IP。请使用同一版本，保持游戏在前台。

隐私提示

仅在可信局域网内使用。对局由房主设备主持，没有账号和云端存档。查找和对局需要网络权限，同网玩家可发现等人的房间。昵称、头像、收藏、最近游玩和自选游戏组保存在本机。聊天、绘画及操作会传给另一台设备，传输不加密，请勿输入敏感信息。

许可与致谢

代码采用 MIT 许可。字体各自保留 OFL 许可。美术素材包含使用生成式图像工具制作的插画和图集，代码许可不涵盖单独使用这些图片。多数音效由程序合成。翻页可查看许可全文。"""

var page := 0


func _ready() -> void:
	%Done.pressed.connect(closed.emit)
	%PrevPage.pressed.connect(_change.bind(-1))
	%NextPage.pressed.connect(_change.bind(1))
	_change(0)


func _change(delta: int) -> void:
	page = posmod(page + delta,PAGES.size())
	%Counter.text = "%d / %d" % [page+1,PAGES.size()]
	%Subject.text = PAGES[page]
	var lines := PackedStringArray()
	match page:
		0:
			var version := str(ProjectSettings.get_setting("application/config/version",""))
			lines.append("双人游乐桌 · 局域网版  " + version)
			lines.append(INTRO)
		1: lines.append(FileAccess.get_file_as_string("res://art/MIT.txt"))
		2: lines.append(FileAccess.get_file_as_string("res://art/OFL.txt"))
		3: lines.append(FileAccess.get_file_as_string("res://art/pixel/OFL.txt"))
		4: lines.append(Engine.get_license_text())
		5:
			for component in Engine.get_copyright_info():
				lines.append(component.name)
				for part in component.parts:
					lines.append("Copyright " + "\n".join(part.copyright) + "\n" + part.license + "\n" + "\n".join(part.files))
		6:
			var licenses := Engine.get_license_info()
			for key in licenses:
				lines.append(key + "\n" + licenses[key])
	%Body.text = "\n\n".join(lines)
	%Scroll.scroll_vertical = 0
