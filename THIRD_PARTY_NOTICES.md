# 素材与许可说明

[返回项目首页](README.md)

本仓库公开的源代码和随附文档采用 [MIT 许可](LICENSE)。请保留相应的版权与许可声明。下列资源另行说明。

## 字体

两款字体随项目提供，均保留各自的版权声明和 SIL Open Font License 1.1 全文。再次分发字体时请一并保留相应文件。

| 字体及用途 | 来源及版权信息 | 本地许可 |
| --- | --- | --- |
| [Noto Sans SC](client/art/NotoSansSC.ttf) · 中文正文、控件及回退字体 | [Noto CJK](https://github.com/notofonts/noto-cjk) · Copyright 2014–2021 Adobe，保留字体名称 Source | [OFL.txt](client/art/OFL.txt) |
| [方舟像素字体](client/art/pixel/ark-pixel-12px-proportional-zh_hans.ttf) · 12 px 比例宽简体中文，标题和数字 | [Ark Pixel Font](https://github.com/TakWolf/ark-pixel-font) · Copyright 2021 TakWolf | [OFL.txt](client/art/pixel/OFL.txt) |

## 图像和声音

[游戏图标及 Android 自适应图层](client/art/game-box)、[像素图集和控件纹理](client/art/pixel)以及[运行截图](docs/screenshots)随仓库提供，用于展示游戏界面。部分插画和图集使用生成式图像工具制作，包括奖杯横幅、游戏按键、拼图、角色道具与五子棋插画。代码的 MIT 授权不单独授予这些图像的使用权。如需独立复用图片，请先确认相应授权。

按键和节拍提示音由 [sounds.gd](client/arcade/sounds.gd) 合成。另有随项目提供的倒计时提示音，无需另装音效包。

## 引擎与安装包

[Godot Engine](https://godotengine.org/) 由使用者另行安装。源码仓库未附带引擎二进制。公开版 Android 构建使用 Godot 导出模板。在公开版「关于与许可」可离线查看[本项目许可](client/art/MIT.txt)、两款字体的许可，以及通过 [Engine 单例](https://docs.godotengine.org/en/stable/classes/class_engine.html) 提取的引擎许可、第三方组件版权和许可全文。自行导出和分发游戏时，请参考 [Godot 的许可说明](https://docs.godotengine.org/en/stable/about/complying_with_licenses.html) 和[引擎许可](https://godotengine.org/license/)，并核对实际包含的字体、图片和第三方组件。


GitHub Release 1.5.0 提供的统一版另附[许可与致谢](https://github.com/Nore07/DoublePlayerGames/releases/download/v1.5.0/DoublePlayerGames-1.5.0-NOTICES.txt)。其中远程联机、账号与应用内更新等未公开模块不在本仓库 MIT 许可范围内。
