# PulseTask — macOS Apple Silicon 工作管理員

[![Release](https://img.shields.io/github/v/release/dennis1979/PulseTask-OSX?include_prereleases&color=2563EB)](https://github.com/dennis1979/PulseTask-OSX/releases)
[![Platform](https://img.shields.io/badge/Platform-macOS%2015.0%2B-000000?logo=apple)](https://www.apple.com/macos/)
[![Architecture](https://img.shields.io/badge/Arch-Apple%20Silicon%20(arm64)-3B82F6)](https://support.apple.com/zh-tw/116943)
[![Swift](https://img.shields.io/badge/Swift-6.0-F05138?logo=swift&logoColor=white)](https://www.swift.org/)
[![License](https://img.shields.io/badge/License-MIT-22C55E)](LICENSE)
[![Ko-fi](https://img.shields.io/badge/Support%20on-Ko--fi-FF5E5B?logo=ko-fi&logoColor=white)](https://ko-fi.com/lunarkrun)

[English](README.md) | 繁體中文 | [简体中文](README.zh-CN.md) | [日本語](README.ja.md)

**PulseTask** 是一款專為 **Apple Silicon (`arm64`)** 與 **macOS 15 (Sequoia)+** 打造的原生系統效能監控與工作管理員。設計結合了 **Windows 11 工作管理員的高資訊密度與熱力圖視覺**，並使用 **Swift 6、SwiftUI 與 AppKit** 原生開發。

本軟體統一透過 **[GitHub Releases](https://github.com/dennis1979/PulseTask-OSX/releases)** 免費開源發行，讓每位使用者開箱即享有不受沙盒限制的完整處理程序熱力圖、結束工作與系統服務管理功能。

<p align="center">
  <img src="Docs/screenshots/performance-dashboard.png" alt="PulseTask Apple Silicon 效能儀表板" width="100%">
</p>

---

## 介面預覽

<table>
  <tr>
    <td align="center" width="54%">
      <img src="Docs/screenshots/processes-heatmap.png" alt="PulseTask 處理程序熱力圖">
      <br>
      <sub><b>處理程序熱力圖</b> — 應用程式／背景分組、Apple 與 Rosetta 標示、CPU／記憶體／磁碟熱力圖</sub>
    </td>
    <td align="center" width="46%">
      <img src="Docs/screenshots/floating-and-compact.png" alt="PulseTask 選單列即時監控與懸浮／精簡模式">
      <br>
      <sub><b>選單列與伴隨模式</b> — 選單列即時指標、效能懸浮模式（<code>⌘M</code>）、精簡應用程式模式（<code>⌘⌥M</code>）</sub>
    </td>
  </tr>
</table>

---

## 下載與安裝

### 方式一：透過 Homebrew 安裝（推薦）

```bash
# 訂閱 Tap 並安裝
brew tap dennis1979/pulsetask https://github.com/dennis1979/PulseTask-OSX.git
brew install --cask dennis1979/pulsetask/pulsetask
```

其他常用 Homebrew 管理指令：
```bash
# 升級至最新版本
brew upgrade --cask dennis1979/pulsetask/pulsetask

# 查看目前版本與 Cask 詳細資訊
brew info --cask dennis1979/pulsetask/pulsetask

# 強制重新下載並覆蓋安裝
brew reinstall --cask dennis1979/pulsetask/pulsetask

# 移除應用程式（保留個人偏好設定）
brew uninstall --cask dennis1979/pulsetask/pulsetask

# 徹底移除（連同偏好設定與 Widget 資料一併清除）
brew uninstall --cask --zap dennis1979/pulsetask/pulsetask

# 取消訂閱此 Tap 倉庫
brew untap dennis1979/pulsetask
```

### 方式二：手動下載（GitHub Releases）

1. 前往 **[GitHub Releases](https://github.com/dennis1979/PulseTask-OSX/releases)** 下載最新版 **`PulseTask-<version>-arm64.dmg`**（或 `.zip`）。
2. 開啟 `.dmg` 並將 **`PulseTask.app`** 拖曳至 **`應用程式 (Applications)`** 資料夾。
3. 直接開啟 **PulseTask** 即可使用 —— 官方發行版已完成 **Apple Developer ID 簽章與 Apple 公證（Notarized）**。

---

## 核心特色

- **Apple Silicon 專屬效能儀表板（Performance）**
  - **CPU 監控**：支援「總覽」、「**效能核心 (P-Core) / 節能核心 (E-Core)** 分群曲線」與「**所有核心網格**」即時 60 秒波形圖（透過 `host_processor_info` 與 `hw.perflevel*` 直接採集）。
  - **統一記憶體（Unified Memory）**：與系統活動監視器公式一致的記憶體組成條（`App`、`Wired`、`Compressed`、`Cached`、`Free`）、SSD `Swap` 追蹤與即時 **Memory Pressure（正常 / 警告 / 危急）**。
  - **Apple GPU**：透過 `IOAccelerator` 與 `Metal` 讀取即時 `Device`、`Renderer`、`Tiler` 利用率與 GPU 系統記憶體。
  - **磁碟（NVMe SSD）與網路**：即時讀寫吞吐量、IOPS、掛載卷宗剩餘容量與各網路介面上下行速率（`getifaddrs`）。
  - **電源與散熱**：電池電量、充電狀態與 `ThermalState` 監控與異常告警紀錄。
  - **仿 Windows 雙擊懸浮模式**：在效能頁任一圖表上**點兩下**，立即無動畫瞬間切換為精簡的 **效能懸浮模式**（再點兩下立即還原完整視窗）。
- **Windows 風格處理程序熱力圖與系統控制**
  - 自動將程序分類為 **應用程式 (Apps)**、**背景處理程序** 與 **macOS 系統程序**，並將 Chrome、Xcode、Electron 等多程序 Helper 自動折疊於主 App 下。
  - 黃／橘／紅半透明熱力圖底色，一眼辨識高 CPU%、高實體記憶體（`ri_phys_footprint`）與高磁碟讀寫程序。
  - 完整右鍵與工具列操作：**結束工作 (`SIGTERM`)**、**強制結束 (`SIGKILL`)**、**暫停 / 繼續**、複製路徑與 PID、於 Finder 顯示。
  - **Process Inspector 檢測面板**：按需檢視單一程序的啟動參數（`KERN_PROCARGS2`）、開啟檔案（`PROC_PIDFDVNODEPATHINFO`）與 TCP/UDP 網路連線（`PROC_PIDFDSOCKETINFO`）。
  - 整合 **執行中應用程式（`Apple` / `Rosetta 2` 標示）**、**詳細資料 (Details)**、**使用者 (Users)**、**啟動項目 (Startup)** 與 **`launchd` 服務 (Services)** 分頁。
- **原生 macOS 體驗與四語系支援**
  - 頂部 **Menu Bar 即時監控**（點選直接喚起或開啟主視窗）。
  - **WidgetKit 桌面小工具**（支援 Small 與 Medium 雙尺寸）。
  - **效能懸浮模式 (`⌘M`)**、**精簡應用程式模式 (`⌘⌥M`)**、**永遠在最上層 (`⌘⇧T`，預設關閉)**、**暫停更新 (`⌘P`)**、原生 **設定視窗 (`⌘,`)**。
  - 完整支援 **英文（預設）**、**繁體中文 (`zh-Hant`)**、**簡體中文 (`zh-Hans`)**、**日文 (`ja`)** 自動偵測系統語言切換。

---

## 專案目錄結構

```text
PulseTask-OSX/
├── .github/workflows/
│   ├── ci.yml                          # macOS 15 自動單元測試與 Release 編譯檢查
│   └── release.yml                     # 推送 v* Tag 自動打包並發布 GitHub Release（DMG / ZIP / SHA256）
├── scripts/
│   └── build-release.sh                # 本地與 CI 共用 Release 打包腳本
├── project.yml                         # XcodeGen 專案定義（arm64, macOS 15+, Swift 6）
├── PulseTask.xcodeproj/                # Xcode 專案（PulseTask + PulseTaskWidgets）
├── App/
│   ├── Shared/                         # 共用視窗、StatusBarController、App Icon、四語系詞庫
│   ├── Direct/                         # App 入口與 Entitlements
│   └── Widgets/                        # WidgetKit 桌面小工具（Small / Medium）
├── Packages/
│   ├── AppleSiliconTelemetry/          # 硬體採集核心（Mach / IOKit / Metal）與單元測試
│   ├── DirectProcessEngine/            # libproc、Process Inspector、啟動項與 launchd 引擎與測試
│   └── TaskManagerUI/                  # SwiftUI 介面、Canvas 即時圖表、熱力圖與 L10n
└── Docs/
    └── architecture.md                 # 系統架構文件
```

---

## 從原始碼建置與自動發版

### 系統需求

- **硬體**：Apple Silicon Mac（`M1` / `M2` / `M3` / `M4` 或更新晶片）
- **作業系統**：macOS 15.0 (Sequoia) 以上
- **開發環境**：Xcode 16+（Swift 6.0+）

### 本地建置與測試

```bash
git clone git@github.com:dennis1979/PulseTask-OSX.git
cd PulseTask-OSX

# 執行單元測試（Swift Testing）
swift test --package-path Packages/AppleSiliconTelemetry
swift test --package-path Packages/DirectProcessEngine

# 使用 Xcode 開啟（Scheme：PulseTask）
open PulseTask.xcodeproj

# 或直接本地打包 Release .dmg 與 .zip 至 dist/
./scripts/build-release.sh 0.2.0 1
```

### GitHub Actions 自動打包發佈 Release

推送 `v*` 格式的 Tag（或在 GitHub **Actions → Release → Run workflow** 手動觸發）：

```bash
git tag v0.2.0
git push origin v0.2.0
```

GitHub Actions（`macos-15` Apple Silicon Runner）會自動跑完所有單元測試、編譯 `PulseTask.app`（`arm64` Release），並打包上傳 `PulseTask-0.2.0-arm64.dmg`、`PulseTask-0.2.0-arm64.zip` 與 `SHA256SUMS.txt` 至 GitHub Releases。

*（選配：若日後在 GitHub Secrets 設定 `MACOS_CERTIFICATE_P12_BASE64`、`MACOS_CERTIFICATE_PASSWORD`、`APPLE_ID`、`APPLE_APP_SPECIFIC_PASSWORD`、`APPLE_TEAM_ID`，工作流會自動啟用 Developer ID 簽章與 Apple 公證。）*

---

## 快捷鍵一覽

| 快捷鍵 | 功能 |
| :--- | :--- |
| `⌘1` – `⌘7` | 切換分頁（效能、處理程序熱力圖、應用程式、啟動項目、使用者、詳細資料、服務） |
| `⌘M` | 切換效能懸浮模式（或在效能頁任一圖表點兩下） |
| `⌘⌥M` | 切換精簡應用程式模式 |
| `⌘⇧T` | 切換「永遠在最上層」 |
| `⌘P` | 暫停 / 恢復即時數據更新 |
| `⌘,` | 開啟設定視窗（語言、更新頻率、外觀主題、選單列指標、異常告警） |

---

## 贊助支持

PulseTask 為完全免費的開源專案。如果這款工具對你的日常工作有所幫助，歡迎透過 Ko-fi 請我喝杯咖啡，支持後續功能更新與維護：

[![在 Ko-fi 上贊助 PulseTask](https://img.shields.io/badge/Support%20on-Ko--fi-FF5E5B?style=for-the-badge&logo=ko-fi&logoColor=white)](https://ko-fi.com/lunarkrun)

---

## 授權條款

本專案採用 **MIT 授權條款**，詳見 [LICENSE](LICENSE)。
