# PulseTask — macOS Apple Silicon Task Manager

[![Release](https://img.shields.io/github/v/release/dennis1979/PulseTask-OSX?include_prereleases&color=2563EB)](https://github.com/dennis1979/PulseTask-OSX/releases)
[![Platform](https://img.shields.io/badge/Platform-macOS%2015.0%2B-000000?logo=apple)](https://www.apple.com/macos/)
[![Architecture](https://img.shields.io/badge/Arch-Apple%20Silicon%20(arm64)-3B82F6)](https://support.apple.com/en-us/116943)
[![Swift](https://img.shields.io/badge/Swift-6.0-F05138?logo=swift&logoColor=white)](https://www.swift.org/)
[![License](https://img.shields.io/badge/License-MIT-22C55E)](LICENSE)
[![Ko-fi](https://img.shields.io/badge/Support%20on-Ko--fi-FF5E5B?logo=ko-fi&logoColor=white)](https://ko-fi.com/lunarkrun)

English | [繁體中文](README.zh-TW.md) | [简体中文](README.zh-CN.md) | [日本語](README.ja.md)

**PulseTask** is a native macOS Task Manager and real-time performance monitor inspired by the information density and heatmap clarity of Windows 11 Task Manager, purpose-built for **Apple Silicon (`arm64`)** and **macOS 15 (Sequoia)+** using **Swift 6**, **SwiftUI**, and **AppKit**.

PulseTask is distributed exclusively via **[GitHub Releases](https://github.com/dennis1979/PulseTask-OSX/releases)** so every user gets the full, unrestricted process monitoring, heatmap, and system control experience out of the box.

<p align="center">
  <img src="Docs/screenshots/performance-dashboard.png" alt="PulseTask Apple Silicon Performance Dashboard" width="100%">
</p>

---

## Screenshots

<table>
  <tr>
    <td align="center" width="54%">
      <img src="Docs/screenshots/processes-heatmap.png" alt="PulseTask Windows-style Processes Heatmap">
      <br>
      <sub><b>Processes Heatmap</b> — Apps / Background grouping, Apple &amp; Rosetta badges, CPU / Memory / Disk heatmaps</sub>
    </td>
    <td align="center" width="46%">
      <img src="Docs/screenshots/floating-and-compact.png" alt="PulseTask Floating Monitor, Compact Apps & Menu Bar">
      <br>
      <sub><b>Menu Bar &amp; Companion Modes</b> — Live Menu Bar telemetry, Floating Monitor Mode (<code>⌘M</code>), Compact Apps Mode (<code>⌘⌥M</code>)</sub>
    </td>
  </tr>
</table>

---

## Download & Install

### Option 1: Homebrew (Recommended)

```bash
# Add tap and install
brew tap dennis1979/pulsetask https://github.com/dennis1979/PulseTask-OSX.git
brew install --cask dennis1979/pulsetask/pulsetask
```

Other useful Homebrew commands:
```bash
# Upgrade to the latest release
brew upgrade --cask dennis1979/pulsetask/pulsetask

# Check installed version & cask details
brew info --cask dennis1979/pulsetask/pulsetask

# Force reinstall
brew reinstall --cask dennis1979/pulsetask/pulsetask

# Uninstall (keep preferences)
brew uninstall --cask dennis1979/pulsetask/pulsetask

# Uninstall completely (remove preferences & widget data)
brew uninstall --cask --zap dennis1979/pulsetask/pulsetask

# Remove the tap
brew untap dennis1979/pulsetask
```

### Option 2: Direct Download (GitHub Releases)

1. Download the latest **`PulseTask-<version>-arm64.dmg`** (or `.zip`) from **[GitHub Releases](https://github.com/dennis1979/PulseTask-OSX/releases)**.
2. Open the `.dmg` and drag **`PulseTask.app`** into **`Applications`**.
3. Launch **PulseTask** directly — official releases are signed with **Apple Developer ID** and **Notarized by Apple**.

---

## Highlights

- **Apple Silicon-First Performance Dashboard**
  - **CPU**: Overall utilization, **Performance (P-Core) vs. Efficiency (E-Core)** cluster curves, and an **All Cores** live sparkline grid via `host_processor_info` and `hw.perflevel*`.
  - **Unified Memory**: Activity Monitor-aligned breakdown (`App`, `Wired`, `Compressed`, `Cached`, `Free`), SSD `Swap` tracking, and live **Memory Pressure** (`Normal` / `Warning` / `Critical`).
  - **Apple GPU**: Real-time `Device`, `Renderer`, and `Tiler` utilization plus GPU system memory via `IOAccelerator` and `Metal`.
  - **Disk (NVMe SSD) & Network**: Live Read/Write throughput, IOPS, mounted volume capacity bars, and per-interface network speeds (`getifaddrs`).
  - **Power & Thermal**: Battery percentage, charging status, and macOS `ThermalState` monitoring with in-app anomaly alerts.
  - **Windows-Style Double-Click Floating Monitor**: Double-click any chart on the Performance tab to instantaneously switch into **Floating Monitor Mode** (and double-click again to restore).
- **Windows-Style Processes Heatmap & System Control**
  - Groups processes into **Apps**, **Background Processes**, and **macOS System**, automatically folding multi-process helpers (e.g. Chrome, Xcode, Electron) under their parent app.
  - Translucent amber / orange / crimson heatmap shading for CPU%, Memory footprint (`ri_phys_footprint`), and Disk I/O.
  - Right-click controls: **End Task (`SIGTERM`)**, **Force Quit (`SIGKILL`)**, **Suspend / Resume**, **Copy Path / PID**, and **Reveal in Finder**.
  - **Process Inspector**: On-demand inspection of command arguments (`KERN_PROCARGS2`), Open Files (`PROC_PIDFDVNODEPATHINFO`), and TCP/UDP Network Sockets (`PROC_PIDFDSOCKETINFO`).
  - **Running Apps (`Apple` vs. `Rosetta 2`), Details, Users, Startup Apps & `launchd` Services** tabs.
- **Native macOS Experience & 4-Language Support**
  - Live **Menu Bar** telemetry monitor (clicking focuses or opens PulseTask directly).
  - **WidgetKit Desktop Widgets** (Small & Medium Apple Silicon telemetry cards).
  - **Floating Monitor Mode** (`⌘M`), **Compact Apps Mode** (`⌘⌥M`), **Always on Top** (`⌘⇧T`, off by default), **Pause Refresh** (`⌘P`), **Settings** (`⌘,`).
  - Automatic system language detection with **English (default)**, **Traditional Chinese (`zh-Hant`)**, **Simplified Chinese (`zh-Hans`)**, and **Japanese (`ja`)**.

---

## Project Structure

```text
PulseTask-OSX/
├── .github/workflows/
│   ├── ci.yml                          # Automated Swift tests & Release build on macos-15
│   └── release.yml                     # Tag-triggered GitHub Release (.dmg, .zip, SHA256SUMS)
├── scripts/
│   └── build-release.sh                # Local & CI Release packager (DMG + ZIP + SHA-256)
├── project.yml                         # XcodeGen specification (arm64, macOS 15+, Swift 6)
├── PulseTask.xcodeproj/                # Generated Xcode project (PulseTask + PulseTaskWidgets)
├── App/
│   ├── Shared/                         # Root scenes, StatusBarController, Assets/AppIcon, Localizable.xcstrings
│   ├── Direct/                         # App entry point & entitlements
│   └── Widgets/                        # WidgetKit desktop widget extension (Small & Medium)
├── Packages/
│   ├── AppleSiliconTelemetry/          # Hardware telemetry engine (Mach / IOKit / Metal) + unit tests
│   ├── DirectProcessEngine/            # libproc, Process Inspector, Startup & launchd engine + unit tests
│   └── TaskManagerUI/                  # Shared SwiftUI views, Canvas charts, Heatmap UI, L10n
└── Docs/
    └── architecture.md                 # Architecture notes
```

---

## Building from Source & Creating Releases

### Requirements

- **Hardware**: Apple Silicon Mac (`M1` / `M2` / `M3` / `M4` or newer)
- **OS**: macOS 15.0 (Sequoia) or later
- **Toolchain**: Xcode 16+ (Swift 6.0+)

### Build & Test Locally

```bash
git clone git@github.com:dennis1979/PulseTask-OSX.git
cd PulseTask-OSX

# Run Swift Testing unit test suites
swift test --package-path Packages/AppleSiliconTelemetry
swift test --package-path Packages/DirectProcessEngine

# Open in Xcode (Scheme: PulseTask)
open PulseTask.xcodeproj

# Or package a local Release .dmg + .zip into dist/
./scripts/build-release.sh 0.2.0 1
```

### Automated GitHub Releases

Push a version tag matching `v*` (or trigger **Actions → Release → Run workflow** manually in GitHub):

```bash
git tag v0.2.0
git push origin v0.2.0
```

GitHub Actions (`macos-15`) will automatically run all unit tests, build `PulseTask.app` (`arm64`, Release), package `PulseTask-0.2.0-arm64.dmg`, `PulseTask-0.2.0-arm64.zip`, and `SHA256SUMS.txt`, and publish the GitHub Release.

*(Optional: configure `MACOS_CERTIFICATE_P12_BASE64`, `MACOS_CERTIFICATE_PASSWORD`, `APPLE_ID`, `APPLE_APP_SPECIFIC_PASSWORD`, and `APPLE_TEAM_ID` in GitHub Repository Secrets to enable automatic Developer ID signing & Apple Notarization.)*

---

## Keyboard Shortcuts

| Shortcut | Action |
| :--- | :--- |
| `⌘1` – `⌘7` | Switch views (Performance, Processes Heatmap, Apps, Startup, Users, Details, Services) |
| `⌘M` | Toggle Floating Monitor Mode (or double-click any Performance chart) |
| `⌘⌥M` | Toggle Compact Apps Mode |
| `⌘⇧T` | Toggle Always on Top |
| `⌘P` | Pause / Resume live telemetry updates |
| `⌘,` | Open Settings (Language, Update Speed, Appearance, Menu Bar, Alerts) |

---

## Support

PulseTask is free and open-source. If it helps your daily workflow on Apple Silicon, consider buying me a coffee on Ko-fi:

[![Support PulseTask on Ko-fi](https://img.shields.io/badge/Buy%20Me%20a%20Coffee%20on-Ko--fi-FF5E5B?style=for-the-badge&logo=ko-fi&logoColor=white)](https://ko-fi.com/lunarkrun)

---

## License

This project is licensed under the **MIT License** — see the [LICENSE](LICENSE) file for details.
