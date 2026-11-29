import AppleSiliconTelemetry
import SwiftUI
import TaskManagerUI

public struct PulseTaskRootScenes: Scene {
    @Bindable var store: TelemetryStore
    @Environment(\.openWindow) private var openWindow

    public init(store: TelemetryStore) {
        self.store = store
    }

    public var body: some Scene {
        WindowGroup("PulseTask", id: "main") {
            MainWindowView(store: store)
                .preferredColorScheme(resolvedColorScheme)
                .environment(\.locale, store.activeLocale)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1120, height: 700)
        .commands {
            CommandMenu(store.t("Monitor")) {
                Button(store.t(store.isPaused ? "Resume Monitoring" : "Pause Monitoring")) {
                    store.isPaused.toggle()
                }
                .keyboardShortcut("p", modifiers: .command)

                Button(store.t(store.isAlwaysOnTop ? "Disable Always on Top" : "Always on Top")) {
                    store.isAlwaysOnTop.toggle()
                }
                .keyboardShortcut("t", modifiers: [.command, .shift])

                Button(store.t(store.isCompactMode ? "Exit Compact Mode" : "Compact Mode")) {
                    store.isCompactMode.toggle()
                }
                .keyboardShortcut("m", modifiers: .command)

                Divider()

                Picker(store.t("Update Speed"), selection: $store.refreshInterval) {
                    ForEach(RefreshInterval.allCases) { rate in
                        Text(store.t(rate.label)).tag(rate)
                    }
                }
            }
        }

        Settings {
            SettingsView(store: store)
                .preferredColorScheme(resolvedColorScheme)
                .environment(\.locale, store.activeLocale)
        }

        MenuBarExtra {
            MenuBarPopoverView(store: store) {
                NSApplication.shared.activate(ignoringOtherApps: true)
                openWindow(id: "main")
            }
            .preferredColorScheme(resolvedColorScheme)
            .environment(\.locale, store.activeLocale)
            .onAppear {
                store.start()
            }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "waveform.path.ecg")
                Text(menuBarSummary)
                    .monospacedDigit()
            }
        }
        .menuBarExtraStyle(.window)
    }

    private var resolvedColorScheme: ColorScheme? {
        switch store.appearanceMode {
        case .dark: return .dark
        case .light: return .light
        case .system: return nil
        }
    }

    private var menuBarSummary: String {
        var parts: [String] = []
        if store.showMenuBarCPU {
            parts.append(String(format: "CPU %.0f%%", store.snapshot.cpu.totalPercent))
        }
        if store.showMenuBarMemory {
            parts.append(String(format: "MEM %.0f%%", store.snapshot.memory.usedPercent))
        }
        if store.showMenuBarGPU {
            parts.append(String(format: "GPU %.0f%%", store.snapshot.gpu.deviceUtilizationPercent))
        }
        if store.showMenuBarNetwork {
            parts.append("↓\(TelemetryFormatters.bytesPerSecond(store.snapshot.network.totalDownloadBytesPerSec))")
        }
        return parts.isEmpty ? "PulseTask" : parts.joined(separator: "  ")
    }
}
