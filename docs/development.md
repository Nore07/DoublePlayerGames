# 源码导读与测试

[项目首页](../README.md) · [Android 构建](android.md) · [反馈问题](../SUPPORT.md)

这个工程独立运行。使用 Godot 4.8 标准版导入 [client/project.godot](../client/project.godot)，按 F5 即可进入游客页。无需配置账号、数据库或后端地址。

## 从游戏盒到一局游戏

| 想找的功能 | 从这里开始 |
| --- | --- |
| 首次填写昵称、重启、房间导航、退出 | [main.gd](../client/main.gd) 和 [guest_service.gd](../client/guest_service.gd) |
| 游戏的标题、玩法说明、分类、图标与快节奏游戏池 | [arcade/catalog.gd](../client/arcade/catalog.gd) |
| 收藏、随机选择、自选派对组 | [arcade/home.gd](../client/arcade/home.gd) 和 [ui/lobby.tscn](../client/ui/lobby.tscn) |
| 昵称、头像与最近游玩 | [arcade/player_profile.gd](../client/arcade/player_profile.gd) 和 [arcade/profile.gd](../client/arcade/profile.gd) |
| 单机、同屏与预览 | [lan/practice.gd](../client/lan/practice.gd) 和 [练习搭档](../client/lan/practice_partner.gd) |
| 对局控件、绘制与结果 | [arcade/match.gd](../client/arcade/match.gd)、[arcade/arena.gd](../client/arcade/arena.gd) 和 [arcade/result.gd](../client/arcade/result.gd) |
| 房间、计时、结算与规则入口 | [lan/room.gd](../client/lan/room.gd)、[lan/game.gd](../client/lan/game.gd) 和 [lan/rules.gd](../client/lan/rules.gd) |

游客的昵称、头像、最近游玩、收藏和游戏组写在 Godot 的 `user://` 目录。改名不会改变这份本机资料的归属。两名玩家昵称相同时，对局仍按座位区分。测试使用单独的随机资料标识。

## 两部设备如何同步

1. [discovery.gd](../client/lan/discovery.gd) 在 UDP 42178 上查找房间。Android 使用 [LanNetworks](../android/src/LanNetworks.java) 插件识别热点与 Wi-Fi 接口。手动填写地址时也会检查 IPv4 是否处于允许的本地网络。
2. [session.gd](../client/lan/session.gd) 使用 ENet 在 UDP 42177 上连接两台设备。双方使用第 2 版局域网协议。房主保存完整对局，另一端只提交操作。短暂断线会暂停并保留座位 60 秒。
3. [room.gd](../client/lan/room.gd) 在双方准备后启动对局，按座位生成各自可见的状态。五子棋校验局号、版本和轮次，其他游戏按局号、阶段和动作序号处理输入。[wire.gd](../client/lan/wire.gd) 校验消息结构、数值范围与不同玩法的状态。房主按每局结果累计派对分数。
4. 例如 [五子棋](../client/lan/gomoku.gd) 会先排除越界、重复和非本方回合的落子，再检查横、竖和两条对角线。双方同意悔棋后，恢复上一手的位置和操作权。[画画猜词](../client/lan/social.gd) 只向画手展示目标词，猜手在揭晓前收到候选词与笔画。

单机入口也使用本地规则，但不会开房或查找其他设备。支持轮流游玩的游戏按回合切换座位，双人吊车、双人开锁可以切换操作方。

## 验证

在仓库根目录执行。下列命令假设 Godot 4.8 可执行文件在 PATH 中，命令名为 `godot`。首次先导入资源。每项测试单独启动进程，确认最终有 `PASS`，且日志中没有脚本错误、断言失败或 `FAIL`。

```sh
godot --headless --path client --import
godot --headless --path client --script res://tests/catalog.gd
godot --headless --path client --script res://tests/guest.gd
godot --headless --path client --script res://tests/board.gd
godot --headless --path client --script res://tests/lan_validation.gd
godot --headless --path client --script res://tests/lan_rules.gd
godot --headless --path client --script res://tests/practice.gd
godot --headless --path client --script res://tests/lan_network.gd
godot --headless --path client --script res://tests/lan_games.gd
```

| 测试 | 覆盖内容 |
| --- | --- |
| [catalog](../client/tests/catalog.gd) | 30 个游戏、图标、标题与 21 款快节奏候选 |
| [guest](../client/tests/guest.gd) | 中文昵称、改名、头像、收藏、游戏组、重启、资料隔离和许可页 |
| [board](../client/tests/board.gd) | 轮流落子、四向五连、白棋边界、长连、满盘平局与终局锁定 |
| [lan_validation](../client/tests/lan_validation.gd) | 状态字段、无效操作、消息大小、隐藏信息和最大画布 |
| [lan_rules](../client/tests/lan_rules.gd) | 固定种子下的规则、超时、重开、派对和双方可见信息 |
| [practice](../client/tests/practice.gd) | 30 款单机入口、同屏换手、操作提示、重置和派对预览 |
| [lan_network](../client/tests/lan_network.gd) | 本机回环发现、加入、暂停、重连、超时和再次开局 |
| [lan_games](../client/tests/lan_games.gd) | 同一进程内的两名游客从大厅进入各款游戏，操作、结算、再来一局和五局派对 |

完整双端测试会等待实际倒计时和音符，耗时数分钟。也可以用 PowerShell 只跑一组，同时保存运行截图。

```powershell
$dir = New-Item -ItemType Directory -Force -Path outputs/screens
$env:PARTY_CAPTURE_DIR = $dir.FullName
$env:PARTY_ONLY = "maze,draw,digits,locks"
try {
    godot --path client --resolution 390x844 --audio-driver Dummy --script res://tests/lan_games.gd
} finally {
    Remove-Item Env:PARTY_ONLY, Env:PARTY_CAPTURE_DIR
}
```

两项联机测试都指定回环地址和临时端口。要验证热点广播、系统权限、输入法、手势区和后台恢复，请按 [Android 实机验收清单](android.md) 用两部设备检查。
