import AppKit
import AppleSiliconTelemetry
import Observation
import SwiftUI
import TaskManagerUI

/// Native AppKit Menu Bar controller (`NSStatusItem` + `NSPopover`).
/// Clicking the menu bar item focuses the main window if it is already open;
/// otherwise, it toggles the floating telemetry popover so there is never a duplicate floating view.
@MainActor
public final class StatusBarController: NSObject {
    private let store: TelemetryStore
    private var statusItem: NSStatusItem?
    private let popover = NSPopover()
    private var hostingController: NSHostingController<AnyView>?
    private var observationTask: Task<Void, Never>?
    private var openMainWindowAction: (() -> Void)?
    private var openSettingsAction: (() -> Void)?

    public init(store: TelemetryStore) {
        self.store = store
        super.init()
        popover.behavior = .transient
        popover.animates = false
        startObservingStore()
    }

    public func configureActions(
        openMainWindow: @escaping () -> Void,
        openSettings: @escaping () -> Void
    ) {
        self.openMainWindowAction = openMainWindow
        self.openSettingsAction = openSettings
        refreshPopoverContent()
    }

    public func closePopoverIfNeeded() {
        if popover.isShown {
            popover.performClose(nil)
        }
    }

    private func startObservingStore() {
        syncStatusItem()
        observationTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { break }
                await withCheckedContinuation { continuation in
                    withObservationTracking {
                        _ = self.store.isMenuBarMonitorEnabled
                        _ = self.store.showMenuBarCPU
                        _ = self.store.showMenuBarMemory
                        _ = self.store.showMenuBarGPU
                        _ = self.store.showMenuBarNetwork
                        _ = self.store.snapshot
                        _ = self.store.appearanceMode
                        _ = self.store.appLanguage
                    } onChange: {
                        continuation.resume()
                    }
                }
                if Task.isCancelled { break }
                self.syncStatusItem()
            }
        }
    }

    private func syncStatusItem() {
        if store.isMenuBarMonitorEnabled {
            if statusItem == nil {
                let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
                if let button = item.button {
                    let icon = NSImage(systemSymbolName: "waveform.path.ecg", accessibilityDescription: "PulseTask")
                    icon?.isTemplate = true
                    button.image = icon
                    button.imagePosition = .imageLeading
                    button.font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .regular)
                    button.target = self
                    button.action = #selector(handleStatusItemClick(_:))
                }
                statusItem = item
                store.start()
            }
            let newTitle = " " + menuBarSummary()
            if statusItem?.button?.title != newTitle {
                statusItem?.button?.title = newTitle
            }
        } else {
            closePopoverIfNeeded()
            if let existing = statusItem {
                NSStatusBar.system.removeStatusItem(existing)
                statusItem = nil
            }
        }
    }

    private func menuBarSummary() -> String {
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

    @objc private func handleStatusItemClick(_ sender: Any?) {
        // If the main PulseTask window is already open and visible, focus it instead of showing a second floating popover.
        if let mainWindow = findOpenMainWindow() {
            closePopoverIfNeeded()
            NSApp.activate(ignoringOtherApps: true)
            mainWindow.makeKeyAndOrderFront(nil)
            return
        }

        // Main window is not open -> toggle the floating Menu Bar popover.
        guard let button = statusItem?.button else { return }
        if popover.isShown {
            popover.performClose(sender)
        } else {
            refreshPopoverContent()
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }

    private func findOpenMainWindow() -> NSWindow? {
        NSApp.windows.first { window in
            guard window.isVisible, !window.isMiniaturized else { return false }
            guard !(window is NSPanel) else { return false }
            let id = window.identifier?.rawValue ?? ""
            if id.contains("Settings") || id.contains("settings") {
                return false
            }
            return id.contains("main") || window.title == "PulseTask"
        }
    }

    private func refreshPopoverContent() {
        let rootView = AnyView(
            PopoverHostWrapper(
                store: store,
                onOpenMainWindow: { [weak self] in
                    guard let self else { return }
                    self.closePopoverIfNeeded()
                    self.store.restoreFullMode()
                    NSApp.activate(ignoringOtherApps: true)
                    if let existing = self.findOpenMainWindow() {
                        existing.makeKeyAndOrderFront(nil)
                    } else {
                        self.openMainWindowAction?()
                    }
                },
                onOpenSettings: { [weak self] in
                    guard let self else { return }
                    self.closePopoverIfNeeded()
                    NSApp.activate(ignoringOtherApps: true)
                    if let openSettingsAction = self.openSettingsAction {
                        openSettingsAction()
                    } else {
                        NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
                    }
                }
            )
        )

        if let hc = hostingController {
            hc.rootView = rootView
        } else {
            let hc = NSHostingController(rootView: rootView)
            hc.sizingOptions = [.preferredContentSize]
            hostingController = hc
            popover.contentViewController = hc
        }
    }
}

private struct PopoverHostWrapper: View {
    @Bindable var store: TelemetryStore
    let onOpenMainWindow: () -> Void
    let onOpenSettings: () -> Void

    var body: some View {
        MenuBarPopoverView(
            store: store,
            isFloatingWindowMode: false,
            onOpenMainWindow: onOpenMainWindow,
            onOpenSettings: onOpenSettings
        )
        .preferredColorScheme(resolvedColorScheme)
        .environment(\.locale, store.activeLocale)
        .onAppear {
            store.start()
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
