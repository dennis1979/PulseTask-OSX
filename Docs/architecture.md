# PulseTask — macOS Apple Silicon Task Manager Architecture

- **Platform**: macOS 15.0 (Sequoia)+, Apple Silicon (`arm64`) only
- **Language & UI**: Swift 6 + SwiftUI & AppKit hybrid
- **Distribution Strategy**: Dual Edition via target-level dependency isolation
  - `PulseTask-MAS`: App Sandbox enabled, links only `AppleSiliconTelemetry` + `TaskManagerUI` (zero `libproc` / `kill` / `launchd` symbols in binary).
  - `PulseTask-Direct`: Non-sandboxed (Developer ID + Notarization), additionally links `DirectProcessEngine` for full Windows Task Manager process heatmap, End Task / Force Quit, Details, Startup Apps, and Services.

## Packages
1. `Packages/AppleSiliconTelemetry`: Sandbox-safe collectors (`host_processor_info` with P-Core/E-Core perflevel topology, `host_statistics64` Unified Memory & pressure, `IOAccelerator` + `Metal` GPU, `IOBlockStorageDriver` + `statfs` Disk, `getifaddrs` Network, `IOPSCopyPowerSourcesInfo` + `ThermalState` Power, `NSWorkspace.runningApplications` Apps).
2. `Packages/DirectProcessEngine`: Non-sandboxed collectors & actions (`libproc` `proc_listallpids` / `proc_pidinfo` / `proc_pid_rusage` / `proc_pidpath`, App/Background/System grouping & helper folding, `kill`/`SIGTERM`/`SIGKILL`/`SIGSTOP`/`SIGCONT`, `setpriority`, LaunchAgents/Daemons scanner).
3. `Packages/TaskManagerUI`: Shared SwiftUI + AppKit hybrid UI (`Performance` dashboard with sparkline cards and 60s `Canvas` dual P/E-core charts, `Apps` view with Apple/Rosetta badges, `Processes` heatmap hierarchical view, `Details` view, `Startup Apps`, `MenuBarExtra` popover, `Compact Mode`).
