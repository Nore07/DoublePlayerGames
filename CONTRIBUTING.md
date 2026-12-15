# 贡献指南

感谢你关注双人游乐桌。这里维护 30 款游戏的游客、局域网、同屏与单机源码，以及局域网版的 Android 导出配置。欢迎修正缺陷、改进交互和无障碍体验、补充测试或完善文档。参与讨论和提交改动时请遵守[行为准则](CODE_OF_CONDUCT.md)。

## 提出问题或建议

先查看[常见问题](SUPPORT.md)和[已有 Issue](https://github.com/Nore07/DoublePlayerGames/issues)。若未找到相同问题，请通过[表单](https://github.com/Nore07/DoublePlayerGames/issues/new/choose)说明游戏名称、版本、操作步骤及预期表现。涉及安全问题时，请改用[安全反馈流程](SECURITY.md)。

## 提交改动

1. Fork 仓库，从最新的 `main` 建立主题分支。一次改动尽量解决一个问题。大范围重构、依赖变更或新增游戏可先开 Issue 讨论。
2. 参照[代码导读](docs/development.md)定位场景、输入和规则。GDScript 沿用现有的制表符缩进。保持场景可在编辑器中打开，尽量用可复现的输入测试规则。
3. 在仓库根目录按修改范围执行检查。首次运行和新增资源后，先导入项目。

```sh
godot --headless --path client --import
godot --headless --path client --script res://tests/board.gd
godot --headless --path client --script res://tests/catalog.gd
godot --headless --path client --script res://tests/guest.gd
godot --headless --path client --script res://tests/practice.gd
godot --headless --path client --script res://tests/lan_rules.gd
godot --headless --path client --script res://tests/lan_validation.gd
godot --headless --path client --script res://tests/lan_network.gd
git diff --check
```

4. 修改界面时，用 F5 验证入口、操作、重置和返回。涉及多人交互时，请运行 [双端测试](docs/development.md)，写明房主和好友的操作、可见信息与结果。导出或许可变化还需检查「关于」页和 [Android 构建说明](docs/android.md)。提交前检查 `git status --short` 和 `git diff --cached`，确认只包含需要的文件。新增脚本请保留 Godot 生成的 `.gd.uid`，必要的导入设置请保留 `.import` 文件。
5. 向 `main` 发起 Pull Request，说明动机、改动范围、已运行的验证和未覆盖的环境。界面变化可附脱敏后的前后对比图，相关 Issue 可在正文中引用。

## 公开内容的边界

- 保留本地单机入口。联机只使用同一局域网，测试默认使用回环地址。不要添加依赖外部服务的操作、真实服务配置、凭据、个人信息或实际用户记录。
- 不提交 `.godot/`、编辑器缓存、日志、导出包和签名材料。测试只用虚构数据。
- 请确保你有权按本仓库的 [MIT 许可](LICENSE) 提交代码。新增素材或第三方依赖请在[素材与许可说明](THIRD_PARTY_NOTICES.md)中写清来源、用途与许可，并附必要声明。
