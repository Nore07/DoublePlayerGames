# Android 测试包与本地构建

[返回首页](../README.md) · [连接排查](../SUPPORT.md) · [开发与测试](development.md)

## 安装与核对

从 [v0.1.0-beta.1 发布页](https://github.com/Nore07/DoublePlayerGames/releases/tag/v0.1.0-beta.1) 下载 `DoublePlayerGames-LAN-0.1.0-beta.1.apk` 和同名的 `.apk.sha256` 文件。在两台设备上安装同一版本。如果系统询问安装来源，请核对下载来源和校验值，仅为本次安装授权。GitHub 自动生成的 Source code 压缩包供开发者使用。

| 项目 | 测试版配置 |
| --- | --- |
| 应用名 | 双人游乐桌·局域网 |
| 应用 ID | `io.github.nore07.doubleplayergames.lan` |
| 版本 | `0.1.0-beta.1`，版本号 1 |
| 系统 | 最低 Android 7.0（API 24），目标 API 36 |
| 支持的 ABI | `arm64-v8a`、`armeabi-v7a`、`x86_64` |
| 权限 | `android.permission.INTERNET`，用于局域网内的 UDP 查询、应答和对局 |
| 证书 SHA-256 | `8e405e0982d13ca47093445a501f0b71ece57efe7fba8b7d46c2b65dde520177` |

APK 的 SHA-256 对应这一次发布的文件，证书指纹用来核对签名身份。Windows 可在下载目录使用 PowerShell 验证文件。

```powershell
$apk = "DoublePlayerGames-LAN-0.1.0-beta.1.apk"
$expected = ((Get-Content -LiteralPath "$apk.sha256" -Raw).Trim() -split "\s+")[0]
if ((Get-FileHash -LiteralPath $apk -Algorithm SHA256).Hash -ne $expected) {
    throw "校验失败，请重新下载"
}
```

Linux 可在同一目录执行 `sha256sum -c DoublePlayerGames-LAN-0.1.0-beta.1.apk.sha256`。有 Android SDK 的开发者还可以用 `apksigner verify --verbose --print-certs` 核对安装包。

## 自行构建

1. 按 [Godot 的 Android 导出指南](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html) 安装 Godot 4.8 标准版、对应导出模板、OpenJDK 17 和 Android SDK。此次构建使用 SDK Platform 36 与 Build Tools 36.1.0。
2. 在 Godot 编辑器设置中填写本机 JDK 和 Android SDK 位置。导入 [project.godot](../client/project.godot)，确认能运行大厅，按[测试指南](development.md)执行检查。
3. 打开「项目 → 导出」，选择已提交的 [Android 预设](../client/export_presets.cfg)。预设使用标准模板，排除测试脚本，并附带 MIT 和两份字体许可。若只做个人调试，可先用调试密钥导出。自行分发的构建应使用自己的应用 ID 和签名。
4. 发布构建使用自己的密钥库，把 `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`、`GODOT_ANDROID_KEYSTORE_RELEASE_USER` 和 `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD` 通过本机的秘密管理工具注入当前进程。请勿将值写入导出预设、脚本或提交记录。

在仓库根目录新建 `outputs` 目录后运行以下命令。请先确保 Godot 可执行文件在 PATH 中。

```sh
godot --headless --path client --import
godot --headless --path client --export-release Android ../outputs/DoublePlayerGames-LAN-0.1.0-beta.1.apk
```

导出路径以 `client/project.godot` 所在目录为基准。自行构建得到的 APK 可能与发布附件的校验值不同。不同签名不能直接覆盖更新同一应用 ID，请在调试时使用另一个应用 ID。

## 发布前的设备检查

- 两台手机分别安装、启动，确认应用名、图标、竖屏和「关于」页可见。保留签名密钥，以便之后用递增版本号验证覆盖升级。
- 在同一 Wi-Fi 下试一次，再用一部手机开热点、另一部连接。分别验证列表加入、手动地址、准备倒计时、胜负和再开换先。
- 检查昵称输入、键盘收起、方向键、长按蓄力、画布拖动、猜手视角及系统返回键。
- 局内短暂断开网络再恢复，观察原座位和进度。也检查超时或主动离开后能否重新建房。
- 核验包名、ABI、权限、签名与文件 SHA-256，核对待上传清单只含 APK 和校验文件。

当前测试版的自动化验证使用桌面 Godot、回环网络和从 APK 中提取的游戏资源。两部 Android 真机的热点互访、触控、系统键盘以及切到后台后的行为仍需实测。
