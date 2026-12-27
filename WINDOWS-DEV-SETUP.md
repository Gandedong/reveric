# Reveric 0.15.0 Windows 开发版安装与运行说明

将完整项目复制到另一台 Windows x64 电脑时，保留 [run-windows.cmd](run-windows.cmd)、[.fvmrc](.fvmrc)、`pubspec.lock`、`third/` 和 `tools/dsh-reveric-bridge/`。如果原电脑已经成功构建，可一并复制下文列出的原生依赖缓存。

## 独立数据副本说明

0.15.0 沿用 0.11.2 的 Debug 应用 ID `ai.reveric.debug.0.11.2`，原有作品和媒体无需搬迁。首次启动前请从托盘退出旧版并备份数据。主库在启动时升级，作品库在打开时升级。回退到旧版时请同时恢复升级前的数据副本。

- **0.15.0 Debug 数据根目录**：`%APPDATA%\ai.reveric.debug.0.11.2\Reveric`
  - 主库：`%APPDATA%\ai.reveric.debug.0.11.2\Reveric\reveric.sqlite`（schema v12）
  - 作品内容库：`%APPDATA%\ai.reveric.debug.0.11.2\Reveric\novel_workspaces\*.sqlite`（schema v5）
  - 可写媒体工作区：`%APPDATA%\ai.reveric.debug.0.11.2\Reveric\file_workspaces\`
- **0.10.5 Debug 原始数据目录**：`%APPDATA%\ai.reveric.debug\Reveric`（旧作品库保持原样）
- **DSH 调试描述文件**：0.15.0 启动后同时写入自身 `debug\control.json` 并同步 `%APPDATA%\ai.reveric.debug\Reveric\debug\control.json` 的端口与 token，供 DSH `dsh-reveric-bridge` 自动连接。

已在使用团队分支的同事可以关闭 Reveric，在项目目录执行 `git pull --ff-only`，再运行原来的 `run-windows.cmd`。如果当前分支不是 `unstable`，先切换到 `unstable`。

只在旧目录存有作品的同事，请先完全退出应用，将旧目录中的作品数据、数据库和媒体复制到**尚不存在**的新版数据目录，保留原目录。不要用旧目录覆盖已有新版数据。使用自定义媒体目录的同事还需核对自己的媒体路径。

## 工具链版本

- Flutter：`.fvmrc` 固定提交 `12464d4ba645f63986454050241207ee4720a079`（通过 FVM 管理）
- Rust：`1.99.1`（FJS 原生库）与 `1.97.1`（`super_native_extensions` 覆盖）
- Visual Studio 2022 Build Tools（MSVC v143、Windows SDK、CMake、ATL）
- Python 3（确保命令行可运行 `python`），供 Windows 构建准备深度估计 SDK。

## 新电脑安装顺序

### 1. 安装系统工具

安装 Git、FVM、Rustup 和 Visual Studio 的“使用 C++ 的桌面开发”工作负载，勾选 ATL，并开启 Windows 开发人员模式。重新打开 PowerShell，进入包含 `.fvmrc` 和 `run-windows.cmd` 的项目根目录。

### 2. 安装项目锁定的 SDK 和依赖

```powershell
$env:Path = "$env:LOCALAPPDATA\FVM\fvm;$env:USERPROFILE\.cargo\bin;$env:Path"

fvm install --skip-pub-get
fvm use --skip-pub-get
fvm flutter --version

rustup toolchain install 1.99.1 --profile minimal
rustup toolchain install 1.97.1 --profile minimal

fvm flutter doctor -v
fvm flutter devices
fvm flutter pub get
```

确认 `fvm flutter --version` 显示的 Framework revision 以 `12464d4ba6` 开头，`doctor` 的 Windows 和 Visual Studio 项通过，`devices` 列出了 Windows。[Flutter Windows 环境验证](https://docs.flutter.dev/platform-integration/windows/setup)

### 3. 为剪贴板插件指定 Rust 1.97.1

等 `fvm flutter pub get` 成功后，在项目根目录执行以下命令。覆盖设置只对插件的缓存目录生效，可避免 Windows 构建下载插件为其他平台声明的 Rust 目标。

```powershell
$config = Get-Content -Raw '.dart_tool\package_config.json' | ConvertFrom-Json
$plugin = $config.packages | Where-Object name -eq 'super_native_extensions'
$pluginRust = Join-Path ([uri]$plugin.rootUri).LocalPath 'rust'
rustup override set 1.97.1 --path $pluginRust
```

## 原生依赖缓存路径

| 项目内相对路径 | 用途 |
| --- | --- |
| `third/depth-native/Binaries/windows-x64/` | 通过校验的 ONNX Runtime SDK，缺失时 CMake 会触发源码构建 |
| `build/windows/x64/plugins/ffmpeg_kit_flutter_new/ffmpeg-kit/` | FFmpegKit `8.1.2 full-gpl` |
| `third/fvp/windows/mdk-sdk-windows-x64-vs2026.7z` | 视频播放插件 MDK SDK `0.39.0` |

## 启动方式

双击 [run-windows.cmd](run-windows.cmd)，或在项目根目录执行：

```powershell
.\run-windows.cmd
```
