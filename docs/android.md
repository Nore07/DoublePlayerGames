# Android 安装与源码构建

[项目首页](../README.md) · [下载 1.5.0](https://github.com/Nore07/DoublePlayerGames/releases/tag/v1.5.0) · [联机排查](../SUPPORT.md)

## 安装统一版

从发布页下载 `DoublePlayerGames-1.5.0.apk` 和同名的 `.apk.sha256` 文件。两部手机使用相同版本。首次安装时如果系统询问安装来源，请确认文件来源后仅为本次安装授权。

| 项目 | 1.5.0 统一版 APK |
| --- | --- |
| 应用 ID | `com.nore07.partytable` |
| 版本 | 1.5.0，版本号 10 |
| 系统与架构 | Android 7.0（API 24）及以上，`arm64-v8a` |
| 文件大小 | 55,869,934 字节 |
| APK 的 SHA-256 | `9dbaaa86be4b653c3893ca90cbb5485db774fa83f6bd25cd03ec73ccc3fed016` |
| 签名证书的 SHA-256 | `2cbc675c8d5be8b5d2ec57b68b1b9a8650959c10e786edcffbeb28d318295c64` |

统一版沿用此前常规版的调试签名，请从本项目发布页或应用内更新渠道获取文件。它声明联网、查看网络状态和请求安装应用三项权限。更新安装仍需由你在系统中确认。游客的游戏资料保存在本机，检查版本、下载安装包会访问更新服务。只想在局域网游玩时，两台手机连接同一个热点或 Wi-Fi 即可。

- 常规版用户可从应用内检查更新，也可用相同签名的完整 APK 覆盖安装。1.5.0 的更新入口在「我的资料」。
- 从 0.1.0-beta.1 局域网版转到统一版时，直接安装即可。两者的应用 ID 不同，旧版不会被覆盖，昵称也需要重新填写。旧版无法加入 1.5.0 的房间。
- GitHub 的 Source code 压缩包只包含公开局域网版的源码。它无法重建带账号联机和应用内更新的统一版。

### 检查下载文件

在 APK 和校验文件所在目录执行以下 PowerShell 命令。文件哈希还应与上表一致。

```powershell
$apk = "DoublePlayerGames-1.5.0.apk"
$expected = ((Get-Content -LiteralPath "$apk.sha256" -Raw) -split "\s+")[0]
$actual = (Get-FileHash -Algorithm SHA256 -LiteralPath $apk).Hash
if ($actual -ne $expected) { throw "校验失败，请重新下载" }
$actual
```

Linux 可执行 `sha256sum -c DoublePlayerGames-1.5.0.apk.sha256`。安装了 Android SDK Build Tools 的开发者还可以执行 `apksigner verify --verbose --print-certs DoublePlayerGames-1.5.0.apk`，将证书摘要与上表第二个哈希核对。

## 自行构建局域网版

公开版包名为 `io.github.nore07.doubleplayergames.lan`，使用 [Android 导出预设](../client/export_presets.cfg)。预设包含 `arm64-v8a`、`armeabi-v7a`、`x86_64` 三种架构，只声明联网与查看网络状态权限。与早期局域网版包名相同，签名不同时无法覆盖安装。需要保留旧版时，请给自己的构建使用其他应用 ID。

1. 准备 Godot 4.8 标准版及同版本导出模板、OpenJDK 17、Android SDK 和 Python 3。这里使用 SDK Platform 36、Build Tools 36.1.0 和 Python 3.11。打开 Godot 编辑器设置，填写本机 Java SDK 和 Android SDK 路径。确认命令行可运行 `java`、`javac`、`python` 与 `godot`。仅在桌面运行游戏可跳过这一节。
2. 在仓库根目录执行下面的命令。示例为 Windows PowerShell，其他系统将模板参数换为本机的 `4.8.stable/android_source.zip`。脚本只用 Python 标准库，会编译并测试 [局域网插件](../android/src)，生成 `client/addons/lan_networks/lan-networks.aar`。

```powershell
$template = Join-Path $env:APPDATA "Godot/export_templates/4.8.stable/android_source.zip"
python android/build.py $template
godot --headless --path client --import
```

3. 在 Godot 中打开 [client/project.godot](../client/project.godot)，确认已启用 `LAN Networks` 插件。使用「项目 → 安装 Android 构建模板」将 Gradle 工程安装到 `client/android/build`，保留预设的 Gradle 构建选项。首次构建时 Gradle 可能需要下载依赖。
4. 在「项目 → 导出」选择 Android，使用自己的调试密钥导出。也可以在已配置好模板和签名后，从仓库根目录运行以下命令。

```powershell
New-Item -ItemType Directory -Force -Path outputs | Out-Null
$dest = Join-Path (Get-Location) "outputs/DoublePlayerGames-LAN-1.5.0.apk"
godot --headless --path client --export-debug Android $dest
```

5. 将同一次构建的 APK 安装到两台测试机，分别验证热点与 Wi-Fi。不要提交构建目录、AAR、APK、密钥库、口令或个人导出配置。分发自己的版本时请使用自己的应用 ID 和签名，保留[许可声明](../THIRD_PARTY_NOTICES.md)。

## 实机验收

- 首次进入后设不同的中文昵称和头像，分别重启并检查本机资料。断开外网后验证同屏、单机练习和五局预览。
- 在两种网络中各交换一次房主。验证自动找房和手填房主 IP，检查双方头像、准备、倒计时、结算和重开。
- 画画猜词时确认只有画手能看到目标。聊天卡双方提交前，检查对方看不到未公开的内容。
- 短暂断网后在 60 秒内恢复，核对双方进度和计时。检查超时退出、主动退出和再次建房。
- 确认小屏设备上的软键盘、刘海和底部手势区域不遮挡按钮。电脑上的回环测试无法验证这些条件。
