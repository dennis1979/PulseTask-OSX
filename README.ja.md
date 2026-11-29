# PulseTask — macOS Apple Silicon タスクマネージャー

[![Platform](https://img.shields.io/badge/Platform-macOS%2015.0%2B-000000?logo=apple)](https://www.apple.com/macos/)
[![Architecture](https://img.shields.io/badge/Arch-Apple%20Silicon%20(arm64)-3B82F6)](https://support.apple.com/ja-jp/116943)
[![Swift](https://img.shields.io/badge/Swift-6.0-F05138?logo=swift&logoColor=white)](https://www.swift.org/)
[![License](https://img.shields.io/badge/License-MIT-22C55E)](LICENSE)

[English](README.md) | [繁體中文](README.zh-TW.md) | [简体中文](README.zh-CN.md) | 日本語

**PulseTask** は、**Apple Silicon (`arm64`)** と **macOS 15 (Sequoia)+** 専用に設計されたネイティブのシステムパフォーマンスモニター＆タスクマネージャーです。Windows 11 タスクマネージャーの高い情報密度とヒートマップの視認性を取り入れつつ、**Swift 6・SwiftUI・AppKit** によって極めて低いオーバーヘッドと洗練された macOS ネイティブ体験を実現しています。

---

## 主な機能

- **Apple Silicon 専用パフォーマンスダッシュボード（Performance）**
  - **CPU モニタリング**：`host_processor_info` および `hw.perflevel*` を直接参照し、「全体」「**高性能コア (Pコア) / 高効率コア (Eコア)** クラスター別」「**全コアグリッド**」の 60 秒リアルタイムグラフを表示。
  - **ユニファイドメモリ（Unified Memory）**：アクティビティモニタと同等の内訳バー（`アプリ`・`確保済み`・`圧縮済み`・`キャッシュ`・`空き`）、SSD スワップ使用量、およびリアルタイムの **メモリプレッシャー（正常 / 警告 / 危険）** を可視化。
  - **Apple GPU**：公開 API（`IOAccelerator` / `Metal`）により、`Device`・`Renderer`・`Tiler` の使用率と GPU システムメモリを表示。
  - **ディスク（NVMe SSD）＆ネットワーク**：リアルタイムの読み書きスループット・IOPS・ボリューム空き容量、およびインターフェース別の通信速度（`getifaddrs`）。
  - **電源とサーマル状態**：バッテリー残量・充電状態・macOS `ThermalState` を監視し、メモリ圧迫や温度上昇時にアラートを記録。
- **実行中アプリのアーキテクチャ判別（Apps）**
  - 起動中のアプリを一覧表示し、**Apple Silicon (`arm64`) ネイティブ** か **Rosetta 2 (`x86_64`)** かをバッジで明示。Rosetta フィルタリング、ウィンドウ切替、Finder で表示に対応。
- **Windows 風プロセスヒートマップ＆システム制御 *（Direct 版）***
  - プロセスを **アプリ (Apps)**・**バックグラウンドプロセス**・**macOS システム** に自動分類し、Chrome・Xcode・Electron などの複数ヘルパープロセスを親アプリ配下に折りたたみ集計。
  - CPU 使用率・物理メモリフットプリント（`ri_phys_footprint`）・ディスク I/O を黄・橙・赤の半透明ヒートマップで強調表示。
  - コンテキストメニュー操作：**タスクを終了 (`SIGTERM`)**・**強制終了 (`SIGKILL`)**・**一時停止 / 再開**・実行パス／PID コピー・Finder で表示。
  - **Process Inspector**：選択プロセスの起動引数（`KERN_PROCARGS2`）、開いているファイル（`PROC_PIDFDVNODEPATHINFO`）、TCP/UDP ソケット（`PROC_PIDFDSOCKETINFO`）をオンデマンドで検査。
  - **詳細 (Details)**・**ユーザー (Users)**・**起動項目 (Startup)**・**`launchd` サービス (Services)** タブを統合。
- **macOS ネイティブ連携**
  - 表示項目（CPU / メモリ / GPU / ネットワーク）をカスタマイズ可能な **メニューバー常駐モニター＆ポップオーバー**。
  - **WidgetKit デスクトップウィジェット**（Small / Medium サイズ対応）。
  - **コンパクトモード (`⌘M`)**・**常に最前面に表示 (`⌘⇧T`)**・**一時停止 (`⌘P`)**・**設定 (`⌘,`)**。**英語（デフォルト）**・**繁体字中国語 (`zh-Hant`)**・**簡体字中国語 (`zh-Hans`)**・**日本語 (`ja`)** の 4 言語に対応し、システム言語を自動検出します。

---

## デュアルエディション構成（Mac App Store 版 & Direct 版）

Mac App Store の配布には **App Sandbox** が必須であり、他プロセスへの `libproc` 参照や `kill` 操作が制限されます。本プロジェクトでは単一コードベースから **Xcode ターゲット単位の依存分離** により 2 つのエディションをビルドします。

| Xcode ターゲット | App Sandbox | 配布形態 | リンク構成と分離ポリシー |
| :--- | :---: | :--- | :--- |
| **`PulseTask-MAS`** | `true`（有効） | Mac App Store | `AppleSiliconTelemetry` + `TaskManagerUI` + `PulseTaskWidgets-MAS` のみリンク（バイナリ内に `libproc` / `kill` / `launchctl` シンボルを一切含まない） |
| **`PulseTask-Direct`** | `false`（無効） | Direct / DMG / Homebrew | `AppleSiliconTelemetry` + `DirectProcessEngine` + `TaskManagerUI` + `PulseTaskWidgets-Direct` をすべてリンク |

### プロジェクト構成

```text
PulseTask-OSX/
├── project.yml                         # XcodeGen プロジェクト定義（arm64, macOS 15+, Swift 6）
├── PulseTask.xcodeproj/                # MAS・Direct・WidgetKit ターゲットを含む Xcode プロジェクト
├── App/
│   ├── Shared/                         # 共通ウィンドウ・MenuBarExtra・設定・アプリアイコン・4言語カタログ
│   ├── MAS/                            # App Store 版エントリ・Sandbox Entitlements・PrivacyInfo.xcprivacy
│   ├── Direct/                         # Direct 版エントリ・非サンドボックス Entitlements
│   └── Widgets/                        # WidgetKit デスクトップウィジェット（Small / Medium）
├── Packages/
│   ├── AppleSiliconTelemetry/          # サンドボックス対応テレメトリ基盤（Mach / IOKit / Metal）＆テスト
│   ├── DirectProcessEngine/            # 非サンドボックス libproc・Inspector・Startup・launchd エンジン＆テスト
│   └── TaskManagerUI/                  # 共通 SwiftUI ビュー・Canvas グラフ・ヒートマップ UI・ストア
└── Docs/
    └── architecture.md                 # アーキテクチャ設計メモ
```

---

## 動作環境

- **ハードウェア**：Apple Silicon 搭載 Mac（`M1` / `M2` / `M3` / `M4` 以降）
- **OS**：macOS 15.0 (Sequoia) 以降
- **開発ツール**：Xcode 16 以上（Swift 6.0+）
- **オプション**：[`xcodegen`](https://github.com/yonaskolb/XcodeGen)（`project.yml` を変更する場合のみ必要）

---

## クイックスタート

### クローンして Xcode で開く

```bash
git clone git@github.com:dennis1979/PulseTask-OSX.git
cd PulseTask-OSX
open PulseTask.xcodeproj
```

Xcode 上部のスキーム選択から **`PulseTask-MAS`** または **`PulseTask-Direct`** を選び、**`⌘R`** でビルド＆実行できます。

### コマンドラインからのビルドとテスト

```bash
# project.yml 変更後に PulseTask.xcodeproj を再生成
xcodegen generate

# ユニットテストの実行（Swift Testing）
swift test --package-path Packages/AppleSiliconTelemetry
swift test --package-path Packages/DirectProcessEngine

# Mac App Store 版（サンドボックス有効）をビルド
xcodebuild -project PulseTask.xcodeproj -scheme PulseTask-MAS -configuration Debug build

# Direct 版（フル機能タスクマネージャー）をビルド
xcodebuild -project PulseTask.xcodeproj -scheme PulseTask-Direct -configuration Debug build
```

---

## キーボードショートカット

| ショートカット | 機能 |
| :--- | :--- |
| `⌘P` | リアルタイム更新の一時停止 / 再開 |
| `⌘⇧T` | 常に最前面に表示（フローティング）の切替 |
| `⌘M` | コンパクトモード / フル表示の切替 |
| `⌘,` | 設定ウィンドウを開く（更新速度・外観・言語・メニューバー・アラート） |

---

## ライセンス

本プロジェクトは **MIT ライセンス** の下で公開されています。詳細は [LICENSE](LICENSE) をご覧ください。
