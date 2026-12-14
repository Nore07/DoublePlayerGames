# 代码导读与测试

[返回项目首页](../README.md) · [贡献指南](../CONTRIBUTING.md)

## 从游戏盒打开一个场景

项目的启动场景是 [lobby.tscn](../client/ui/lobby.tscn)。在 Godot 左下角「文件系统」里展开 `res://ui`，双击场景即可检查节点布局。带有「访问为唯一名称」的节点会在脚本中以 `%名称` 引用，改名时请同步修改脚本。

1. [game_grid.gd](../client/arcade/game_grid.gd) 遍历 [catalog.gd](../client/arcade/catalog.gd) 的游戏表，为每项创建一个 [game_tile.gd](../client/arcade/game_tile.gd) 按钮。目录顺序也用于定位像素图集中的图标。
2. [home.gd](../client/arcade/home.gd) 收到选择信号后填充详情。详情页的开始按钮传入一个游戏 ID，「预览五局派对」传入五个 ID。
3. [preview.gd](../client/arcade/preview.gd) 负责安装当前操作区。切换和重置时移除旧控件，创建新的状态对象。返回时销毁预览，保留本次运行中的游戏组。

## 跟踪一次落子

在 [board.gd](../client/board.gd) 的 `_gui_input` 设置断点。输入位置先减去棋盘外边距，再除以格距，得到最近交点的行列。棋盘发出 `played(row, column)` 信号。

[local_board.gd](../client/arcade/local_board.gd) 的 `place` 会拒绝越界、重复和终局后的输入。合法落子后，沿横、竖和两条斜线分别向两侧计数。包含本手在内达到五子即胜，随后才判断满盘平局。界面只读取棋盘、最后一手和结果。

## 跟踪一次拼图交换

[races.gd](../client/arcade/races.gd) 把操作区内的点击映射到 0 至 8 号图块。首次点击选中，再点一次同一块取消，点另一块则发出两个索引。[samples.gd](../client/arcade/samples.gd) 交换这两个位置并更新归位数量，操作区据此重画金色角标。

| 想查看的实现 | 文件 |
| --- | --- |
| 方向键、拼图裁剪、找茬与食材点击区域 | [races.gd](../client/arcade/races.gd) |
| 音符下落、蓄力与反应灯 | [timing.gd](../client/arcade/timing.gd) |
| 拖动瞄准和轨迹插值 | [ice.gd](../client/arcade/ice.gd) |
| 画笔采样与折线绘制 | [drawing.gd](../client/arcade/drawing.gd) |
| 卡片选择、文本和答案揭晓 | [cards.gd](../client/arcade/cards.gd) |
| 提示音合成、像素字体与控件样式 | [sounds.gd](../client/arcade/sounds.gd) · [party_theme.tres](../client/ui/party_theme.tres) |

## 验证

在仓库根目录运行以下命令。Windows 中如果只安装了图形版编辑器，可在 PowerShell 中把命令开头的 `godot` 替换成 `& $godot`，并事先将 `$godot` 设为可执行文件的完整路径。

```sh
godot --headless --path client --import
godot --headless --path client --script res://tests/board.gd
godot --headless --path client --script res://tests/showcase.gd
```

- [棋盘测试](../client/tests/board.gd)覆盖四向连五、白方贴边取胜、长连、满盘平局、非法输入与终局锁定。
- [场景测试](../client/tests/showcase.gd)用固定随机种子和模拟点击遍历 12 款示例，检查操作、重置、返回、组编辑与五局抽取。两项测试各自输出 `PASS` 并以 0 退出。出现脚本错误或没有完成提示时，请先排查报错。
- 修改布局后，去掉 `--headless`，用下方命令检查实际渲染。也请手动试一次切换场景、长按和拖动。

```sh
godot --path client --resolution 450x800 --script res://tests/showcase.gd
godot --path client --resolution 390x844 --script res://tests/showcase.gd
```

如需更新截图，可将环境变量 `SHOWCASE_SCREENSHOTS` 指向一个新建的空目录，再运行带窗口的场景测试。脚本会写入同名 PNG 文件。只选用经过检查的展示画面，不提交日志和导入缓存。
