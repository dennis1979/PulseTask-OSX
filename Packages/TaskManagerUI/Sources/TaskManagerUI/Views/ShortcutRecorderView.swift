import AppKit
import Carbon
import SwiftUI

/// Interactive macOS global shortcut recorder with one-click `⌃⇧Esc` preset and system conflict warnings.
public struct ShortcutRecorderRow: View {
    @Bindable var store: TelemetryStore
    @State private var isRecording = false
    @State private var keyMonitor: Any?

    public init(store: TelemetryStore) {
        self.store = store
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Button {
                    if isRecording {
                        stopRecording()
                    } else {
                        startRecording()
                    }
                } label: {
                    HStack(spacing: 6) {
                        if isRecording {
                            Circle()
                                .fill(PulseTheme.pCoreBlue)
                                .frame(width: 7, height: 7)
                            Text(store.t("Press Shortcut..."))
                                .foregroundStyle(PulseTheme.pCoreBlue)
                        } else if let shortcut = store.globalShortcut {
                            Text(shortcut.displayString)
                                .font(.system(size: 12.5, weight: .semibold).monospaced())
                        } else {
                            Text(store.t("Click to Record"))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .frame(minWidth: 126)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(
                        RoundedRectangle(cornerRadius: 7)
                            .fill(isRecording ? PulseTheme.pCoreBlue.opacity(0.14) : Color.primary.opacity(0.06))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 7)
                            .strokeBorder(isRecording ? PulseTheme.pCoreBlue : Color.primary.opacity(0.14), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)

                if store.globalShortcut != nil {
                    Button {
                        stopRecording()
                        store.setGlobalShortcut(nil)
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help(store.t("Clear Shortcut"))
                }

                Spacer()

                Button(store.t("Use ⌃⇧Esc")) {
                    stopRecording()
                    store.setGlobalShortcut(.controlShiftEscape)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(store.globalShortcut == .controlShiftEscape && !store.globalShortcutStatus.isConflict)
            }

            if let warningText = conflictDescription(for: store.globalShortcutStatus) {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(PulseTheme.memoryAmber)
                    Text(warningText)
                        .font(.system(size: 11))
                        .foregroundStyle(PulseTheme.memoryAmber)
                }
            } else if store.globalShortcut != nil {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(PulseTheme.memoryGreen)
                    Text(store.t("Active — press anywhere to open PulseTask"))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .onDisappear {
            stopRecording()
        }
    }

    private func startRecording() {
        stopRecording()
        isRecording = true
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let flags = event.modifierFlags.intersection([.control, .option, .shift, .command])
            // Plain Escape cancels recording
            if event.keyCode == UInt16(kVK_Escape) && flags.isEmpty {
                stopRecording()
                return nil
            }
            if let shortcut = GlobalShortcut(event: event) {
                stopRecording()
                store.setGlobalShortcut(shortcut)
                return nil
            }
            NSSound.beep()
            return nil
        }
    }

    private func stopRecording() {
        isRecording = false
        if let monitor = keyMonitor {
            NSEvent.removeMonitor(monitor)
            keyMonitor = nil
        }
    }

    private func conflictDescription(for status: ShortcutConflictStatus) -> String? {
        switch status {
        case .none:
            return nil
        case .systemReserved:
            return store.t("Blocked: this shortcut is reserved by macOS. Please choose another combination.")
        case .systemSymbolicHotKey:
            return store.t("Warning: this shortcut conflicts with an enabled macOS system shortcut.")
        case .registrationFailed:
            return store.t("Conflict: unable to register shortcut (may already be in use by another app).")
        }
    }
}
