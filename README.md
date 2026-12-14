# 双人游乐桌 · DoublePlayerGames

用 **Godot 4.8 和 GDScript** 制作的像素风双人小游戏合集。这个仓库提供可直接运行的离线展示版，适合两个人在同一块棋盘上下五子棋，也可以用来研究小游戏的绘制、输入和页面切换。

| 游戏盒 | 同屏五子棋 | 五局派对 |
| :---: | :---: | :---: |
| ![游戏盒里的 12 款像素图标](docs/screenshots/box.png) | ![黑白双方各落三子后的棋盘](docs/screenshots/board.png) | ![五局派对的奖杯和默认候选游戏](docs/screenshots/party.png) |

**展示范围**　五子棋可同屏下完一局，另外 11 款提供可操作的短示例。五局派对可以选组、抽取和切换示例，不进行整轮计分。项目可离线运行，无需账号，仓库不提供联机服务、自动更新或安装包。

## 运行

1. 下载 [Godot 4.8 标准版](https://godotengine.org/download/archive/)和本仓库源码。使用 ZIP 时先解压。
2. 在 Godot 项目管理器中选择「导入」，打开 [client/project.godot](client/project.godot)，等待字体和图片完成导入。
3. 按 **F5** 进入游戏盒。选择五子棋，点「开始同屏对局」，或从其他游戏的详情页点「体验操作」。底部按钮可以重置当前示例，用「返回」或 Esc 退出预览。

也可以在终端运行。以下命令假设 Godot 可执行文件名为 `godot`，且已加入 PATH。

```sh
git clone https://github.com/Nore07/DoublePlayerGames.git
cd DoublePlayerGames
godot --headless --path client --import
godot --path client
```

## 可以体验什么

| 游戏 | 操作 |
| --- | --- |
| 五子棋 | 两人轮流点 15 × 15 棋盘上的交点。黑棋先行，横、竖或斜线连成五子及以上获胜，满盘无五连则平局。 |
| 森林迷宫、拼图对决 | 引导小猫走到旗子处，或交换两块拼图。长按可查看原图。 |
| 闪电找茬、双人厨房 | 在 16 只小猫里找出不同的一只，或按订单顺序做一份汉堡。 |
| 节拍达人、云端跳跳、抢拍灯 | 跟着八拍节奏点左右键、按住蓄力起跳，或等绿灯亮起测反应时间。 |
| 弹射冰球 | 向下拖动瞄准，松手查看一颗冰球的滑行轨迹。 |
| 默契问答、聊天卡 | 选择答案、猜小兔会选什么，或写下回答、跳过一张卡。小兔使用预设回答。 |
| 画画猜词 | 体验画手的调色、拖动画线和清空画布。 |

在「五局派对」里，默认从 8 款带闪电标记的游戏中抽 5 款。也可以新建游戏组，选 2 至 12 款。少于 5 款时会先抽遍，再补足五局，相邻两局不会重复。游戏组和回答只在内存中保留。

<details>
<summary>查看更多操作画面</summary>

| 森林迷宫 | 拼图对决 | 双人厨房 |
| :---: | :---: | :---: |
| ![迷宫中的小猫、路标与终点](docs/screenshots/maze.png) | ![可交换位置的九块拼图](docs/screenshots/puzzle.png) | ![汉堡订单与六种食材](docs/screenshots/kitchen.png) |

</details>

## 从哪里读代码

- [游戏目录](client/arcade/catalog.gd)定义游戏名称、规则介绍和图集切片。[大厅](client/arcade/home.gd)处理页面切换、选组与抽取。
- [预览控制器](client/arcade/preview.gd)把场景和本地示例连起来。[操作区](client/arcade/playfield.gd)负责坐标换算、绘制和输入信号。
- [棋盘](client/board.gd)负责把点击换算为交点。[五子棋规则](client/arcade/local_board.gd)独立判断落子、胜负和平局。
- [代码导读与测试](docs/development.md)从一次落子和一次拼图交换讲起，列出调试入口和复现步骤。

## 参与项目

由 [Nore07](https://github.com/Nore07) 维护。运行问题请先看[常见问题](SUPPORT.md)，报告缺陷和提交改动前请阅读[贡献指南](CONTRIBUTING.md)及[行为准则](CODE_OF_CONDUCT.md)。安全问题请按[安全策略](SECURITY.md)私下反馈。

## 许可

源代码与随附文档采用 [MIT 许可](LICENSE)。Noto Sans SC 和方舟像素字体各自采用 SIL Open Font License 1.1。插图、图标、截图与第三方资源的范围见[素材与许可说明](THIRD_PARTY_NOTICES.md)。
