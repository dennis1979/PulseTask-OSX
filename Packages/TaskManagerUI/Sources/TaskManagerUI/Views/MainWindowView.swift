import AppleSiliconTelemetry
import SwiftUI

public struct MainWindowView: View {
    @Bindable var store: TelemetryStore
    private let autoStart: Bool

    public init(store: TelemetryStore, autoStart: Bool = true) {
        self.store = store
        self.autoStart = autoStart
    }

    public var body: some View {
        Group {
            switch store.displayMode {
            case .full:
                fullWindowLayout
            case .floatingMonitor:
                MenuBarPopoverView(store: store, isFloatingWindowMode: true) {
                    store.restoreFullMode()
                }
            case .compactApps:
                CompactModeView(store: store)
            }
        }
        .transaction { $0.animation = nil }
        .background(WindowLevelSetter(isFloating: store.isAlwaysOnTop, displayMode: store.displayMode))
        .sheet(item: $store.inspectedProcess) { node in
            ProcessInspectorSheet(store: store, node: node)
        }
        .alert(
            confirmationTitle,
            isPresented: Binding(
                get: { store.pendingAction != nil },
                set: { if !$0 { store.cancelPendingAction() } }
            ),
            presenting: store.pendingAction
        ) { pending in
            Button(store.t(pending.action == .forceTerminate ? "Force Quit" : "End Task"), role: .destructive) {
                Task { await store.confirm(pending) }
            }
            Button(store.t("Cancel"), role: .cancel) {}
        } message: { pending in
            Text(store.t(
                pending.target.isSystemCritical
                    ? "This is part of macOS. Ending it can interrupt your session or log you out."
                    : "Any unsaved changes will be lost."
            ))
        }
        .onAppear {
            if autoStart {
                store.start()
            }
        }
    }

    private var confirmationTitle: String {
        guard let pending = store.pendingAction else { return "" }
        return store.tf(pending.action == .forceTerminate ? "Force quit “%@”?" : "End “%@”?", pending.target.name)
    }

    private var fullWindowLayout: some View {
        HStack(spacing: 0) {
            // Left frosted navigation sidebar
            VStack(spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: "waveform.path.ecg")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(PulseTheme.pCoreBlue)
                    Text("PulseTask")
                        .font(.system(size: 14, weight: .bold))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 12)
                .padding(.top, 12)
                .padding(.bottom, 6)

                ForEach(store.availableTabs) { tab in
                    SidebarItemButton(
                        title: store.t(tab.rawValue),
                        systemImage: tab.systemImage,
                        isSelected: store.selectedTab == tab
                    ) {
                        store.selectedTab = tab
                    }
                }

                Spacer()

                VStack(alignment: .leading, spacing: 4) {
                    Text(store.t(store.capabilities.editionName))
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.secondary)
                    Text("Apple Silicon")
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14)
                .padding(.bottom, 12)
            }
            .frame(width: 168)
            .background(.ultraThinMaterial)

            Divider()

            // Main content area
            VStack(spacing: 0) {
                topToolbar
                Divider()
                activeTabContent
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(minWidth: 920, idealWidth: 1120, minHeight: 600, idealHeight: 700)
    }

    private var topToolbar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                    .font(.system(size: 12))
                TextField(store.t("Search apps, processes, or metrics..."), text: $store.searchText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12.5))
                if !store.searchText.isEmpty {
                    Button {
                        store.searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
            .frame(maxWidth: 340)

            Spacer()

            Picker(store.t("Update Speed"), selection: $store.refreshInterval) {
                ForEach(RefreshInterval.allCases) { rate in
                    Text(store.t(rate.label)).tag(rate)
                }
            }
            .labelsHidden()
            .frame(width: 130)

            Button {
                store.isPaused.toggle()
            } label: {
                Label(store.t(store.isPaused ? "Resume" : "Pause"), systemImage: store.isPaused ? "play.fill" : "pause.fill")
            }
            .buttonStyle(.bordered)
            .tint(store.isPaused ? PulseTheme.powerAmber : nil)
            .controlSize(.small)
            .keyboardShortcut("p", modifiers: .command)

            Button {
                store.isAlwaysOnTop.toggle()
            } label: {
                Image(systemName: store.isAlwaysOnTop ? "pin.fill" : "pin")
            }
            .buttonStyle(.bordered)
            .tint(store.isAlwaysOnTop ? PulseTheme.pCoreBlue : nil)
            .controlSize(.small)
            .help(store.t("Always on Top (⌘⇧T)"))
            .keyboardShortcut("t", modifiers: [.command, .shift])

            Button {
                store.toggleFloatingMonitorMode()
            } label: {
                Image(systemName: "rectangle.compress.vertical")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .help(store.t("Floating Monitor Mode (⌘M)"))
            .keyboardShortcut("m", modifiers: .command)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(Color.primary.opacity(0.02))
    }

    @ViewBuilder
    private var activeTabContent: some View {
        switch store.selectedTab {
        case .performance:
            PerformanceDashboardView(store: store)
        case .apps:
            RunningAppsView(store: store)
        case .processes:
            ProcessesHeatmapView(store: store)
        case .startup:
            StartupAppsView(store: store)
        case .users:
            UsersSummaryView(store: store)
        case .details:
            DetailsTableView(store: store)
        case .services:
            ServicesView(store: store)
        }
    }
}

private struct SidebarItemButton: View {
    let title: String
    let systemImage: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                Image(systemName: systemImage)
                    .font(.system(size: 13.5, weight: .medium))
                    .frame(width: 18)
                Text(title)
                    .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                    .lineLimit(1)
                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(isSelected ? PulseTheme.pCoreBlue.opacity(0.22) : Color.clear)
            )
            .foregroundStyle(isSelected ? PulseTheme.pCoreBlue : .primary)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 8)
    }
}

private struct WindowLevelSetter: NSViewRepresentable {
    let isFloating: Bool
    let displayMode: WindowDisplayMode

    final class Coordinator {
        var lastDisplayMode: WindowDisplayMode?
        var savedFullFrame: NSRect?
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        applyWindowBehavior(to: view, coordinator: context.coordinator)
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        applyWindowBehavior(to: nsView, coordinator: context.coordinator)
    }

    private func applyWindowBehavior(to view: NSView, coordinator: Coordinator) {
        let targetLevel: NSWindow.Level = isFloating ? .floating : .normal
        let targetMode = displayMode
        DispatchQueue.main.async {
            guard let window = view.window else { return }
            if window.tabbingMode != .disallowed {
                window.tabbingMode = .disallowed
            }
            if window.collectionBehavior.contains(.fullScreenPrimary) || !window.collectionBehavior.contains(.fullScreenNone) {
                var behavior = window.collectionBehavior
                behavior.remove(.fullScreenPrimary)
                behavior.remove(.fullScreenAuxiliary)
                behavior.insert(.fullScreenNone)
                window.collectionBehavior = behavior
            }
            if window.level != targetLevel {
                window.level = targetLevel
            }

            guard coordinator.lastDisplayMode != targetMode else { return }
            let previousMode = coordinator.lastDisplayMode
            coordinator.lastDisplayMode = targetMode

            if previousMode == .full || previousMode == nil, targetMode != .full {
                coordinator.savedFullFrame = window.frame
            }

            switch targetMode {
            case .floatingMonitor:
                window.styleMask.remove(.resizable)
                window.standardWindowButton(.zoomButton)?.isEnabled = false
                let current = window.frame
                let targetSize = NSSize(width: 336, height: 376)
                let newOrigin = NSPoint(x: current.maxX - targetSize.width, y: current.maxY - targetSize.height)
                window.setFrame(NSRect(origin: newOrigin, size: targetSize), display: true, animate: false)
            case .compactApps:
                window.styleMask.remove(.resizable)
                window.standardWindowButton(.zoomButton)?.isEnabled = false
                let current = window.frame
                let targetSize = NSSize(width: 420, height: 360)
                let newOrigin = NSPoint(x: current.maxX - targetSize.width, y: current.maxY - targetSize.height)
                window.setFrame(NSRect(origin: newOrigin, size: targetSize), display: true, animate: false)
            case .full:
                window.styleMask.insert(.resizable)
                window.standardWindowButton(.zoomButton)?.isEnabled = true
                if let saved = coordinator.savedFullFrame {
                    window.setFrame(saved, display: true, animate: false)
                } else if previousMode != nil {
                    let current = window.frame
                    let targetSize = NSSize(width: 1120, height: 700)
                    let newOrigin = NSPoint(x: max(20, current.maxX - targetSize.width), y: max(40, current.maxY - targetSize.height))
                    window.setFrame(NSRect(origin: newOrigin, size: targetSize), display: true, animate: false)
                }
            }
        }
    }
}
