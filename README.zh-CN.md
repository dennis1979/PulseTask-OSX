# PulseTask — macOS Apple Silicon 任务管理器

[![Platform](https://img.shields.io/badge/Platform-macOS%2015.0%2B-000000?logo=apple)](https://www.apple.com/macos/)
[![Architecture](https://img.shields.io/badge/Arch-Apple%20Silicon%20(arm64)-3B82F6)](https://support.apple.com/zh-cn/116943)
[![Swift](https://img.shields.io/badge/Swift-6.0-F05138?logo=swift&logoColor=white)](https://www.swift.org/)
[![License](https://img.shields.io/badge/License-MIT-22C55E)](LICENSE)

[English](README.md) | [繁體中文](README.zh-TW.md) | 简体中文 | [日本語](README.ja.md)

**PulseTask** 是一款专为 **Apple Silicon (`arm64`)** 与 **macOS 15 (Sequoia)+** 打造的原生系统性能监控与任务管理器。设计灵感融合了 **Windows 11 任务管理器的高信息密度与热力图视觉**，并使用 **Swift 6、SwiftUI 与 AppKit** 原生开发，实现极低自身资源占用与完整的 macOS 生态体验。

---

## 核心特性

- **Apple Silicon 专属性能仪表板（Performance）**
  - **CPU 监控**：支持“总览”、“**性能核 (P-Core) / 能效核 (E-Core)** 分群曲线”与“**所有核心网格**”实时 60 秒波形图（通过 `host_processor_info` 与 `hw.perflevel*` 直接采集）。
  - **统一内存（Unified Memory）**：与系统活动监视器口径一致的内存组成条（`App`、`Wired`、`Compressed`、`Cached`、`Free`）、SSD 交换空间（`Swap`）追踪以及实时 **Memory Pressure（正常 / 警告 / 危急）** 指标。
  - **Apple GPU**：通过公开 `IOAccelerator` 与 `Metal` 接口获取实时 `Device`、`Renderer`、`Tiler` 利用率及 GPU 系统内存。
  - **磁盘（NVMe SSD）与网络**：实时读写吞吐量、IOPS、挂载卷剩余容量，以及各网络接口实时上下行速率（`getifaddrs`）。
  - **电源与散热**：电池电量、充电状态与 macOS `ThermalState` 散热压力监控，支持异常状态告警记录。
- **运行中应用程序架构识别（Apps）**
  - 列出所有运行中的应用，清晰标识 **Apple Silicon (`arm64`) 原生** 或 **Rosetta 2 (`x86_64`) 转译**，支持一键筛选 Rosetta 应用、快速切换窗口与在访达中显示。
- **Windows 风格进程热力图与系统控制 *（Direct 完整版）***
  - 自动将进程分组为 **应用程序 (Apps)**、**后台进程 (Background)** 与 **macOS 系统进程 (System)**，并将 Chrome、Xcode、Electron 等多进程 Helper 自动折叠归组于主应用下。
  - 黄／橙／红半透明热力图底色，一眼识别高 CPU%、高物理内存占用（`ri_phys_footprint`）与高磁盘读写进程。
  - 完整右键与工具栏操作：**结束任务 (`SIGTERM`)**、**强制退出 (`SIGKILL`)**、**挂起 / 恢复**、复制路径与 PID、在访达中显示。
  - **Process Inspector 检查面板**：按需查看单个进程的启动参数（`KERN_PROCARGS2`）、打开的文件（`PROC_PIDFDVNODEPATHINFO`）与 TCP/UDP 网络连接（`PROC_PIDFDSOCKETINFO`）。
  - 集成 **详细信息 (Details)**、**用户 (Users)**、**启动项 (Startup)** 与 **`launchd` 服务 (Services)** 标签页。
- **原生 macOS 生态延伸**
  - 可自定义显示指标（CPU / 内存 / GPU / 网速）的 **菜单栏实时监控** 与毛玻璃弹出仪表板。
  - **WidgetKit 桌面小组件**（支持小尺寸与中尺寸）。
  - **精简模式 (`⌘M`)**、**始终置顶 (`⌘⇧T`)**、**暂停更新 (`⌘P`)**、原生 **设置窗口 (`⌘,`)**，完整支持 **英文（默认）**、**繁體中文 (`zh-Hant`)**、**简体中文 (`zh-Hans`)**、**日本語 (`ja`)** 四语系自动检测系统切换。

---

## 双轨发行架构（Mac App Store & 官网 Direct 版）

由于上架 Mac App Store 强制启用 **App Sandbox**（会限制跨进程 `libproc` 查询与 `kill` 终止其他进程），本项目采用 **Xcode Target 级别的依赖隔离**，共用 90% 代码并编译出两个完全独立的发行版本：

| Xcode Target | App Sandbox | 发行渠道 | 链接包与隔离说明 |
| :--- | :---: | :--- | :--- |
| **`PulseTask-MAS`** | `true`（启用） | Mac App Store | 仅链接 `AppleSiliconTelemetry` + `TaskManagerUI` + `PulseTaskWidgets-MAS`（二进制文件**零** `libproc` / `kill` / `launchctl` 符号） |
| **`PulseTask-Direct`** | `false`（停用） | 官网 / DMG / Homebrew | 完整链接 `AppleSiliconTelemetry` + `DirectProcessEngine` + `TaskManagerUI` + `PulseTaskWidgets-Direct` |

### 项目目录结构

```text
PulseTask-OSX/
├── project.yml                         # XcodeGen 项目定义（arm64, macOS 15+, Swift 6）
├── PulseTask.xcodeproj/                # 包含 MAS、Direct 与 WidgetKit Targets 的 Xcode 项目
├── App/
│   ├── Shared/                         # 共用窗口、MenuBarExtra、设置页、App Icon、四语系词库
│   ├── MAS/                            # App Store 版入口、Sandbox Entitlements、PrivacyInfo.xcprivacy
│   ├── Direct/                         # 官网完整版入口与非沙盒 Entitlements
│   └── Widgets/                        # WidgetKit 桌面小组件（Small / Medium）
├── Packages/
│   ├── AppleSiliconTelemetry/          # 沙盒安全底层采集核心（Mach / IOKit / Metal）与单元测试
│   ├── DirectProcessEngine/            # 非沙盒 libproc、Process Inspector、启动项与 launchd 引擎与测试
│   └── TaskManagerUI/                  # 共用 SwiftUI 界面、Canvas 实时图表、热力图与状态管理
└── Docs/
    └── architecture.md                 # 系统架构说明
```

---

## 系统要求

- **硬件**：Apple Silicon Mac（`M1` / `M2` / `M3` / `M4` 或更新芯片）
- **操作系统**：macOS 15.0 (Sequoia) 及以上
- **开发环境**：Xcode 16+（Swift 6.0+）
- **可选工具**：[`xcodegen`](https://github.com/yonaskolb/XcodeGen)（仅在修改 `project.yml` 时需要）

---

## 快速开始

### 克隆项目并使用 Xcode 打开

```bash
git clone git@github.com:dennis1979/PulseTask-OSX.git
cd PulseTask-OSX
open PulseTask.xcodeproj
```

在 Xcode 左上方 Scheme 菜单中切换 **`PulseTask-MAS`** 或 **`PulseTask-Direct`**，按下 **`⌘R`** 即可编译运行。

### 命令行构建与测试

```bash
# 修改 project.yml 后重新生成 PulseTask.xcodeproj
xcodegen generate

# 运行单元测试（Swift Testing）
swift test --package-path Packages/AppleSiliconTelemetry
swift test --package-path Packages/DirectProcessEngine

# 构建 Mac App Store（沙盒版）Target
xcodebuild -project PulseTask.xcodeproj -scheme PulseTask-MAS -configuration Debug build

# 构建官网完整版（Direct Edition）Target
xcodebuild -project PulseTask.xcodeproj -scheme PulseTask-Direct -configuration Debug build
```

---

## 快捷键一览

| 快捷键 | 功能 |
| :--- | :--- |
| `⌘P` | 暂停 / 恢复实时数据更新 |
| `⌘⇧T` | 切换“始终置顶”悬浮窗口 |
| `⌘M` | 切换“精简模式 / 完整模式” |
| `⌘,` | 打开设置窗口（更新频率、外观主题、语言、菜单栏指标、异常告警） |

---

## 开源协议

本项目采用 **MIT 协议** 开源，详见 [LICENSE](LICENSE)。
