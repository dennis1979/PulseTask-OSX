import AppleSiliconTelemetry
import SwiftUI

/// Frosted-glass live telemetry card used both in Menu Bar Popover and Floating Monitor window mode.
public struct MenuBarPopoverView: View {
    @Bindable var store: TelemetryStore
    @Environment(\.openSettings) private var openSettings
    public let isFloatingWindowMode: Bool
    public let onOpenMainWindow: () -> Void
    public let onOpenSettings: (() -> Void)?

    public init(
        store: TelemetryStore,
        isFloatingWindowMode: Bool = false,
        onOpenMainWindow: @escaping () -> Void,
        onOpenSettings: (() -> Void)? = nil
    ) {
        self.store = store
        self.isFloatingWindowMode = isFloatingWindowMode
        self.onOpenMainWindow = onOpenMainWindow
        self.onOpenSettings = onOpenSettings
    }

    public var body: some View {
        let thermalColor = PulseTheme.thermalColor(store.snapshot.power.thermalState)
        let pressureColor = PulseTheme.pressureColor(store.snapshot.memory.pressureLevel)

        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(store.hardwareProfile.chipName)
                    .font(.system(size: 15, weight: .bold))
                Spacer()
                Text(store.t(store.snapshot.power.thermalState.rawValue))
                    .font(.system(size: 11, weight: .semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(thermalColor.opacity(0.22), in: Capsule())
                    .foregroundStyle(thermalColor)
            }

            // CPU Card
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(store.t("CPU"))
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(store.t("P-Core")).font(.system(size: 10.5)).foregroundStyle(PulseTheme.pCoreBlue)
                    Text(store.t("E-Core")).font(.system(size: 10.5)).foregroundStyle(PulseTheme.eCoreTeal)
                }
                HStack(spacing: 12) {
                    Text(String(format: "%.0f%%", store.snapshot.cpu.totalPercent))
                        .font(.system(size: 26, weight: .bold).monospacedDigit())
                        .frame(width: 72, alignment: .leading)
                    VStack(spacing: 4) {
                        SparklineView(values: store.cpuPClusterHistory, color: PulseTheme.pCoreBlue, maxValue: 100)
                            .frame(height: 18)
                        SparklineView(values: store.cpuEClusterHistory, color: PulseTheme.eCoreTeal, maxValue: 100)
                            .frame(height: 18)
                    }
                }
            }
            .padding(11)
            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10))
            .contentShape(Rectangle())
            .onTapGesture(count: 2) {
                if isFloatingWindowMode {
                    onOpenMainWindow()
                }
            }

            // Unified Memory Card
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(store.t("Memory"))
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(store.tf("%.0f%% Used", store.snapshot.memory.usedPercent))
                        .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
                }
                HStack(alignment: .firstTextBaseline) {
                    Text("\(TelemetryFormatters.bytes(store.snapshot.memory.usedBytes))")
                        .font(.system(size: 18, weight: .bold).monospacedDigit())
                    Text("/ \(TelemetryFormatters.bytes(store.snapshot.memory.totalBytes))")
                        .font(.system(size: 12).monospacedDigit())
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(store.t("Swap")) \(TelemetryFormatters.bytes(store.snapshot.memory.swapUsedBytes))")
                        .font(.system(size: 11).monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                ProgressView(value: store.snapshot.memory.usedPercent, total: 100)
                    .tint(pressureColor)
            }
            .padding(11)
            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10))
            .contentShape(Rectangle())
            .onTapGesture(count: 2) {
                if isFloatingWindowMode {
                    onOpenMainWindow()
                }
            }

            // GPU + SSD + Network row
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(store.t("GPU"))
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(String(format: "%.0f%%", store.snapshot.gpu.deviceUtilizationPercent))
                            .font(.system(size: 12, weight: .semibold).monospacedDigit())
                            .foregroundStyle(PulseTheme.gpuPurple)
                    }
                    ProgressView(value: store.snapshot.gpu.deviceUtilizationPercent, total: 100)
                        .tint(PulseTheme.gpuPurple)
                }
                .padding(10)
                .frame(width: 110)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10))

                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(store.t("SSD"))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                        Text(TelemetryFormatters.bytesPerSecond(store.snapshot.disk.totalBytesPerSec))
                            .font(.system(size: 12, weight: .semibold).monospacedDigit())
                            .lineLimit(1)
                    }
                    Divider().frame(height: 28)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(store.t("Network"))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                        Text("↓ \(TelemetryFormatters.bytesPerSecond(store.snapshot.network.totalDownloadBytesPerSec))")
                            .font(.system(size: 12, weight: .semibold).monospacedDigit())
                            .lineLimit(1)
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10))
            }
            .contentShape(Rectangle())
            .onTapGesture(count: 2) {
                if isFloatingWindowMode {
                    onOpenMainWindow()
                }
            }

            HStack(spacing: 8) {
                Button(action: onOpenMainWindow) {
                    Text(store.t("Open Full Monitor"))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.regular)

                Button {
                    NSApplication.shared.activate(ignoringOtherApps: true)
                    if let onOpenSettings {
                        onOpenSettings()
                    } else {
                        openSettings()
                    }
                } label: {
                    Image(systemName: "gearshape")
                }
                .buttonStyle(.bordered)
                .help(store.t("Settings"))
            }
        }
        .padding(14)
        .frame(width: isFloatingWindowMode ? nil : 318)
        .frame(minWidth: 318)
        .background(isFloatingWindowMode ? AnyShapeStyle(.ultraThinMaterial) : AnyShapeStyle(Color.clear))
    }
}

/// Compact floating Always-on-Top mode listing running apps & live metrics.
public struct CompactModeView: View {
    @Bindable var store: TelemetryStore

    public init(store: TelemetryStore) {
        self.store = store
    }

    private var dockApps: [WorkspaceAppInfo] {
        store.snapshot.runningApps.filter(\.isRegularApp)
    }

    public var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Text(store.t("Running Apps"))
                    .font(.system(size: 13.5, weight: .bold))
                Spacer()
                Text(String(format: "CPU %.0f%% · RAM %.0f%%", store.snapshot.cpu.totalPercent, store.snapshot.memory.usedPercent))
                    .font(.system(size: 11, weight: .medium).monospacedDigit())
                    .foregroundStyle(.secondary)
                Button {
                    store.isAlwaysOnTop.toggle()
                } label: {
                    Image(systemName: store.isAlwaysOnTop ? "pin.fill" : "pin")
                        .foregroundStyle(store.isAlwaysOnTop ? PulseTheme.pCoreBlue : .secondary)
                }
                .buttonStyle(.plain)
                .help(store.t("Always on Top"))

                Button {
                    store.restoreFullMode()
                } label: {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                }
                .buttonStyle(.plain)
                .help(store.t("Expand to Full View"))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Color.primary.opacity(0.03))

            Divider()

            ScrollView {
                LazyVStack(spacing: 6) {
                    ForEach(dockApps) { app in
                        HStack(spacing: 10) {
                            Image(nsImage: store.icon(forAppURL: app.bundleURL, fallbackPath: app.executableURL?.path))
                                .resizable()
                                .frame(width: 22, height: 22)
                            Text(app.name)
                                .font(.system(size: 12.5, weight: .medium))
                                .lineLimit(1)
                            Spacer()
                            ArchitectureBadge(architecture: app.architecture)
                            Button(store.t("Switch")) {
                                WorkspaceAppCollector.activateApp(pid: app.pid)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)

                            if store.capabilities.supportsProcessTermination {
                                Button(store.t("End")) {
                                    Task { await store.requestProcessAction(.terminate, on: ProcessActionTarget(app: app)) }
                                }
                                .buttonStyle(.bordered)
                                .tint(PulseTheme.memoryRed)
                                .controlSize(.small)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 8))
                    }
                }
                .padding(10)
            }
        }
        .frame(minWidth: 380, idealWidth: 420, minHeight: 280, idealHeight: 360)
    }
}
