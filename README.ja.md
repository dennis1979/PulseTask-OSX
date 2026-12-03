# PulseTask — macOS Apple Silicon タスクマネージャー

[![Release](https://img.shields.io/github/v/release/dennis1979/PulseTask-OSX?include_prereleases&color=2563EB)](https://github.com/dennis1979/PulseTask-OSX/releases)
[![Platform](https://img.shields.io/badge/Platform-macOS%2015.0%2B-000000?logo=apple)](https://www.apple.com/macos/)
[![Architecture](https://img.shields.io/badge/Arch-Apple%20Silicon%20(arm64)-3B82F6)](https://support.apple.com/ja-jp/116943)
[![Swift](https://img.shields.io/badge/Swift-6.0-F05138?logo=swift&logoColor=white)](https://www.swift.org/)
[![License](https://img.shields.io/badge/License-MIT-22C55E)](LICENSE)
[![Ko-fi](https://img.shields.io/badge/Support%20on-Ko--fi-FF5E5B?logo=ko-fi&logoColor=white)](https://ko-fi.com/lunarkrun)

[English](README.md) | [繁體中文](README.zh-TW.md) | [简体中文](README.zh-CN.md) | 日本語

**PulseTask** は、**Apple Silicon (`arm64`)** と **macOS 15 (Sequoia)+** 専用に開発されたネイティブのシステムパフォーマンスモニター＆タスクマネージャーです。Windows 11 タスクマネージャーの高い情報密度とヒートマップの視認性を取り入れつつ、**Swift 6・SwiftUI・AppKit** で軽量に構築されています。

配布は **[GitHub Releases](https://github.com/dennis1979/PulseTask-OSX/releases)** のみで行っており、サンドボックス制限のないフル機能のプロセスヒートマップ・タスク終了・サービス管理をそのまま利用できます。

<p align="center">
  <img src="Docs/screenshots/performance-dashboard.png" alt="PulseTask Apple Silicon パフォーマンスダッシュボード" width="100%">
</p>

---

## スクリーンショット

<table>
  <tr>
    <td align="center" width="54%">
      <img src="Docs/screenshots/processes-heatmap.png" alt="PulseTask プロセスヒートマップ">
      <br>
      <sub><b>プロセスヒートマップ</b> — アプリ／バックグラウンド分類、Apple・Rosetta バッジ、CPU・メモリ・ディスクのヒートマップ</sub>
    </td>
    <td align="center" width="46%">
      <img src="Docs/screenshots/floating-and-compact.png" alt="PulseTask メニューバー・フローティング・コンパクトモード">
      <br>
      <sub><b>メニューバー＆コンパニオンモード</b> — メニューバー常駐監視、フローティングモニター（<code>⌘M</code>）、コンパクトアプリ（<code>⌘⌥M</code>）</sub>
    </td>
  </tr>
</table>

---

## ダウンロードとインストール

### 方法 1：Homebrew でインストール（推奨）

```bash
# Tap を追加してインストール
brew tap dennis1979/pulsetask https://github.com/dennis1979/PulseTask-OSX.git
brew install --cask dennis1979/pulsetask/pulsetask
```

その他の便利な Homebrew 管理コマンド：
```bash
# 最新版へアップグレード
brew upgrade --cask dennis1979/pulsetask/pulsetask

# バージョンと Cask 情報を確認
brew info --cask dennis1979/pulsetask/pulsetask

# 強制再インストール
brew reinstall --cask dennis1979/pulsetask/pulsetask

# アンインストール（設定ファイルは保持）
brew uninstall --cask dennis1979/pulsetask/pulsetask

# 完全アンインストール（設定とウィジェットデータも削除）
brew uninstall --cask --zap dennis1979/pulsetask/pulsetask

# Tap の登録を解除
brew untap dennis1979/pulsetask
```

### 方法 2：手動ダウンロード（GitHub Releases）

1. **[GitHub Releases](https://github.com/dennis1979/PulseTask-OSX/releases)** から最新の **`PulseTask-<version>-arm64.dmg`**（または `.zip`）をダウンロードします。
2. `.dmg` を開き、**`PulseTask.app`** を **`アプリケーション (Applications)`** フォルダにドラッグします。
3. そのまま **PulseTask** を起動できます（公式リリースは **Apple Developer ID 署名および Apple 公証（Notarized）済み** です）。

---

## 主な機能

- **Apple Silicon 専用パフォーマンスダッシュボード**
  - **CPU**：全体・**Pコア / Eコア クラスター別**・**全コアグリッド** の 60 秒リアルタイムグラフ。
  - **ユニファイドメモリ**：内訳バー（アプリ・確保済み・圧縮済み・キャッシュ・空き）、スワップ、**メモリプレッシャー**。
  - **Apple GPU・NVMe SSD・ネットワーク・電源＆サーマル状態** のリアルタイム監視。
  - **Windows 風ダブルクリック切替**：パフォーマンス画面のグラフをダブルクリックすると、アニメーションなしで即座に **フローティングモニターモード** へ切り替わります（再ダブルクリックで復元）。
- **プロセスヒートマップ＆システム制御**
  - アプリ・バックグラウンド・システムに自動分類し、複数ヘルパープロセスを親アプリに折りたたみ集計。
  - CPU・メモリ・ディスクのヒートマップ表示、**タスク終了 (`SIGTERM`)**・**強制終了 (`SIGKILL`)**・**一時停止 / 再開**。
  - **Process Inspector**：起動引数・開いているファイル・TCP/UDP ソケットを検査。
  - **実行中アプリ（`Apple` / `Rosetta 2`）・詳細・ユーザー・起動項目・`launchd` サービス** タブ。
- **メニューバー・ウィジェット・4 言語対応**
  - **メニューバーリアルタイム監視**（クリックで直接ウィンドウを開く／前面表示）。
  - **WidgetKit デスクトップウィジェット**（Small / Medium）。
  - **英語（デフォルト）・繁体字中国語・簡体字中国語・日本語** のシステム言語自動検出に対応。

---

## ビルドと自動リリース（GitHub Actions）

```bash
git clone git@github.com:dennis1979/PulseTask-OSX.git
cd PulseTask-OSX

# ユニットテスト実行
swift test --package-path Packages/AppleSiliconTelemetry
swift test --package-path Packages/DirectProcessEngine

# ローカルで Release .dmg / .zip をパッケージ化（dist/ に出力）
./scripts/build-release.sh 0.2.0 1

# タグをプッシュして GitHub Releases へ自動公開
git tag v0.2.0
git push origin v0.2.0
```

---

## サポート（スポンサー）

PulseTask は無料のオープンソースソフトウェアです。開発・メンテナンスを応援していただける方は、Ko-fi 経由でコーヒーを一杯ご馳走いただけると励みになります：

[![Ko-fi で PulseTask を応援する](https://img.shields.io/badge/Support%20on-Ko--fi-FF5E5B?style=for-the-badge&logo=ko-fi&logoColor=white)](https://ko-fi.com/lunarkrun)

---

## ライセンス

**MIT ライセンス** — 詳細は [LICENSE](LICENSE) をご覧ください。
