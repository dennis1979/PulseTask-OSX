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
                        title: "CPU",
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
                        title: "Memory",
                        primaryValue: "\(TelemetryFormatters.bytes(store.snapshot.memory.usedBytes)) / \(TelemetryFormatters.bytes(store.snapshot.memory.totalBytes))",
                        subtitle: "Pressure: \(store.snapshot.memory.pressureLevel.rawValue)",
                        subtitleColor: PulseTheme.pressureColor(store.snapshot.memory.pressureLevel),
                        sparklineValues: store.memoryHistory,
                        accentColor: PulseTheme.pressureColor(store.snapshot.memory.pressureLevel),
                        maxValue: 100,
                        isSelected: store.selectedMetric == .memory
                    ) {
                        store.selectedMetric = .memory
                    }

                    MetricSummaryCard(
                        title: "GPU",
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
                        title: "Disk (SSD)",
                        primaryValue: TelemetryFormatters.bytesPerSecond(store.snapshot.disk.totalBytesPerSec),
                        subtitle: "R \(TelemetryFormatters.bytesPerSecond(store.snapshot.disk.readBytesPerSec)) · W \(TelemetryFormatters.bytesPerSecond(store.snapshot.disk.writeBytesPerSec))",
                        sparklineValues: zipSum(store.diskReadHistory, store.diskWriteHistory),
                        accentColor: PulseTheme.diskGreen,
                        maxValue: nil,
                        isSelected: store.selectedMetric == .disk
                    ) {
                        store.selectedMetric = .disk
                    }

                    MetricSummaryCard(
                        title: "Network",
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
                        title: "Power & Thermal",
                        primaryValue: powerCardPrimary,
                        subtitle: store.snapshot.power.thermalState.rawValue,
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
            .frame(width: 248)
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
            return "Apple \(cores)-Core"
        }
        return store.hardwareProfile.gpuName
    }

    private var powerCardPrimary: String {
        if let pct = store.snapshot.power.batteryPercent {
            return "\(pct)%\(store.snapshot.power.isCharging ? " ⚡" : "")"
        }
        return "AC Power"
    }

    // MARK: - CPU Detail Panel

    private var cpuDetailPanel: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("CPU")
                        .font(.system(size: 26, weight: .bold))
                    Text("\(store.hardwareProfile.chipName) — \(store.hardwareProfile.coreSummary)")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Picker("CPU View", selection: $store.cpuViewMode) {
                    ForEach(CPUChartMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 270)
            }

            switch store.cpuViewMode {
            case .overall:
                LiveAreaChart(
                    series: [
                        ChartSeries(
                            label: String(format: "Total Utilization (%.1f%%)", store.snapshot.cpu.totalPercent),
                            values: store.cpuTotalHistory,
                            color: PulseTheme.pCoreBlue
                        )
                    ]
                )
                .frame(height: 270)

            case .peClusters:
                LiveAreaChart(
                    series: [
                        ChartSeries(
                            label: String(format: "Performance Cores (%.0f%%)", store.snapshot.cpu.performanceClusterPercent),
                            values: store.cpuPClusterHistory,
                            color: PulseTheme.pCoreBlue
                        ),
                        ChartSeries(
                            label: String(format: "Efficiency Cores (%.0f%%)", store.snapshot.cpu.efficiencyClusterPercent),
                            values: store.cpuEClusterHistory,
                            color: PulseTheme.eCoreTeal
                        )
                    ]
                )
                .frame(height: 270)

            case .allCores:
                let columns = [GridItem(.adaptive(minimum: 130, maximum: 180), spacing: 10)]
                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(store.snapshot.cpu.perCore) { core in
                        let color = core.cluster == .performance ? PulseTheme.pCoreBlue : PulseTheme.eCoreTeal
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("Core \(core.id)")
                                    .font(.system(size: 11.5, weight: .semibold))
                                Spacer()
                                Text(core.cluster.rawValue)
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
            }

            // Bottom stats grid matching mockup
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 4), spacing: 12) {
                StatCell(title: "Utilization", value: String(format: "%.0f%%", store.snapshot.cpu.totalPercent))
                StatCell(title: "P-Cores", value: String(format: "%.0f%%", store.snapshot.cpu.performanceClusterPercent), accent: PulseTheme.pCoreBlue)
                StatCell(title: "E-Cores", value: String(format: "%.0f%%", store.snapshot.cpu.efficiencyClusterPercent), accent: PulseTheme.eCoreTeal)
                StatCell(title: "Load Avg", value: String(format: "%.2f", store.snapshot.cpu.loadAverage1m))
                StatCell(
                    title: store.capabilities.supportsFullProcessList ? "Processes" : "Running Apps",
                    value: store.capabilities.supportsFullProcessList
                        ? "\(store.processSnapshot.totalProcessCount)"
                        : "\(store.snapshot.runningApps.count)"
                )
                StatCell(
                    title: "User / Sys",
                    value: String(format: "%.0f%% / %.0f%%", store.snapshot.cpu.userPercent, store.snapshot.cpu.systemPercent)
                )
                StatCell(title: "Uptime", value: TelemetryFormatters.uptime(store.snapshot.cpu.uptimeSeconds))
                ThermalStatCell(state: store.snapshot.power.thermalState)
            }
            .padding(14)
            .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 10))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
            )
        }
    }

    // MARK: - Unified Memory Detail Panel

    private var memoryDetailPanel: some View {
        let mem = store.snapshot.memory
        let pressureColor = PulseTheme.pressureColor(mem.pressureLevel)
        return VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Unified Memory")
                        .font(.system(size: 26, weight: .bold))
                    Text("\(TelemetryFormatters.bytes(mem.totalBytes)) Apple Silicon Unified Memory")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text("Pressure: \(mem.pressureLevel.rawValue)")
                    .font(.system(size: 12, weight: .semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(pressureColor.opacity(0.22), in: Capsule())
                    .foregroundStyle(pressureColor)
            }

            LiveAreaChart(
                series: [
                    ChartSeries(
                        label: String(format: "Memory Used (%.1f%%)", mem.usedPercent),
                        values: store.memoryHistory,
                        color: pressureColor
                    )
                ]
            )
            .frame(height: 240)

            // Memory Composition Bar
            VStack(alignment: .leading, spacing: 8) {
                Text("Memory Composition")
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
                    LegendDot(color: PulseTheme.pCoreBlue, text: "App \(TelemetryFormatters.bytes(mem.appMemoryBytes))")
                    LegendDot(color: PulseTheme.powerAmber, text: "Wired \(TelemetryFormatters.bytes(mem.wiredBytes))")
                    LegendDot(color: PulseTheme.gpuPurple, text: "Compressed \(TelemetryFormatters.bytes(mem.compressedBytes))")
                    LegendDot(color: PulseTheme.eCoreTeal, text: "Cached \(TelemetryFormatters.bytes(mem.cachedFilesBytes))")
                }
            }
            .padding(14)
            .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 10))

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 4), spacing: 12) {
                StatCell(title: "In Use", value: TelemetryFormatters.bytes(mem.usedBytes))
                StatCell(title: "Swap Used", value: TelemetryFormatters.bytes(mem.swapUsedBytes), accent: mem.swapUsedBytes > 1_073_741_824 ? PulseTheme.memoryAmber : nil)
                StatCell(title: "Swap Total", value: TelemetryFormatters.bytes(mem.swapTotalBytes))
                StatCell(title: "Free", value: TelemetryFormatters.bytes(mem.freeBytes))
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
                Text("Apple GPU")
                    .font(.system(size: 26, weight: .bold))
                Text("\(store.hardwareProfile.gpuName)\(store.hardwareProfile.gpuCoreCount.map { " · \($0) GPU Cores" } ?? "")")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
            }

            LiveAreaChart(
                series: [
                    ChartSeries(
                        label: String(format: "Device Utilization (%.0f%%)", gpu.deviceUtilizationPercent),
                        values: store.gpuHistory,
                        color: PulseTheme.gpuPurple
                    ),
                    ChartSeries(
                        label: String(format: "Renderer (%.0f%%)", gpu.rendererUtilizationPercent),
                        values: store.gpuRendererHistory,
                        color: PulseTheme.pCoreBlue
                    )
                ]
            )
            .frame(height: 260)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 4), spacing: 12) {
                StatCell(title: "Device Util", value: String(format: "%.0f%%", gpu.deviceUtilizationPercent), accent: PulseTheme.gpuPurple)
                StatCell(title: "Renderer", value: String(format: "%.0f%%", gpu.rendererUtilizationPercent))
                StatCell(title: "Tiler", value: String(format: "%.0f%%", gpu.tilerUtilizationPercent))
                StatCell(title: "Max Working Set", value: TelemetryFormatters.bytes(store.hardwareProfile.gpuRecommendedMaxWorkingSetBytes))
                StatCell(title: "In-Use GPU Mem", value: TelemetryFormatters.bytes(gpu.inUseSystemMemoryBytes))
                StatCell(title: "Allocated GPU Mem", value: TelemetryFormatters.bytes(gpu.allocatedSystemMemoryBytes))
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
                Text("Disk (SSD)")
                    .font(.system(size: 26, weight: .bold))
                Text("Apple Silicon NVMe Storage Throughput & Volumes")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
            }

            LiveAreaChart(
                series: [
                    ChartSeries(
                        label: "Read (\(TelemetryFormatters.bytesPerSecond(disk.readBytesPerSec)))",
                        values: store.diskReadHistory,
                        color: PulseTheme.diskGreen
                    ),
                    ChartSeries(
                        label: "Write (\(TelemetryFormatters.bytesPerSecond(disk.writeBytesPerSec)))",
                        values: store.diskWriteHistory,
                        color: PulseTheme.powerAmber
                    )
                ],
                maxValue: nil,
                yAxisFormatter: { TelemetryFormatters.bytesPerSecond($0) }
            )
            .frame(height: 240)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 4), spacing: 12) {
                StatCell(title: "Read Speed", value: TelemetryFormatters.bytesPerSecond(disk.readBytesPerSec), accent: PulseTheme.diskGreen)
                StatCell(title: "Write Speed", value: TelemetryFormatters.bytesPerSecond(disk.writeBytesPerSec), accent: PulseTheme.powerAmber)
                StatCell(title: "Read IOPS", value: String(format: "%.0f/s", disk.readOpsPerSec))
                StatCell(title: "Write IOPS", value: String(format: "%.0f/s", disk.writeOpsPerSec))
            }
            .padding(14)
            .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 10))

            if !disk.volumes.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Mounted Volumes")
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
                                Text("\(TelemetryFormatters.bytes(vol.availableBytes)) free of \(TelemetryFormatters.bytes(vol.totalBytes))")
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
                Text("Network")
                    .font(.system(size: 26, weight: .bold))
                Text(net.primaryInterface?.displayName ?? "Active Network Interfaces")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
            }

            LiveAreaChart(
                series: [
                    ChartSeries(
                        label: "Download (\(TelemetryFormatters.bitsPerSecond(net.totalDownloadBytesPerSec)))",
                        values: store.netDownHistory,
                        color: PulseTheme.netDownCyan
                    ),
                    ChartSeries(
                        label: "Upload (\(TelemetryFormatters.bitsPerSecond(net.totalUploadBytesPerSec)))",
                        values: store.netUpHistory,
                        color: PulseTheme.netUpIndigo
                    )
                ],
                maxValue: nil,
                yAxisFormatter: { TelemetryFormatters.bitsPerSecond($0) }
            )
            .frame(height: 240)

            VStack(alignment: .leading, spacing: 8) {
                Text("Interfaces")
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
                Text("Power & Thermal")
                    .font(.system(size: 26, weight: .bold))
                Text("Apple Silicon Battery Health & System Thermal Pressure")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
                StatCell(
                    title: "Battery Level",
                    value: power.batteryPercent.map { "\($0)%" } ?? "Desktop (AC)",
                    accent: PulseTheme.powerAmber
                )
                StatCell(
                    title: "Power Source",
                    value: power.isPluggedIn ? (power.isCharging ? "AC (Charging)" : "AC Adapter") : "Battery"
                )
                ThermalStatCell(state: power.thermalState)
                if let mins = power.timeRemainingMinutes {
                    StatCell(title: power.isCharging ? "Time to Full" : "Time Remaining", value: "\(mins / 60)h \(mins % 60)m")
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
    let state: ThermalStatus

    var body: some View {
        let color = PulseTheme.thermalColor(state)
        VStack(alignment: .leading, spacing: 4) {
            Text("Thermal State")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            Text(state.rawValue)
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
