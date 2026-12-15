# 双人游乐桌 · DoublePlayerGames

**30 款双人小游戏，一部手机能练，两部手机开个热点就能对战。** 想比手速可以选「节拍达人」，想一起解谜可以试「双人开锁」。选不出来就点「随机来一局」，或用「五局派对」决胜负。

**[下载 Android 统一版 1.5.0 · 53.3 MiB](https://github.com/Nore07/DoublePlayerGames/releases/download/v1.5.0/DoublePlayerGames-1.5.0.apk)**　·　[版本说明](https://github.com/Nore07/DoublePlayerGames/releases/tag/v1.5.0)　·　[SHA-256](https://github.com/Nore07/DoublePlayerGames/releases/download/v1.5.0/DoublePlayerGames-1.5.0.apk.sha256)　·　[安装与构建](docs/android.md)

| 游戏盒 · 30 款 | 森林迷宫 · 抢先到旗子 | 双人开锁 · 各管一种颜色 |
| :---: | :---: | :---: |
| ![游戏分类、收藏和随机来一局](docs/screenshots/box.png) | ![森林迷宫的分岔路线和方向控制](docs/screenshots/maze.png) | ![两人配合旋转各自的线路](docs/screenshots/locks.png) |

## 选哪个版本

| | GitHub Release 统一版 APK | 本仓库公开源码 |
| --- | --- | --- |
| 游客、同屏、单机练习、局域网 | 30 款 | 30 款 |
| 远程联机 | 使用账号登录 | 仅提供本地玩法 |
| 版本更新 | 游客和账号都可检查更新 | 拉取新版源码后自行构建 |
| 适合谁 | 使用 Android 7.0 及以上、支持 ARM64 的玩家 | 想运行、研究或修改游戏的开发者 |

游客只需填写昵称，可用中文，无需注册或输入密码。资料保存在本机。统一版还支持账号登录，登录账号与展示给好友的游戏昵称分开。**公开源码构建的是独立的局域网版**，不含账号服务、远程联机和应用内更新代码。GitHub 自动生成的 Source code 压缩包也只包含这个范围。

从 12 款游戏的 [0.1.0-beta.1 局域网版](https://github.com/Nore07/DoublePlayerGames/releases/tag/v0.1.0-beta.1) 升级时，请两人都安装 1.5.0。统一版与旧测试版包名不同，可以并存，旧版资料不会自动迁移。

## 两部手机开一局

1. 一部手机开启热点，另一部连上。也可以连接同一个允许设备互访的 Wi-Fi。局域网对局无需外网。
2. 统一版点「游客登录 · 局域网」，首次使用时填写昵称。源码版启动后可直接填写昵称。进游戏盒后，点右上角头像可改名、换头像、看最近游玩。
3. 房主点游戏图标，选「局域网开房」。好友点底部「找房间」，选择房主。搜不到时，在同一页面填入房主屏幕上的 IP。
4. 双方核对昵称和头像，点「准备」。短暂断线时对局暂停，房间会保留座位 60 秒。主动退出房间后无法续局。

| 选择玩法 | 房主与好友准备 | 五局派对 |
| :---: | :---: | :---: |
| ![游戏规则和开房选项](docs/screenshots/detail.png) | ![示例房间和准备按钮](docs/screenshots/room.png) | ![默认快节奏游戏池和新建游戏组](docs/screenshots/party.png) |

截图来自公开源码。房间图里的 `127.0.0.1` 是同一台电脑运行两名测试玩家时的地址。手机请使用房主实际显示的地址。局域网消息未加密，等候中的房间可被同网设备发现，请使用可信网络，避免在游戏内填写敏感信息。[搜不到房间时查看排查步骤](SUPPORT.md)

## 还有哪些玩法

- **随机来一局**会从当前分类或「我的收藏」中抽取。有多款候选时点「换一款」，不会连续抽到同一款。
- **五局派对**默认从 21 款快节奏游戏里抽 5 款。也可以自选至少 2 款建组，数量不足 5 款时会先玩一遍再洗牌。赢一局得 1 分，平局不加分，总分高者获胜。
- **同屏轮流**支持五子棋、记忆翻翻乐、弹射冰球、数字炸弹、点格棋和斗兽棋。其他游戏提供练习、模拟对手或操作演示。还可以在一台设备上预览五局派对。

| 想怎么玩 | 可选游戏 |
| --- | --- |
| 比反应和手速 | 森林迷宫、拼图对决、闪电找茬、双人厨房、节拍达人、云端跳跳、抢拍灯 |
| 同场竞技 | 弹射冰球、点球大战、企鹅碰碰碰、贪吃蛇对决、消除捣蛋王、领地争夺、方块对决、像素赛车、猫鼠追逐 |
| 推理与策略 | 五子棋、记忆翻翻乐、宝藏拍卖、猜数字、数字炸弹、点格棋、偷吃蛋糕、深海寻宝、斗兽棋 |
| 配合与默契 | 默契问答、画画猜词、聊天卡、双人吊车、双人开锁 |

| 方块对决 | 像素赛车 | 云端跳跳 |
| :---: | :---: | :---: |
| ![消行可抵消己方抬高并给对手增高](docs/screenshots/blocks.png) | ![用左右按钮变道](docs/screenshots/race.png) | ![对准蓄力条金心松手](docs/screenshots/jump.png) |

## 从源码运行

使用 **Godot 4.8 标准版**。桌面运行无需 Android 工具链或后端服务。

```sh
git clone https://github.com/Nore07/DoublePlayerGames.git
cd DoublePlayerGames
godot --headless --path client --import
godot --path client
```

也可以在 Godot 项目管理器中导入 [client/project.godot](client/project.godot)，按 F5 运行。[源码导读与测试](docs/development.md) 介绍了如何在一台电脑上验证双端对局。[Android 构建说明](docs/android.md) 包含局域网插件和导出步骤。

## 参与和许可

由 [Nore07](https://github.com/Nore07) 维护。欢迎[提交反馈](SUPPORT.md)或[参与开发](CONTRIBUTING.md)。请遵守[行为准则](CODE_OF_CONDUCT.md)，敏感问题请按[安全策略](SECURITY.md)私下反馈。

公开源码及文档采用 [MIT 许可](LICENSE)。字体、图像、音效和引擎的说明见[素材与许可](THIRD_PARTY_NOTICES.md)。
