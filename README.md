# 双人游乐桌 · DoublePlayerGames

两部手机，一个热点，就能开一桌。**12 款小游戏都支持局域网双人游玩**，也可以自选游戏组，连玩五局。应用用 Godot 4.8 和 GDScript 编写。房主设备负责对局，无需账号、外网或另行部署服务。

**[下载 Android 测试 APK](https://github.com/Nore07/DoublePlayerGames/releases/download/v0.1.0-beta.1/DoublePlayerGames-LAN-0.1.0-beta.1.apk)** · [版本说明与 SHA-256](https://github.com/Nore07/DoublePlayerGames/releases/tag/v0.1.0-beta.1) · [联机排查](SUPPORT.md) · [源码导读](docs/development.md)

| 游戏盒 | 开房或加入 | 双方准备 |
| :---: | :---: | :---: |
| ![12 款游戏与底部局域网入口](docs/screenshots/box.png) | ![局域网联机页可修改昵称头像并选游戏](docs/screenshots/lan.png) | ![双方核对昵称和所选游戏后准备](docs/screenshots/room.png) |

## 用两部手机开一局

1. 两部 Android 设备安装同一版本的 APK。测试版支持 Android 7.0 及以上，包含 `arm64-v8a`、`armeabi-v7a` 和 `x86_64`。
2. 一部手机在系统设置里打开个人热点，另一部连上。也可以一起连接允许设备互访的 Wi-Fi。建议开热点的手机当房主。
3. **房主**点底部「局域网」，改昵称、点头像切换形象，用左右箭头选游戏，再点「创建房间」。也可以从游戏详情页直接进入。
4. **好友**点「局域网」→「查找好友房间」，核对昵称后点房间。列表为空时，输入房主等候页显示的局域网 IPv4 地址，点「加入房间」。
5. 两人都点「准备」，倒数三秒开局。结算后双方确认即可继续。若短暂断线，保留双方进程、网络和房主地址，等待最多 60 秒自动重连。

请在可信网络中游玩。对局通过局域网明文传输，等人的房间对同网玩家可见。应用只在本机记录昵称与头像，不保存聊天、画作和对局历史。请勿在聊天卡中输入敏感内容。部分热点、访客网络会隔离设备，手动输入地址也无法解除隔离。详见[使用与反馈](SUPPORT.md)。

## 选一款，或连玩五局

| 游戏 | 双人玩法 |
| --- | --- |
| 五子棋 | 15 × 15 棋盘，黑棋先行。横、竖或斜线连成五子及以上获胜，满盘无五连则平局。再来一局交换先手。 |
| 森林迷宫、拼图对决 | 比谁先走到旗子、先拼好九块图。超时比较剩余步数或归位块数。 |
| 闪电找茬、双人厨房 | 十关比眼力，点错扣分。厨房按订单依次选食材，抢先完成八单。 |
| 节拍达人、云端跳跳、抢拍灯 | 跟随 24 拍节奏、蓄力跳六次，或进行五轮反应挑战。按总分判胜负。 |
| 弹射冰球 | 每人三球，轮流下拉发球。可以碰撞其他球，最后根据球心所在圆环计分。 |
| 默契问答 | 五题各自选择并猜好友的答案，双方提交或超时后揭晓。猜中加 1 分。 |
| 画画猜词 | 四题轮换画手，猜手实时看画，从六个词里选一次。共同挑战猜对四题。 |
| 聊天卡 | 五张卡，可以写下回答或跳过。双方提交后一起查看，不计胜负。 |

**五局派对**在默认的 8 款快节奏游戏里抽 5 款。房主也可以在「五局派对」新建包含 2 至 12 款游戏的组，再点「联机派对」。候选不足时先抽遍再补齐，相邻两局不重复。对战胜者得 1 分，平局、合作和聊天不加分。五局后展示明细和总分，再开一轮清空积分并重新抽取。自选游戏组仅在本次运行保留。

**只有一部设备时**，五子棋可[同屏轮流落子](docs/screenshots/board.png)。其他 11 款保留单机操作示例，问答和聊天使用预设回答。派对页的「单机预览」可以依次试操作，不计分。

<details>
<summary>查看对局与结算画面</summary>

| 五子棋 | 终局棋盘 | 五局总成绩 |
| :---: | :---: | :---: |
| ![轮到我执白落子](docs/screenshots/board-lan.png) | ![黑棋连五后的结算和再来一局按钮](docs/screenshots/result.png) | ![五局胜负与总积分](docs/screenshots/party-final.png) |

| 森林迷宫 | 拼图对决 | 双人厨房 |
| :---: | :---: | :---: |
| ![猫兔同格时标出自己的位置](docs/screenshots/maze.png) | ![双方拼图归位进度](docs/screenshots/puzzle.png) | ![订单和六种食材](docs/screenshots/kitchen.png) |

[默契问答](docs/screenshots/quiz.png) · [选择派对游戏组](docs/screenshots/party.png)

</details>

## 从源码运行

下载 [Godot 4.8 标准版](https://godotengine.org/download/archive/)，导入 [client/project.godot](client/project.godot)。等待资源导入完成后按 **F5**。如果已经把 Godot 加入 PATH，也可以从终端启动。

```sh
git clone https://github.com/Nore07/DoublePlayerGames.git
cd DoublePlayerGames
godot --headless --path client --import
godot --path client
```

从 [大厅](client/arcade/home.gd) 和 [局域网房间](client/lan/lobby.gd) 可以跟踪界面操作。[会话](client/lan/session.gd)负责连接，[房间规则](client/lan/room.gd)控制准备、倒数、结算和重开。查看[开发与测试指南](docs/development.md)和 [Android 构建说明](docs/android.md)了解如何复现和验证。

## 参与和许可

由 [Nore07](https://github.com/Nore07) 维护。欢迎阅读[贡献指南](CONTRIBUTING.md)与[行为准则](CODE_OF_CONDUCT.md)。一般问题请先查阅[常见问题](SUPPORT.md)，安全问题请按[安全策略](SECURITY.md)私下反馈。

源代码和随附文档使用 [MIT 许可](LICENSE)。Noto Sans SC 和方舟像素字体各自采用 SIL Open Font License 1.1。图片、字体及引擎的详细说明见[素材与许可说明](THIRD_PARTY_NOTICES.md)和应用内「关于」。
