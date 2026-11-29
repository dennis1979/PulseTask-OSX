import AppKit
import AppleSiliconTelemetry
import SwiftUI
import TaskManagerUI

/// Disables macOS window tabbing and strips system-injected Tab Bar / Full Screen items
/// from the macOS View (顯示方式) menu so only PulseTask's view modes are shown.
@MainActor
public final class PulseTaskAppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private static let blockedSelectors: Set<Selector> = [
        Selector(("toggleTabBar:")),
        Selector(("toggleTabOverview:")),
        #selector(NSWindow.toggleFullScreen(_:)),
        #selector(NSWindow.toggleToolbarShown(_:)),
        #selector(NSWindow.runToolbarCustomizationPalette(_:))
    ]

    public override init() {
        super.init()
        NSWindow.allowsAutomaticWindowTabbing = false
    }

    public func applicationWillFinishLaunching(_ notification: Notification) {
        NSWindow.allowsAutomaticWindowTabbing = false
    }

    public func applicationDidFinishLaunching(_ notification: Notification) {
        NSWindow.allowsAutomaticWindowTabbing = false
        DispatchQueue.main.async { [weak self] in
            self?.attachViewMenuCleaner()
        }
    }

    private func attachViewMenuCleaner() {
        guard let mainMenu = NSApp.mainMenu else { return }
        for item in mainMenu.items {
            guard let submenu = item.submenu else { continue }
            let hasViewSelectors = submenu.items.contains { menuItem in
                guard let action = menuItem.action else { return false }
                return Self.blockedSelectors.contains(action)
            }
            if hasViewSelectors {
                pruneBlockedItems(in: submenu)
                submenu.delegate = self
            }
        }
    }

    public func menuNeedsUpdate(_ menu: NSMenu) {
        pruneBlockedItems(in: menu)
    }

    private func pruneBlockedItems(in menu: NSMenu) {
        for item in menu.items.reversed() {
            if let action = item.action, Self.blockedSelectors.contains(action) {
                menu.removeItem(item)
            }
        }
        // Clean up leading, trailing, or consecutive separators left behind.
        var previousWasSeparator = true
        for item in menu.items {
            if item.isSeparatorItem {
                if previousWasSeparator {
                    menu.removeItem(item)
                } else {
                    previousWasSeparator = true
                }
            } else {
                previousWasSeparator = false
            }
        }
        while let last = menu.items.last, last.isSeparatorItem {
            menu.removeItem(last)
        }
    }
}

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
            PulseTaskCommands(store: store)
        }

        Settings {
            SettingsView(store: store)
                .preferredColorScheme(resolvedColorScheme)
                .environment(\.locale, store.activeLocale)
        }

        // IMPORTANT: Keep `store.snapshot` reads isolated inside child Views
        // (`MenuBarLabelView` and `MenuBarPopoverView`) so 1Hz telemetry updates
        // NEVER invalidate `PulseTaskRootScenes.body` or auto-dismiss open menus/popovers.
        MenuBarExtra(isInserted: $store.isMenuBarMonitorEnabled) {
            MenuBarPopoverView(store: store, isFloatingWindowMode: false) {
                store.restoreFullMode()
                NSApplication.shared.activate(ignoringOtherApps: true)
                openWindow(id: "main")
            }
            .preferredColorScheme(resolvedColorScheme)
            .environment(\.locale, store.activeLocale)
            .onAppear {
                store.start()
            }
        } label: {
            MenuBarLabelView(store: store)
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
}

/// Isolated Menu Bar label view so 1Hz `store.snapshot` mutations only redraw the label text,
/// preventing `Scene.body` invalidation and open menu/popover dismissal.
private struct MenuBarLabelView: View {
    let store: TelemetryStore

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "waveform.path.ecg")
            Text(summary)
                .monospacedDigit()
        }
    }

    private var summary: String {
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

private struct PulseTaskCommands: Commands {
    @Bindable var store: TelemetryStore

    var body: some Commands {
        // Remove default Sidebar / Toolbar items from View (顯示方式) and replace with PulseTask view modes.
        CommandGroup(replacing: .sidebar) {}

        CommandGroup(replacing: .toolbar) {
            Button(store.t("Performance Dashboard")) {
                store.switchToTab(.performance)
            }
            .keyboardShortcut("1", modifiers: .command)

            if store.capabilities.supportsFullProcessList {
                Button(store.t("Processes Heatmap")) {
                    store.switchToTab(.processes)
                }
                .keyboardShortcut("2", modifiers: .command)
            }

            Button(store.t("Running Apps")) {
                store.switchToTab(.apps)
            }
            .keyboardShortcut(store.capabilities.supportsFullProcessList ? "3" : "2", modifiers: .command)

            if store.capabilities.supportsFullProcessList {
                Button(store.t("Startup")) {
                    store.switchToTab(.startup)
                }
                .keyboardShortcut("4", modifiers: .command)

                Button(store.t("Users")) {
                    store.switchToTab(.users)
                }
                .keyboardShortcut("5", modifiers: .command)

                Button(store.t("Details")) {
                    store.switchToTab(.details)
                }
                .keyboardShortcut("6", modifiers: .command)

                Button(store.t("Services")) {
                    store.switchToTab(.services)
                }
                .keyboardShortcut("7", modifiers: .command)
            }

            Divider()

            Toggle(store.t("Floating Monitor Mode"), isOn: Binding(
                get: { store.displayMode == .floatingMonitor },
                set: { enabled in
                    if enabled {
                        store.enterFloatingMonitorMode()
                    } else {
                        store.restoreFullMode()
                    }
                }
            ))
            .keyboardShortcut("m", modifiers: .command)

            Toggle(store.t("Compact Apps Mode"), isOn: Binding(
                get: { store.displayMode == .compactApps },
                set: { enabled in
                    if enabled {
                        store.displayMode = .compactApps
                        store.isAlwaysOnTop = true
                    } else {
                        store.restoreFullMode()
                    }
                }
            ))
            .keyboardShortcut("m", modifiers: [.command, .option])

            Toggle(store.t("Always on Top"), isOn: $store.isAlwaysOnTop)
                .keyboardShortcut("t", modifiers: [.command, .shift])

            Toggle(store.t("Menu Bar Live Monitor"), isOn: $store.isMenuBarMonitorEnabled)
        }

        CommandMenu(store.t("Monitor")) {
            Button(store.t(store.isPaused ? "Resume Monitoring" : "Pause Monitoring")) {
                store.isPaused.toggle()
            }
            .keyboardShortcut("p", modifiers: .command)

            Divider()

            Picker(store.t("Update Speed"), selection: $store.refreshInterval) {
                ForEach(RefreshInterval.allCases) { rate in
                    Text(store.t(rate.label)).tag(rate)
                }
            }
        }
    }
}
