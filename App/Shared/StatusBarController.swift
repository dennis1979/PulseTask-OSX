import AppKit
import AppleSiliconTelemetry
import Observation
import SwiftUI
import TaskManagerUI

/// Native AppKit Menu Bar live monitor (`NSStatusItem`).
/// Clicking the status item directly opens or focuses the PulseTask main window (no menu bar popover).
@MainActor
public final class StatusBarController: NSObject {
    private let store: TelemetryStore
    private var statusItem: NSStatusItem?
    private var observationTask: Task<Void, Never>?
    private var openMainWindowAction: (() -> Void)?

    public init(store: TelemetryStore) {
        self.store = store
        super.init()
        startObservingStore()
    }

    public func configureActions(openMainWindow: @escaping () -> Void) {
        self.openMainWindowAction = openMainWindow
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
        NSApp.activate(ignoringOtherApps: true)
        if let mainWindow = findMainWindow() {
            if mainWindow.isMiniaturized {
                mainWindow.deminiaturize(nil)
            }
            mainWindow.makeKeyAndOrderFront(nil)
        } else {
            openMainWindowAction?()
        }
    }

    private func findMainWindow() -> NSWindow? {
        NSApp.windows.first { window in
            guard !(window is NSPanel) else { return false }
            let id = window.identifier?.rawValue ?? ""
            if id.contains("Settings") || id.contains("settings") {
                return false
            }
            guard window.isVisible || window.isMiniaturized else { return false }
            return id.contains("main") || window.title == "PulseTask"
        }
    }
}
