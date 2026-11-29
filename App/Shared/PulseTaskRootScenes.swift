import AppKit
import AppleSiliconTelemetry
import SwiftUI
import TaskManagerUI

/// Single-instance AppKit delegate owning the View menu sanitizer and the single `StatusBarController`.
/// Owning `StatusBarController` here guarantees it is NEVER recreated when SwiftUI re-evaluates `Scene.init`.
@MainActor
public final class PulseTaskAppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private static let blockedSelectors: Set<Selector> = [
        Selector(("toggleTabBar:")),
        Selector(("toggleTabOverview:")),
        #selector(NSWindow.toggleFullScreen(_:)),
        #selector(NSWindow.toggleToolbarShown(_:)),
        #selector(NSWindow.runToolbarCustomizationPalette(_:))
    ]

    private var statusBarController: StatusBarController?
    private var hotkeyManager: GlobalHotkeyManager?

    public override init() {
        super.init()
        NSWindow.allowsAutomaticWindowTabbing = false
    }

    public func ensureStatusBarController(
        store: TelemetryStore,
        openMainWindow: @escaping () -> Void
    ) {
        if statusBarController == nil {
            statusBarController = StatusBarController(store: store)
        }
        statusBarController?.configureActions(openMainWindow: openMainWindow)

        if hotkeyManager == nil {
            let manager = GlobalHotkeyManager { [weak self] in
                self?.bringMainWindowToFront(openMainWindow: openMainWindow)
            }
            hotkeyManager = manager
            store.registerGlobalShortcutHandler { shortcut in
                manager.register(shortcut)
            }
        } else {
            hotkeyManager?.onTrigger = { [weak self] in
                self?.bringMainWindowToFront(openMainWindow: openMainWindow)
            }
        }
    }

    private func bringMainWindowToFront(openMainWindow: @escaping () -> Void) {
        NSApp.activate(ignoringOtherApps: true)
        if let mainWindow = NSApp.windows.first(where: { window in
            guard !(window is NSPanel) else { return false }
            let id = window.identifier?.rawValue ?? ""
            if id.contains("Settings") || id.contains("settings") { return false }
            guard window.isVisible || window.isMiniaturized else { return false }
            return id.contains("main") || window.title == "PulseTask"
        }) {
            if mainWindow.isMiniaturized {
                mainWindow.deminiaturize(nil)
            }
            mainWindow.makeKeyAndOrderFront(nil)
        } else {
            openMainWindow()
        }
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
    public let appDelegate: PulseTaskAppDelegate
    @Environment(\.openWindow) private var openWindow

    public init(store: TelemetryStore, appDelegate: PulseTaskAppDelegate) {
        self.store = store
        self.appDelegate = appDelegate
    }

    public var body: some Scene {
        WindowGroup("PulseTask", id: "main") {
            MainWindowView(store: store)
                .preferredColorScheme(resolvedColorScheme)
                .environment(\.locale, store.activeLocale)
                .onAppear {
                    appDelegate.ensureStatusBarController(
                        store: store,
                        openMainWindow: { openWindow(id: "main") }
                    )
                }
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
    }

    private var resolvedColorScheme: ColorScheme? {
        switch store.appearanceMode {
        case .dark: return .dark
        case .light: return .light
        case .system: return nil
        }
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
                    store.displayMode = enabled ? .compactApps : .full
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
