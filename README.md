# PulseTask — macOS Apple Silicon Task Manager

[![Platform](https://img.shields.io/badge/Platform-macOS%2015.0%2B-000000?logo=apple)](https://www.apple.com/macos/)
[![Architecture](https://img.shields.io/badge/Arch-Apple%20Silicon%20(arm64)-3B82F6)](https://support.apple.com/en-us/116943)
[![Swift](https://img.shields.io/badge/Swift-6.0-F05138?logo=swift&logoColor=white)](https://www.swift.org/)
[![License](https://img.shields.io/badge/License-MIT-22C55E)](LICENSE)

English | [繁體中文](README.zh-TW.md) | [简体中文](README.zh-CN.md) | [日本語](README.ja.md)

**PulseTask** is a native macOS Task Manager and real-time performance monitor inspired by the information density and heatmap clarity of Windows 11 Task Manager, purpose-built from the ground up for **Apple Silicon (`arm64`)** and **macOS 15 (Sequoia)+** using **Swift 6**, **SwiftUI**, and **AppKit**.

---

## Highlights

- **Apple Silicon-First Performance Dashboard**
  - **CPU**: Overall utilization, **Performance (P-Core) vs. Efficiency (E-Core)** cluster curves, and an **All Cores** live sparkline grid via `host_processor_info` and `hw.perflevel*`.
  - **Unified Memory**: Activity Monitor-aligned breakdown (`App`, `Wired`, `Compressed`, `Cached`, `Free`), SSD `Swap` tracking, and live **Memory Pressure** (`Normal` / `Warning` / `Critical`).
  - **Apple GPU**: Real-time `Device`, `Renderer`, and `Tiler` utilization plus GPU system memory via `IOAccelerator` and `Metal`.
  - **Disk (NVMe SSD) & Network**: Live Read/Write throughput, IOPS, mounted volume capacity bars, and per-interface network speeds (`getifaddrs`).
  - **Power & Thermal**: Battery percentage, charging status, and macOS `ThermalState` monitoring with in-app anomaly alerts.
- **Running Apps Architecture Detection**
  - Lists active applications with **Apple Silicon (`arm64`)** vs. **Rosetta 2 (`x86_64`)** badges, Rosetta filter, quick window switching, and Reveal in Finder.
- **Windows-Style Processes Heatmap & System Control *(Direct Edition)***
  - Groups processes into **Apps**, **Background Processes**, and **macOS System**, automatically folding multi-process helpers (e.g. Chrome, Xcode, Electron) under their parent app.
  - Translucent amber / orange / crimson heatmap shading for CPU%, Memory footprint (`ri_phys_footprint`), and Disk I/O.
  - Right-click controls: **End Task (`SIGTERM`)**, **Force Quit (`SIGKILL`)**, **Suspend / Resume**, **Copy Path / PID**, and **Reveal in Finder**.
  - **Process Inspector**: On-demand inspection of command arguments (`KERN_PROCARGS2`), Open Files (`PROC_PIDFDVNODEPATHINFO`), and TCP/UDP Network Sockets (`PROC_PIDFDSOCKETINFO`).
  - **Details, Users, Startup Apps & `launchd` Services** tabs.
- **macOS Companion Experience**
  - Customizable **Menu Bar** live monitor with a frosted-glass popover dashboard.
  - **WidgetKit Desktop Widgets** (Small & Medium Apple Silicon telemetry cards).
  - **Compact Mode** (`⌘M`), **Always on Top** (`⌘⇧T`), **Pause Refresh** (`⌘P`), **Settings** (`⌘,`), and full localization in **English (default)**, **Traditional Chinese (`zh-Hant`)**, **Simplified Chinese (`zh-Hans`)**, and **Japanese (`ja`)** with automatic system language detection.

---

## Dual-Edition Architecture (Mac App Store & Direct)

Because Mac App Store apps must enable **App Sandbox**—which restricts cross-process inspection (`libproc`) and terminating third-party processes (`kill`)—PulseTask uses **Xcode Target-level dependency isolation** from a single shared codebase:

| Xcode Target | App Sandbox | Distribution | Linked Packages |
| :--- | :---: | :--- | :--- |
| **`PulseTask-MAS`** | `true` | Mac App Store | `AppleSiliconTelemetry` + `TaskManagerUI` + `PulseTaskWidgets-MAS` *(zero `libproc`/`kill`/`launchctl` symbols)* |
| **`PulseTask-Direct`** | `false` | Direct / DMG / Homebrew | `AppleSiliconTelemetry` + `DirectProcessEngine` + `TaskManagerUI` + `PulseTaskWidgets-Direct` |

### Project Structure

```text
PulseTask-OSX/
├── project.yml                         # XcodeGen specification (arm64, macOS 15+, Swift 6)
├── PulseTask.xcodeproj/                # Generated Xcode project with MAS, Direct & Widget targets
├── App/
│   ├── Shared/                         # Root scenes, MenuBarExtra, Settings, Assets/AppIcon, Localizable.xcstrings
│   ├── MAS/                            # App Store entry point, Sandbox entitlements, PrivacyInfo.xcprivacy
│   ├── Direct/                         # Direct Edition entry point & non-sandbox entitlements
│   └── Widgets/                        # WidgetKit desktop widget extension (Small & Medium)
├── Packages/
│   ├── AppleSiliconTelemetry/          # Sandbox-safe Darwin/Mach/IOKit/Metal telemetry engine + tests
│   ├── DirectProcessEngine/            # Non-sandbox libproc, Process Inspector, Startup & launchd engine + tests
│   └── TaskManagerUI/                  # Shared SwiftUI views, Canvas charts, Heatmap UI & TelemetryStore
└── Docs/
    └── architecture.md                 # Architecture notes
```

---

## Requirements

- **Hardware**: Apple Silicon Mac (`M1` / `M2` / `M3` / `M4` or newer)
- **OS**: macOS 15.0 (Sequoia) or later
- **Toolchain**: Xcode 16+ (Swift 6.0+)
- **Optional**: [`xcodegen`](https://github.com/yonaskolb/XcodeGen) (only needed if you edit `project.yml`)

---

## Getting Started

### Clone & Open in Xcode

```bash
git clone git@github.com:dennis1979/PulseTask-OSX.git
cd PulseTask-OSX
open PulseTask.xcodeproj
```

Select either **`PulseTask-MAS`** or **`PulseTask-Direct`** from the scheme selector in Xcode and press **`⌘R`** to build and run.

### Command-Line Build & Tests

```bash
# Regenerate PulseTask.xcodeproj after modifying project.yml
xcodegen generate

# Run Swift Testing unit test suites
swift test --package-path Packages/AppleSiliconTelemetry
swift test --package-path Packages/DirectProcessEngine

# Build Mac App Store (Sandboxed) target
xcodebuild -project PulseTask.xcodeproj -scheme PulseTask-MAS -configuration Debug build

# Build Direct Edition (Full Task Manager) target
xcodebuild -project PulseTask.xcodeproj -scheme PulseTask-Direct -configuration Debug build
```

---

## Keyboard Shortcuts

| Shortcut | Action |
| :--- | :--- |
| `⌘P` | Pause / Resume live telemetry updates |
| `⌘⇧T` | Toggle Always on Top (floating window) |
| `⌘M` | Toggle Compact Mode / Full Mode |
| `⌘,` | Open Settings (Update Speed, Appearance, Menu Bar, Alerts) |

---

## License

This project is licensed under the **MIT License** — see the [LICENSE](LICENSE) file for details.
