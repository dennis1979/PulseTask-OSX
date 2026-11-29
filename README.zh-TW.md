# PulseTask — macOS Apple Silicon 工作管理員

[![Platform](https://img.shields.io/badge/Platform-macOS%2015.0%2B-000000?logo=apple)](https://www.apple.com/macos/)
[![Architecture](https://img.shields.io/badge/Arch-Apple%20Silicon%20(arm64)-3B82F6)](https://support.apple.com/zh-tw/116943)
[![Swift](https://img.shields.io/badge/Swift-6.0-F05138?logo=swift&logoColor=white)](https://www.swift.org/)
[![License](https://img.shields.io/badge/License-MIT-22C55E)](LICENSE)

[English](README.md) | 繁體中文 | [简体中文](README.zh-CN.md) | [日本語](README.ja.md)

**PulseTask** 是一款專為 **Apple Silicon (`arm64`)** 與 **macOS 15 (Sequoia)+** 打造的原生系統效能監控與工作管理員。設計靈感結合了 **Windows 11 工作管理員的高資訊密度與熱力圖視覺**，並使用 **Swift 6、SwiftUI 與 AppKit** 原生開發，達成極低自身資源佔用與完整的 macOS 生態整合。

---

## 核心特色

- **Apple Silicon 專屬效能儀表板（Performance）**
  - **CPU 監控**：支援「總覽」、「**效能核心 (P-Core) / 節能核心 (E-Core)** 分群曲線」與「**全核心網格**」即時 60 秒波形圖（透過 `host_processor_info` 與 `hw.perflevel*` 直接採集）。
  - **統一記憶體（Unified Memory）**：與系統活動監視器公式一致的記憶體組成條（`App`、`Wired`、`Compressed`、`Cached`、`Free`）、SSD `Swap` 追蹤與即時 **Memory Pressure（正常 / 警告 / 危險）** 指標。
  - **Apple GPU**：透過公開 `IOAccelerator` 與 `Metal` 介面讀取即時 `Device`、`Renderer`、`Tiler` 利用率與 GPU 系統記憶體。
  - **磁碟（NVMe SSD）與網路**：即時讀寫吞吐量、IOPS、掛載卷宗剩餘容量，以及各網路介面即時上下行速率（`getifaddrs`）。
  - **電源與散熱**：電池電量、充電狀態與 macOS `ThermalState` 散熱壓力監控，支援異常狀態告警紀錄。
- **執行中應用程式架構識別（Apps）**
  - 列出所有執行中 App，清楚標示 **Apple Silicon (`arm64`) 原生** 或 **Rosetta 2 (`x86_64`) 轉譯**，支援一鍵篩選 Rosetta App、快速切換視窗與在 Finder 中顯示。
- **Windows 風格處理程序熱力圖與系統控制 *（Direct 完整版）***
  - 自動將程序分類為 **應用程式 (Apps)**、**背景處理程序 (Background)** 與 **macOS 系統程序 (System)**，並將 Chrome、Xcode、Electron 等多程序 Helper 自動折疊歸組於主 App 下。
  - 黃／橘／紅半透明熱力圖底色，一眼辨識高 CPU%、高實體記憶體佔用（`ri_phys_footprint`）與高磁碟讀寫程序。
  - 完整右鍵與工具列操作：**結束工作 (`SIGTERM`)**、**強制結束 (`SIGKILL`)**、**暫停 / 繼續**、複製路徑與 PID、於 Finder 顯示。
  - **Process Inspector 檢測面板**：按需檢視單一程序的啟動參數（`KERN_PROCARGS2`）、開啟檔案（`PROC_PIDFDVNODEPATHINFO`）與 TCP/UDP 網路連線（`PROC_PIDFDSOCKETINFO`）。
  - 整合 **詳細資料 (Details)**、**使用者 (Users)**、**啟動項目 (Startup)** 與 **`launchd` 服務 (Services)** 分頁。
- **原生 macOS 體驗延伸**
  - 可自訂顯示指標（CPU / RAM / GPU / 網速）的 **Menu Bar 即時監控** 與毛玻璃彈出儀表板。
  - **WidgetKit 桌面小工具**（支援 Small 與 Medium 雙尺寸）。
  - **精簡模式 (`⌘M`)**、**永遠在最上層 (`⌘⇧T`)**、**暫停更新 (`⌘P`)**、原生 **設定視窗 (`⌘,`)**，完整支援 **英文（預設）**、**繁體中文 (`zh-Hant`)**、**簡體中文 (`zh-Hans`)**、**日文 (`ja`)** 四語系自動偵測系統切換。

---

## 雙軌發行架構（Mac App Store & 官網 Direct 版）

由於上架 Mac App Store 強制啟用 **App Sandbox**（會限制跨程序 `libproc` 查詢與 `kill` 終止其他程序），本專案採用 **Xcode Target 級別的相依隔離**，共用 90% 程式碼並編譯出兩個完全獨立的發行版本：

| Xcode Target | App Sandbox | 發行通道 | 連結套件與隔離說明 |
| :--- | :---: | :--- | :--- |
| **`PulseTask-MAS`** | `true`（啟用） | Mac App Store | 僅連結 `AppleSiliconTelemetry` + `TaskManagerUI` + `PulseTaskWidgets-MAS`（二進位檔**零** `libproc` / `kill` / `launchctl` 符號） |
| **`PulseTask-Direct`** | `false`（停用） | 官網 / DMG / Homebrew | 完整連結 `AppleSiliconTelemetry` + `DirectProcessEngine` + `TaskManagerUI` + `PulseTaskWidgets-Direct` |

### 專案目錄結構

```text
PulseTask-OSX/
├── project.yml                         # XcodeGen 專案定義（arm64, macOS 15+, Swift 6）
├── PulseTask.xcodeproj/                # 含 MAS、Direct 與 WidgetKit Targets 的 Xcode 專案
├── App/
│   ├── Shared/                         # 共用視窗、MenuBarExtra、設定頁、App Icon、繁中語系檔
│   ├── MAS/                            # App Store 版入口、Sandbox Entitlements、PrivacyInfo.xcprivacy
│   ├── Direct/                         # 官網完整版入口與非沙盒 Entitlements
│   └── Widgets/                        # WidgetKit 桌面小工具（Small / Medium）
├── Packages/
│   ├── AppleSiliconTelemetry/          # 沙盒安全底層採集核心（Mach / IOKit / Metal）與單元測試
│   ├── DirectProcessEngine/            # 非沙盒 libproc、Process Inspector、啟動項與 launchd 引擎與測試
│   └── TaskManagerUI/                  # 共用 SwiftUI 介面、Canvas 即時圖表、熱力圖與狀態管理
└── Docs/
    └── architecture.md                 # 系統架構文件
```

---

## 系統需求

- **硬體**：Apple Silicon Mac（`M1` / `M2` / `M3` / `M4` 或更新晶片）
- **作業系統**：macOS 15.0 (Sequoia) 以上
- **開發環境**：Xcode 16+（Swift 6.0+）
- **選配工具**：[`xcodegen`](https://github.com/yonaskolb/XcodeGen)（僅在修改 `project.yml` 時需要）

---

## 快速開始

### 複製專案並以 Xcode 開啟

```bash
git clone git@github.com:dennis1979/PulseTask-OSX.git
cd PulseTask-OSX
open PulseTask.xcodeproj
```

於 Xcode 左上方 Scheme 選單切換 **`PulseTask-MAS`** 或 **`PulseTask-Direct`**，按下 **`⌘R`** 即可編譯執行。

### 命令列建置與測試

```bash
# 修改 project.yml 後重新產生 PulseTask.xcodeproj
xcodegen generate

# 執行單元測試（Swift Testing）
swift test --package-path Packages/AppleSiliconTelemetry
swift test --package-path Packages/DirectProcessEngine

# 編譯 Mac App Store（沙盒版）Target
xcodebuild -project PulseTask.xcodeproj -scheme PulseTask-MAS -configuration Debug build

# 編譯官網完整版（Direct Edition）Target
xcodebuild -project PulseTask.xcodeproj -scheme PulseTask-Direct -configuration Debug build
```

---

## 快捷鍵一覽

| 快捷鍵 | 功能 |
| :--- | :--- |
| `⌘P` | 暫停 / 恢復即時數據更新 |
| `⌘⇧T` | 切換「永遠在最上層」浮動視窗 |
| `⌘M` | 切換「精簡模式 / 完整模式」 |
| `⌘,` | 開啟設定視窗（更新頻率、外觀主題、選單列指標、異常告警） |

---

## 授權條款

本專案採用 **MIT 授權條款**，詳見 [LICENSE](LICENSE)。
