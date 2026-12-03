# PulseTask — macOS Apple Silicon 任务管理器

[![Release](https://img.shields.io/github/v/release/dennis1979/PulseTask-OSX?include_prereleases&color=2563EB)](https://github.com/dennis1979/PulseTask-OSX/releases)
[![Platform](https://img.shields.io/badge/Platform-macOS%2015.0%2B-000000?logo=apple)](https://www.apple.com/macos/)
[![Architecture](https://img.shields.io/badge/Arch-Apple%20Silicon%20(arm64)-3B82F6)](https://support.apple.com/zh-cn/116943)
[![Swift](https://img.shields.io/badge/Swift-6.0-F05138?logo=swift&logoColor=white)](https://www.swift.org/)
[![License](https://img.shields.io/badge/License-MIT-22C55E)](LICENSE)
[![Ko-fi](https://img.shields.io/badge/Support%20on-Ko--fi-FF5E5B?logo=ko-fi&logoColor=white)](https://ko-fi.com/lunarkrun)

[English](README.md) | [繁體中文](README.zh-TW.md) | 简体中文 | [日本語](README.ja.md)

**PulseTask** 是一款专为 **Apple Silicon (`arm64`)** 与 **macOS 15 (Sequoia)+** 打造的原生系统性能监控与任务管理器。设计融合了 **Windows 11 任务管理器的高信息密度与热力图视觉**，并使用 **Swift 6、SwiftUI 与 AppKit** 原生开发。

本软件统一通过 **[GitHub Releases](https://github.com/dennis1979/PulseTask-OSX/releases)** 开源发行，开箱即提供不受沙盒限制的完整进程热力图、结束任务与系统服务管理功能。

<p align="center">
  <img src="Docs/screenshots/performance-dashboard.png" alt="PulseTask Apple Silicon 性能仪表板" width="100%">
</p>

---

## 界面预览

<table>
  <tr>
    <td align="center" width="54%">
      <img src="Docs/screenshots/processes-heatmap.png" alt="PulseTask 进程热力图">
      <br>
      <sub><b>进程热力图</b> — 应用／后台分组、Apple 与 Rosetta 标识、CPU／内存／磁盘热力图</sub>
    </td>
    <td align="center" width="46%">
      <img src="Docs/screenshots/floating-and-compact.png" alt="PulseTask 菜单栏实时监控与悬浮／精简模式">
      <br>
      <sub><b>菜单栏与伴随模式</b> — 菜单栏实时指标、性能悬浮模式（<code>⌘M</code>）、精简应用模式（<code>⌘⌥M</code>）</sub>
    </td>
  </tr>
</table>

---

## 下载与安装

### 方式一：通过 Homebrew 安装（推荐）

```bash
# 订阅 Tap 并安装
brew tap dennis1979/pulsetask https://github.com/dennis1979/PulseTask-OSX.git
brew install --cask dennis1979/pulsetask/pulsetask
```

其他常用 Homebrew 管理命令：
```bash
# 升级至最新版本
brew upgrade --cask dennis1979/pulsetask/pulsetask

# 查看当前版本与 Cask 信息
brew info --cask dennis1979/pulsetask/pulsetask

# 强制重新下载并覆盖安装
brew reinstall --cask dennis1979/pulsetask/pulsetask

# 卸载应用（保留个人偏好设置）
brew uninstall --cask dennis1979/pulsetask/pulsetask

# 彻底卸载（同时清除偏好设置与 Widget 数据）
brew uninstall --cask --zap dennis1979/pulsetask/pulsetask

# 取消订阅此 Tap 仓库
brew untap dennis1979/pulsetask
```

### 方式二：手动下载（GitHub Releases）

1. 前往 **[GitHub Releases](https://github.com/dennis1979/PulseTask-OSX/releases)** 下载最新版 **`PulseTask-<version>-arm64.dmg`**（或 `.zip`）。
2. 打开 `.dmg` 并将 **`PulseTask.app`** 拖入 **`应用程序 (Applications)`** 文件夹。
3. 直接打开 **PulseTask** 即可使用 —— 官方发行版已完成 **Apple Developer ID 签名与 Apple 公证（Notarized）**。

---

## 核心特性

- **Apple Silicon 专属性能仪表板（Performance）**
  - **CPU 监控**：支持“总览”、“**性能核 (P-Core) / 能效核 (E-Core)** 分群曲线”与“**所有核心网格**”实时 60 秒波形图。
  - **统一内存（Unified Memory）**：内存组成条（`App`、`Wired`、`Compressed`、`Cached`、`Free`）、SSD `Swap` 追踪与实时 **Memory Pressure（正常 / 警告 / 危急）**。
  - **Apple GPU**：通过 `IOAccelerator` 与 `Metal` 实时读取 `Device`、`Renderer`、`Tiler` 利用率及 GPU 系统内存。
  - **磁盘（NVMe SSD）与网络**：实时读写吞吐量、IOPS、卷容量与各网络接口速率。
  - **仿 Windows 双击悬浮模式**：在性能页任意图表上**双击**即可无动画瞬间切换为 **性能悬浮模式**（再次双击还原）。
- **Windows 风格进程热力图与系统控制**
  - 自动分组为 **应用程序 (Apps)**、**后台进程** 与 **macOS 系统进程**，多进程 Helper 自动折叠归组。
  - 黄／橙／红半透明热力图底色，支持 **结束任务 (`SIGTERM`)**、**强制退出 (`SIGKILL`)**、**挂起 / 恢复**。
  - **Process Inspector**：按需查看启动参数、打开的文件与 TCP/UDP 网络连接。
  - 集成 **运行中应用（`Apple` / `Rosetta 2`）**、**详细信息**、**用户**、**启动项** 与 **`launchd` 服务** 标签页。
- **原生体验与四语系支持**
  - 顶部 **菜单栏实时监控**（点击直接唤起或打开主界面）。
  - **WidgetKit 桌面小组件**（Small / Medium）。
  - 完整支持 **英文（默认）**、**繁體中文 (`zh-Hant`)**、**简体中文 (`zh-Hans`)**、**日本語 (`ja`)** 自动检测系统语言切换。

---

## 本地构建与 GitHub Actions 自动发版

```bash
git clone git@github.com:dennis1979/PulseTask-OSX.git
cd PulseTask-OSX

# 运行单元测试
swift test --package-path Packages/AppleSiliconTelemetry
swift test --package-path Packages/DirectProcessEngine

# 本地打包 Release .dmg 与 .zip（输出至 dist/）
./scripts/build-release.sh 0.2.0 1

# 推送 Tag 触发 GitHub Actions 自动发布 Release
git tag v0.2.0
git push origin v0.2.0
```

---

## 赞助支持

PulseTask 为完全免费的开源项目。如果这款工具对你的日常工作有所帮助，欢迎通过 Ko-fi 请我喝杯咖啡，支持后续功能更新与维护：

[![在 Ko-fi 上赞助 PulseTask](https://img.shields.io/badge/Support%20on-Ko--fi-FF5E5B?style=for-the-badge&logo=ko-fi&logoColor=white)](https://ko-fi.com/lunarkrun)

---

## 开源协议

本项目采用 **MIT 协议** 开源，详见 [LICENSE](LICENSE)。
