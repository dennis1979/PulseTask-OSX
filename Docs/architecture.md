# PulseTask — macOS Apple Silicon Task Manager Architecture

- **Platform**: macOS 15.0 (Sequoia)+, Apple Silicon (`arm64`) only
- **Language & UI**: Swift 6 + SwiftUI & AppKit hybrid
- **Distribution**: GitHub Releases (`PulseTask-<version>-arm64.dmg` & `.zip` via GitHub Actions on `macos-15`)

## Targets
- **`PulseTask`**: Full native macOS Task Manager (`com.pulsetask.mac`), non-sandboxed for unrestricted Darwin `libproc`, process control, Process Inspector, Startup items, and `launchd` Services.
- **`PulseTaskWidgets`**: Embedded WidgetKit desktop widget extension (`com.pulsetask.mac.widgets`, sandboxed).

## Local Swift Packages
1. `Packages/AppleSiliconTelemetry`: Hardware telemetry collectors (`host_processor_info` P/E-Core topology, `host_statistics64` Unified Memory & pressure, `IOAccelerator` + `Metal` GPU, `IOBlockStorageDriver` + `statfs` Disk, `getifaddrs` Network, `IOPSCopyPowerSourcesInfo` + `ThermalState` Power, `NSWorkspace.runningApplications` Apps).
2. `Packages/DirectProcessEngine`: Process & system management engine (`libproc` `proc_listallpids` / `proc_pidinfo` / `proc_pid_rusage` / `proc_pidpath`, App/Background/System grouping & helper folding, `kill`/`SIGTERM`/`SIGKILL`/`SIGSTOP`/`SIGCONT`, `setpriority`, Process Inspector for Open Files & TCP/UDP Sockets, LaunchAgents/Daemons scanner, `launchd` Services).
3. `Packages/TaskManagerUI`: Shared SwiftUI + AppKit hybrid UI (`Performance` dashboard with 60s `Canvas` dual P/E-core charts and Windows-style double-click Floating Monitor Mode, `Processes` heatmap hierarchical view, `Apps` view, `Details`, `Users`, `Startup`, `Services`, `Process Inspector`, `Settings`, 4-language `L10n`).
