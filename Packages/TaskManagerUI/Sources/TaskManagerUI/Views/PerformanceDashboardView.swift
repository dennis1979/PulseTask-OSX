import AppleSiliconTelemetry
import SwiftUI

public struct PerformanceDashboardView: View {
    @Bindable var store: TelemetryStore

    public init(store: TelemetryStore) {
        self.store = store
    }

    public var body: some View {
        HStack(spacing: 0) {
            // Left metric summary cards with live sparklines
            ScrollView {
                VStack(spacing: 8) {
                    MetricSummaryCard(
                        title: store.t("CPU"),
                        primaryValue: String(format: "%.0f%%", store.snapshot.cpu.totalPercent),
                        subtitle: store.hardwareProfile.chipName,
                        sparklineValues: store.cpuTotalHistory,
                        accentColor: PulseTheme.pCoreBlue,
                        maxValue: 100,
                        isSelected: store.selectedMetric == .cpu
                    ) {
                        store.selectedMetric = .cpu
                    }

                    MetricSummaryCard(
                        title: store.t("Memory"),
                        primaryValue: "\(TelemetryFormatters.bytes(store.snapshot.memory.usedBytes)) / \(TelemetryFormatters.bytes(store.snapshot.memory.totalBytes))",
                        subtitle: store.tf("Pressure: %@", store.t(store.snapshot.memory.pressureLevel.rawValue)),
                        subtitleColor: PulseTheme.pressureColor(store.snapshot.memory.pressureLevel),
                        sparklineValues: store.memoryHistory,
                        accentColor: PulseTheme.pressureColor(store.snapshot.memory.pressureLevel),
                        maxValue: 100,
                        isSelected: store.selectedMetric == .memory
                    ) {
                        store.selectedMetric = .memory
                    }

                    MetricSummaryCard(
                        title: store.t("GPU"),
                        primaryValue: String(format: "%.0f%%", store.snapshot.gpu.deviceUtilizationPercent),
                        subtitle: gpuCardSubtitle,
                        sparklineValues: store.gpuHistory,
                        accentColor: PulseTheme.gpuPurple,
                        maxValue: 100,
                        isSelected: store.selectedMetric == .gpu
                    ) {
                        store.selectedMetric = .gpu
                    }

                    MetricSummaryCard(
                        title: store.t("Disk (SSD)"),
                        primaryValue: TelemetryFormatters.bytesPerSecond(store.snapshot.disk.totalBytesPerSec),
                        subtitle: "\(store.t("R")) \(TelemetryFormatters.bytesPerSecond(store.snapshot.disk.readBytesPerSec)) · \(store.t("W")) \(TelemetryFormatters.bytesPerSecond(store.snapshot.disk.writeBytesPerSec))",
                        sparklineValues: zipSum(store.diskReadHistory, store.diskWriteHistory),
                        accentColor: PulseTheme.diskGreen,
                        maxValue: nil,
                        isSelected: store.selectedMetric == .disk
                    ) {
                        store.selectedMetric = .disk
                    }

                    MetricSummaryCard(
                        title: store.t("Network"),
                        primaryValue: "↓ \(TelemetryFormatters.bitsPerSecond(store.snapshot.network.totalDownloadBytesPerSec))",
                        subtitle: "↑ \(TelemetryFormatters.bitsPerSecond(store.snapshot.network.totalUploadBytesPerSec))",
                        sparklineValues: store.netDownHistory,
                        accentColor: PulseTheme.netDownCyan,
                        maxValue: nil,
                        isSelected: store.selectedMetric == .network
                    ) {
                        store.selectedMetric = .network
                    }

                    MetricSummaryCard(
                        title: store.t("Power & Thermal"),
                        primaryValue: powerCardPrimary,
                        subtitle: store.t(store.snapshot.power.thermalState.rawValue),
                        subtitleColor: PulseTheme.thermalColor(store.snapshot.power.thermalState),
                        sparklineValues: store.cpuTotalHistory,
                        accentColor: PulseTheme.powerAmber,
                        maxValue: 100,
                        isSelected: store.selectedMetric == .power
                    ) {
                        store.selectedMetric = .power
                    }
                }
                .padding(12)
            }
            .frame(width: 268)
            .background(Color.primary.opacity(0.02))

            Divider()

            // Right detailed Apple Silicon metric panel
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    switch store.selectedMetric {
                    case .cpu:
                        cpuDetailPanel
                    case .memory:
                        memoryDetailPanel
                    case .gpu:
                        gpuDetailPanel
                    case .disk:
                        diskDetailPanel
                    case .network:
                        networkDetailPanel
                    case .power:
                        powerDetailPanel
                    }
                }
                .padding(20)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    private var gpuCardSubtitle: String {
        if let cores = store.hardwareProfile.gpuCoreCount {
            return store.tf("Apple %d-Core", cores)
        }
        return store.hardwareProfile.gpuName
    }

    private var powerCardPrimary: String {
        if let pct = store.snapshot.power.batteryPercent {
            return "\(pct)%\(store.snapshot.power.isCharging ? " ⚡" : "")"
        }
        return store.t("AC Power")
    }

    // MARK: - CPU Detail Panel

    private var cpuDetailPanel: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(store.t("CPU"))
                        .font(.system(size: 26, weight: .bold))
                    Text("\(store.hardwareProfile.chipName) — \(localizedCoreSummary)")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Picker(store.t("CPU View"), selection: $store.cpuViewMode) {
                    ForEach(CPUChartMode.allCases) { mode in
                        Text(store.t(mode.rawValue)).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 290)
            }

            switch store.cpuViewMode {
            case .overall:
                LiveAreaChart(
                    series: [
                        ChartSeries(
                            label: store.tf("Total Utilization (%.1f%%)", store.snapshot.cpu.totalPercent),
                            values: store.cpuTotalHistory,
                            color: PulseTheme.pCoreBlue
                        )
                    ],
                    windowSeconds: store.chartWindowSeconds
                )
                .frame(height: 270)
                .contentShape(Rectangle())
                .onTapGesture(count: 2) { store.enterFloatingMonitorMode() }
                .help(store.t("Double-click chart to switch to Floating Monitor Mode"))

            case .peClusters:
                LiveAreaChart(
                    series: [
                        ChartSeries(
                            label: store.tf("Performance Cores (%.0f%%)", store.snapshot.cpu.performanceClusterPercent),
                            values: store.cpuPClusterHistory,
                            color: PulseTheme.pCoreBlue
                        ),
                        ChartSeries(
                            label: store.tf("Efficiency Cores (%.0f%%)", store.snapshot.cpu.efficiencyClusterPercent),
                            values: store.cpuEClusterHistory,
                            color: PulseTheme.eCoreTeal
                        )
                    ],
                    windowSeconds: store.chartWindowSeconds
                )
                .frame(height: 270)
                .contentShape(Rectangle())
                .onTapGesture(count: 2) { store.enterFloatingMonitorMode() }
                .help(store.t("Double-click chart to switch to Floating Monitor Mode"))

            case .allCores:
                let columns = [GridItem(.adaptive(minimum: 130, maximum: 180), spacing: 10)]
                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(store.snapshot.cpu.perCore) { core in
                        let color = core.cluster == .performance ? PulseTheme.pCoreBlue : PulseTheme.eCoreTeal
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(store.tf("Core %d", core.id))
                                    .font(.system(size: 11.5, weight: .semibold))
                                Spacer()
                                Text(store.t(core.cluster.rawValue))
                                    .font(.system(size: 9.5, weight: .medium))
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1)
                                    .background(color.opacity(0.20), in: Capsule())
                                    .foregroundStyle(color)
                            }
                            SparklineView(
                                values: store.history(forCore: core.id),
                                color: color,
                                maxValue: 100
                            )
                            .frame(height: 40)
                            Text(String(format: "%.0f%%", core.totalPercent))
                                .font(.system(size: 13, weight: .semibold).monospacedDigit())
                        }
                        .padding(10)
                        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                        )
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture(count: 2) { store.enterFloatingMonitorMode() }
                .help(store.t("Double-click chart to switch to Floating Monitor Mode"))
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 4), spacing: 12) {
                StatCell(title: store.t("Utilization"), value: String(format: "%.0f%%", store.snapshot.cpu.totalPercent))
                StatCell(title: store.t("P-Cores"), value: String(format: "%.0f%%", store.snapshot.cpu.performanceClusterPercent), accent: PulseTheme.pCoreBlue)
                StatCell(title: store.t("E-Cores"), value: String(format: "%.0f%%", store.snapshot.cpu.efficiencyClusterPercent), accent: PulseTheme.eCoreTeal)
                StatCell(title: store.t("Load Avg"), value: String(format: "%.2f", store.snapshot.cpu.loadAverage1m))
                StatCell(
                    title: store.t(store.capabilities.supportsFullProcessList ? "Processes" : "Running Apps"),
                    value: store.capabilities.supportsFullProcessList
                        ? "\(store.liveProcessCount)"
                        : "\(store.snapshot.runningApps.count)"
                )
                StatCell(
                    title: store.t("User / Sys"),
                    value: String(format: "%.0f%% / %.0f%%", store.snapshot.cpu.userPercent, store.snapshot.cpu.systemPercent)
                )
                StatCell(title: store.t("Uptime"), value: TelemetryFormatters.uptime(store.snapshot.cpu.uptimeSeconds))
                ThermalStatCell(title: store.t("Thermal State"), stateText: store.t(store.snapshot.power.thermalState.rawValue), state: store.snapshot.power.thermalState)
            }
            .padding(14)
            .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 10))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
            )
        }
    }

    private var localizedCoreSummary: String {
        let p = store.hardwareProfile.performanceCoreCount
        let e = store.hardwareProfile.efficiencyCoreCount
        if p > 0 && e > 0 {
            return store.tf("%d Performance Cores · %d Efficiency Cores", p, e)
        }
        return store.tf("%d Cores", store.hardwareProfile.totalCoreCount)
    }

    // MARK: - Unified Memory Detail Panel

    private var memoryDetailPanel: some View {
        let mem = store.snapshot.memory
        let pressureColor = PulseTheme.pressureColor(mem.pressureLevel)
        return VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(store.t("Unified Memory"))
                        .font(.system(size: 26, weight: .bold))
                    Text(store.tf("%@ Apple Silicon Unified Memory", TelemetryFormatters.bytes(mem.totalBytes)))
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(store.tf("Pressure: %@", store.t(mem.pressureLevel.rawValue)))
                    .font(.system(size: 12, weight: .semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(pressureColor.opacity(0.22), in: Capsule())
                    .foregroundStyle(pressureColor)
            }

            LiveAreaChart(
                series: [
                    ChartSeries(
                        label: store.tf("Memory Used (%.1f%%)", mem.usedPercent),
                        values: store.memoryHistory,
                        color: pressureColor
                    )
                ],
                windowSeconds: store.chartWindowSeconds
            )
            .frame(height: 240)
            .contentShape(Rectangle())
            .onTapGesture(count: 2) { store.enterFloatingMonitorMode() }
            .help(store.t("Double-click chart to switch to Floating Monitor Mode"))

            VStack(alignment: .leading, spacing: 8) {
                Text(store.t("Memory Composition"))
                    .font(.system(size: 13, weight: .semibold))
                GeometryReader { geo in
                    let total = max(Double(mem.totalBytes), 1.0)
                    let appW = geo.size.width * CGFloat(Double(mem.appMemoryBytes) / total)
                    let wiredW = geo.size.width * CGFloat(Double(mem.wiredBytes) / total)
                    let compW = geo.size.width * CGFloat(Double(mem.compressedBytes) / total)
                    let cachedW = geo.size.width * CGFloat(Double(mem.cachedFilesBytes) / total)
                    HStack(spacing: 2) {
                        Rectangle().fill(PulseTheme.pCoreBlue).frame(width: max(0, appW))
                        Rectangle().fill(PulseTheme.powerAmber).frame(width: max(0, wiredW))
                        Rectangle().fill(PulseTheme.gpuPurple).frame(width: max(0, compW))
                        Rectangle().fill(PulseTheme.eCoreTeal.opacity(0.55)).frame(width: max(0, cachedW))
                        Rectangle().fill(Color.primary.opacity(0.08))
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                }
                .frame(height: 18)

                HStack(spacing: 16) {
                    LegendDot(color: PulseTheme.pCoreBlue, text: "\(store.t("App")) \(TelemetryFormatters.bytes(mem.appMemoryBytes))")
                    LegendDot(color: PulseTheme.powerAmber, text: "\(store.t("Wired")) \(TelemetryFormatters.bytes(mem.wiredBytes))")
                    LegendDot(color: PulseTheme.gpuPurple, text: "\(store.t("Compressed")) \(TelemetryFormatters.bytes(mem.compressedBytes))")
                    LegendDot(color: PulseTheme.eCoreTeal, text: "\(store.t("Cached")) \(TelemetryFormatters.bytes(mem.cachedFilesBytes))")
                }
            }
            .padding(14)
            .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 10))

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 4), spacing: 12) {
                StatCell(title: store.t("In Use"), value: TelemetryFormatters.bytes(mem.usedBytes))
                StatCell(title: store.t("Swap Used"), value: TelemetryFormatters.bytes(mem.swapUsedBytes), accent: mem.swapUsedBytes > 1_073_741_824 ? PulseTheme.memoryAmber : nil)
                StatCell(title: store.t("Swap Total"), value: TelemetryFormatters.bytes(mem.swapTotalBytes))
                StatCell(title: store.t("Free"), value: TelemetryFormatters.bytes(mem.freeBytes))
            }
            .padding(14)
            .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 10))
        }
    }

    // MARK: - GPU Detail Panel

    private var gpuDetailPanel: some View {
        let gpu = store.snapshot.gpu
        return VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(store.t("Apple GPU"))
                    .font(.system(size: 26, weight: .bold))
                Text("\(store.hardwareProfile.gpuName)\(store.hardwareProfile.gpuCoreCount.map { " · \(store.tf("%d GPU Cores", $0))" } ?? "")")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
            }

            LiveAreaChart(
                series: [
                    ChartSeries(
                        label: store.tf("Device Utilization (%.0f%%)", gpu.deviceUtilizationPercent),
                        values: store.gpuHistory,
                        color: PulseTheme.gpuPurple
                    ),
                    ChartSeries(
                        label: store.tf("Renderer (%.0f%%)", gpu.rendererUtilizationPercent),
                        values: store.gpuRendererHistory,
                        color: PulseTheme.pCoreBlue
                    )
                ],
                windowSeconds: store.chartWindowSeconds
            )
            .frame(height: 260)
            .contentShape(Rectangle())
            .onTapGesture(count: 2) { store.enterFloatingMonitorMode() }
            .help(store.t("Double-click chart to switch to Floating Monitor Mode"))

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 4), spacing: 12) {
                StatCell(title: store.t("Device Util"), value: String(format: "%.0f%%", gpu.deviceUtilizationPercent), accent: PulseTheme.gpuPurple)
                StatCell(title: store.t("Renderer"), value: String(format: "%.0f%%", gpu.rendererUtilizationPercent))
                StatCell(title: store.t("Tiler"), value: String(format: "%.0f%%", gpu.tilerUtilizationPercent))
                StatCell(title: store.t("Max Working Set"), value: TelemetryFormatters.bytes(store.hardwareProfile.gpuRecommendedMaxWorkingSetBytes))
                StatCell(title: store.t("In-Use GPU Mem"), value: TelemetryFormatters.bytes(gpu.inUseSystemMemoryBytes))
                StatCell(title: store.t("Allocated GPU Mem"), value: TelemetryFormatters.bytes(gpu.allocatedSystemMemoryBytes))
            }
            .padding(14)
            .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 10))
        }
    }

    // MARK: - Disk Detail Panel

    private var diskDetailPanel: some View {
        let disk = store.snapshot.disk
        return VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(store.t("Disk (SSD)"))
                    .font(.system(size: 26, weight: .bold))
                Text(store.t("Apple Silicon NVMe Storage Throughput & Volumes"))
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
            }

            LiveAreaChart(
                series: [
                    ChartSeries(
                        label: "\(store.t("Read")) (\(TelemetryFormatters.bytesPerSecond(disk.readBytesPerSec)))",
                        values: store.diskReadHistory,
                        color: PulseTheme.diskGreen
                    ),
                    ChartSeries(
                        label: "\(store.t("Write")) (\(TelemetryFormatters.bytesPerSecond(disk.writeBytesPerSec)))",
                        values: store.diskWriteHistory,
                        color: PulseTheme.powerAmber
                    )
                ],
                maxValue: nil,
                windowSeconds: store.chartWindowSeconds,
                yAxisFormatter: { TelemetryFormatters.bytesPerSecond($0) }
            )
            .frame(height: 240)
            .contentShape(Rectangle())
            .onTapGesture(count: 2) { store.enterFloatingMonitorMode() }
            .help(store.t("Double-click chart to switch to Floating Monitor Mode"))

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 4), spacing: 12) {
                StatCell(title: store.t("Read Speed"), value: TelemetryFormatters.bytesPerSecond(disk.readBytesPerSec), accent: PulseTheme.diskGreen)
                StatCell(title: store.t("Write Speed"), value: TelemetryFormatters.bytesPerSecond(disk.writeBytesPerSec), accent: PulseTheme.powerAmber)
                StatCell(title: store.t("Read IOPS"), value: String(format: "%.0f/s", disk.readOpsPerSec))
                StatCell(title: store.t("Write IOPS"), value: String(format: "%.0f/s", disk.writeOpsPerSec))
            }
            .padding(14)
            .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 10))

            if !disk.volumes.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text(store.t("Mounted Volumes"))
                        .font(.system(size: 13, weight: .semibold))
                    ForEach(disk.volumes) { vol in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(vol.name)
                                    .font(.system(size: 12.5, weight: .medium))
                                Text(vol.mountPath)
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text(store.tf("%@ free of %@", TelemetryFormatters.bytes(vol.availableBytes), TelemetryFormatters.bytes(vol.totalBytes)))
                                    .font(.system(size: 11.5).monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            ProgressView(value: vol.usedPercent, total: 100)
                                .tint(vol.usedPercent > 85 ? PulseTheme.memoryRed : PulseTheme.diskGreen)
                        }
                    }
                }
                .padding(14)
                .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 10))
            }
        }
    }

    // MARK: - Network Detail Panel

    private var networkDetailPanel: some View {
        let net = store.snapshot.network
        return VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(store.t("Network"))
                    .font(.system(size: 26, weight: .bold))
                Text(net.primaryInterface?.displayName ?? store.t("Active Network Interfaces"))
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
            }

            LiveAreaChart(
                series: [
                    ChartSeries(
                        label: "\(store.t("Download")) (\(TelemetryFormatters.bitsPerSecond(net.totalDownloadBytesPerSec)))",
                        values: store.netDownHistory,
                        color: PulseTheme.netDownCyan
                    ),
                    ChartSeries(
                        label: "\(store.t("Upload")) (\(TelemetryFormatters.bitsPerSecond(net.totalUploadBytesPerSec)))",
                        values: store.netUpHistory,
                        color: PulseTheme.netUpIndigo
                    )
                ],
                maxValue: nil,
                windowSeconds: store.chartWindowSeconds,
                yAxisFormatter: { TelemetryFormatters.bitsPerSecond($0) }
            )
            .frame(height: 240)
            .contentShape(Rectangle())
            .onTapGesture(count: 2) { store.enterFloatingMonitorMode() }
            .help(store.t("Double-click chart to switch to Floating Monitor Mode"))

            VStack(alignment: .leading, spacing: 8) {
                Text(store.t("Interfaces"))
                    .font(.system(size: 13, weight: .semibold))
                ForEach(net.interfaces.prefix(6)) { iface in
                    HStack {
                        Circle()
                            .fill(iface.isUp ? PulseTheme.memoryGreen : Color.secondary.opacity(0.4))
                            .frame(width: 8, height: 8)
                        Text(iface.displayName)
                            .font(.system(size: 12.5, weight: .medium))
                        if let ip = iface.ipAddress {
                            Text(ip)
                                .font(.system(size: 11.5).monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("↓ \(TelemetryFormatters.bytesPerSecond(iface.downloadBytesPerSec))")
                            .font(.system(size: 11.5).monospacedDigit())
                            .foregroundStyle(PulseTheme.netDownCyan)
                        Text("↑ \(TelemetryFormatters.bytesPerSecond(iface.uploadBytesPerSec))")
                            .font(.system(size: 11.5).monospacedDigit())
                            .foregroundStyle(PulseTheme.netUpIndigo)
                            .frame(width: 90, alignment: .trailing)
                    }
                    .padding(.vertical, 4)
                }
            }
            .padding(14)
            .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 10))
        }
    }

    // MARK: - Power & Thermal Panel

    private var powerDetailPanel: some View {
        let power = store.snapshot.power
        return VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(store.t("Power & Thermal"))
                    .font(.system(size: 26, weight: .bold))
                Text(store.t("Apple Silicon Battery Health & System Thermal Pressure"))
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
                StatCell(
                    title: store.t("Battery Level"),
                    value: power.batteryPercent.map { "\($0)%" } ?? store.t("Desktop (AC)"),
                    accent: PulseTheme.powerAmber
                )
                StatCell(
                    title: store.t("Power Source"),
                    value: power.isPluggedIn ? store.t(power.isCharging ? "AC (Charging)" : "AC Adapter") : store.t("Battery")
                )
                ThermalStatCell(title: store.t("Thermal State"), stateText: store.t(power.thermalState.rawValue), state: power.thermalState)
                if let mins = power.timeRemainingMinutes {
                    StatCell(title: store.t(power.isCharging ? "Time to Full" : "Time Remaining"), value: "\(mins / 60)h \(mins % 60)m")
                }
            }
            .padding(14)
            .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 10))
        }
    }

    private func zipSum(_ a: [Double], _ b: [Double]) -> [Double] {
        zip(a, b).map(+)
    }
}

private struct MetricSummaryCard: View {
    let title: String
    let primaryValue: String
    let subtitle: String
    var subtitleColor: Color = .secondary
    let sparklineValues: [Double]
    let accentColor: Color
    let maxValue: Double?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.primary)
                    Text(primaryValue)
                        .font(.system(size: 14, weight: .bold).monospacedDigit())
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text(subtitle)
                        .font(.system(size: 10.5))
                        .foregroundStyle(subtitleColor)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                SparklineView(values: sparklineValues, color: accentColor, maxValue: maxValue)
                    .frame(width: 68, height: 36)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(isSelected ? accentColor.opacity(0.16) : Color.primary.opacity(0.03))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(isSelected ? accentColor.opacity(0.75) : Color.primary.opacity(0.08), lineWidth: isSelected ? 1.4 : 1)
            )
        }
        .buttonStyle(.plain)
    }
}

private struct StatCell: View {
    let title: String
    let value: String
    var accent: Color? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 16, weight: .bold).monospacedDigit())
                .foregroundStyle(accent ?? .primary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct ThermalStatCell: View {
    let title: String
    let stateText: String
    let state: ThermalStatus

    var body: some View {
        let color = PulseTheme.thermalColor(state)
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            Text(stateText)
                .font(.system(size: 12, weight: .semibold))
                .padding(.horizontal, 9)
                .padding(.vertical, 3)
                .background(color.opacity(0.22), in: Capsule())
                .foregroundStyle(color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct LegendDot: View {
    let color: Color
    let text: String

    var body: some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(text)
                .font(.system(size: 11.5).monospacedDigit())
                .foregroundStyle(.secondary)
        }
    }
}
