# 代码导读与测试

[返回项目首页](../README.md) · [贡献指南](../CONTRIBUTING.md)

## 从游戏盒打开一个场景

项目的启动场景是 [lobby.tscn](../client/ui/lobby.tscn)。在 Godot 左下角「文件系统」里展开 `res://ui`，双击场景即可检查节点布局。带有「访问为唯一名称」的节点会在脚本中以 `%名称` 引用，改名时请同步修改脚本。

1. [game_grid.gd](../client/arcade/game_grid.gd) 遍历 [catalog.gd](../client/arcade/catalog.gd) 的游戏表，为每项创建一个 [game_tile.gd](../client/arcade/game_tile.gd) 按钮。目录顺序也用于定位像素图集中的图标。
2. [home.gd](../client/arcade/home.gd) 收到选择信号后填充详情。详情页的开始按钮传入一个游戏 ID，「单机预览」传入五个 ID。局域网入口传入选定的游戏或游戏组，好友加入后使用房主确定的赛程。
3. [preview.gd](../client/arcade/preview.gd) 负责安装当前操作区。切换和重置时移除旧控件，创建新的状态对象。返回时销毁预览，保留本次运行中的游戏组。

## 从热点找房到结算

1. [局域网大厅](../client/lan/lobby.gd)管理昵称、头像、建房和房间页面。[发现逻辑](../client/lan/discovery.gd)只在查找期间发 UDP 广播，在 42176 端口等待的房主以单播应答。房满后停止应答。手动输入地址会跳过发现步骤。地址限私有或链路本地 IPv4 与测试用的本机回环地址。
2. [会话](../client/lan/session.gd)使用 ENet 在 UDP 42175 建立双人连接。版本匹配并确认座位后，两人分别准备。[房间](../client/lan/room.gd)负责三秒倒数、回合、积分、重开和准备幂等性。所有计时由房主推进。
3. [消息校验](../client/lan/wire.gd)限制消息结构与尺寸。好友提交带顺序号、阶段、局号和题号的操作。房主根据当前座位验证，拒绝重复、越权和过期操作，然后向两端输出各自可见的状态。普通笔迹按段发送，断线恢复时发送完整画布。
4. [对局场景](../client/lan/match.gd)复用[操作区工厂](../client/arcade/fields.gd)及像素主题。只有房主维护完整的 [本局对象](../client/lan/round.gd)。例如 [问答、聊天与画画](../client/lan/social.gd) 的 `view(seat)` 根据题目阶段和座位决定哪些字段可见。
5. [抽取规则](../client/arcade/schedule.gd)为五局派对生成赛程。游戏结束后在本房间记录明细，双方确认才能继续。到第五局再准备会重新抽取并清分。主动离开释放连接，意外中断最多保留原座位 60 秒。不会把对局写入存档。

使用桌面调试时可以启动两个项目实例。房主在第一处创建房间，另一处手动输入 `127.0.0.1`。两台不同设备应使用房主等候页的局域网地址。自动化网络测试只使用回环地址和临时端口。

## 跟踪一次落子

在 [board.gd](../client/board.gd) 的 `_gui_input` 设置断点。输入位置先减去棋盘外边距，再除以格距，得到最近交点的行列。棋盘发出 `played(row, column)` 信号。

[local_board.gd](../client/arcade/local_board.gd) 的 `place` 会拒绝越界、重复和终局后的输入。合法落子后，沿横、竖和两条斜线分别向两侧计数。包含本手在内达到五子即胜，随后才判断满盘平局。界面只读取棋盘、最后一手和结果。联机时，[gomoku.gd](../client/lan/gomoku.gd) 在落子前核对先手与座位，复用同一个棋盘判定。

## 跟踪一次拼图交换

[races.gd](../client/arcade/races.gd) 把操作区内的点击映射到 0 至 8 号图块。首次点击选中，再点一次同一块取消，点另一块则发出两个索引。[samples.gd](../client/arcade/samples.gd) 交换这两个位置并更新归位数量，操作区据此重画金色角标。局域网对战时，[竞速规则](../client/lan/races.gd)给双方分配相同的起始排列，各自维护当前排列，并同步双方已归位数量。

| 想查看的实现 | 文件 |
| --- | --- |
| 方向键、拼图裁剪、找茬与食材点击区域 | [races.gd](../client/arcade/races.gd) |
| 音符下落、蓄力与反应灯 | [timing.gd](../client/arcade/timing.gd) |
| 拖动瞄准和轨迹插值 | [ice.gd](../client/arcade/ice.gd) |
| 画笔采样与折线绘制 | [drawing.gd](../client/arcade/drawing.gd) |
| 卡片选择、文本和答案揭晓 | [cards.gd](../client/arcade/cards.gd) |
| 提示音合成、像素字体与控件样式 | [sounds.gd](../client/arcade/sounds.gd) · [party_theme.tres](../client/ui/party_theme.tres) |

## 验证

在仓库根目录使用 Godot 4.8 标准版。先导入，再逐项运行。每个测试都应以 0 退出并输出 `PASS`，同时确认日志没有 `SCRIPT ERROR`、`ERROR` 或 `FAIL`。

```sh
godot --headless --path client --import
for test in board showcase lan_rules lan_validation lan_network lan_ui lan_fields notices
do
  godot --headless --path client --script "res://tests/$test.gd" || exit 1
done
```

在 Windows PowerShell 中，将 `$godot` 设为本机 Godot 可执行文件的完整路径，再运行下面的命令。带管道的调用可等待图形版编辑器退出。

```powershell
& $godot --headless --path client --import | Out-Host
if ($LASTEXITCODE) { throw "导入失败" }
foreach ($test in 'board','showcase','lan_rules','lan_validation','lan_network','lan_ui','lan_fields','notices') {
    $log = & $godot --headless --path client --script "res://tests/$test.gd" 2>&1 | Out-String
    $log
    if ($LASTEXITCODE -or $log -notmatch 'PASS' -or $log -match 'ERROR:|FAIL:') {
        throw "$test 检查失败"
    }
}
```

| 测试 | 主要覆盖 |
| --- | --- |
| [board](../client/tests/board.gd) | 四向五连、白胜、长连、满盘、非法落子和终局锁定 |
| [showcase](../client/tests/showcase.gd) | 12 款单机示例、重置、返回、游戏组与抽取 |
| [lan_rules](../client/tests/lan_rules.gd) | 固定种子、双人操作、时间推进、胜负与重开 |
| [lan_validation](../client/tests/lan_validation.gd) | 消息结构、可见字段、异常操作与满画布 |
| [lan_network](../client/tests/lan_network.gd) | 回环 UDP、ENet、第三人拒绝、12 款结算、重连与超时 |
| [lan_ui](../client/tests/lan_ui.gd) | 双大厅点击、搜索、棋盘、断线弹窗、再开换先 |
| [lan_fields](../client/tests/lan_fields.gd) | 手动加入、其他 11 款的操作、派对积分与重置 |
| [notices](../client/tests/notices.gd) | 关于页、MIT、两款字体及引擎组件许可 |

修改界面后，用带窗口的测试检查实际渲染和点击，另在设备上确认长按、拖动、返回键和键盘。Android 安装与构建见 [Android 指南](android.md)。

```sh
godot --path client --resolution 450x800 --script res://tests/showcase.gd
godot --path client --resolution 390x844 --script res://tests/lan_ui.gd
godot --path client --resolution 450x968 --script res://tests/lan_fields.gd
```

将环境变量 `SHOWCASE_SCREENSHOTS` 指向新建的空目录可保存 PNG。只选用经过检查的画面，不提交日志、测试设备信息或导入缓存。
