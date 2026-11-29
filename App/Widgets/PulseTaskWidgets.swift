import AppleSiliconTelemetry
import SwiftUI
import WidgetKit

struct PulseWidgetEntry: TimelineEntry {
    let date: Date
    let chipName: String
    let cpuPercent: Double
    let pCorePercent: Double
    let eCorePercent: Double
    let memoryUsedPercent: Double
    let memoryUsedText: String
    let memoryTotalText: String
    let swapUsedText: String
    let pressureLevel: MemoryPressureLevel
    let gpuPercent: Double
    let thermalState: ThermalStatus
}

private struct SendableBox<Value>: @unchecked Sendable {
    let value: Value
}

struct PulseWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> PulseWidgetEntry {
        PulseWidgetEntry(
            date: Date(),
            chipName: "Apple Silicon",
            cpuPercent: 24,
            pCorePercent: 30,
            eCorePercent: 14,
            memoryUsedPercent: 58,
            memoryUsedText: "18.5 GB",
            memoryTotalText: "32 GB",
            swapUsedText: "0 KB",
            pressureLevel: .normal,
            gpuPercent: 12,
            thermalState: .nominal
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (PulseWidgetEntry) -> Void) {
        if context.isPreview {
            completion(placeholder(in: context))
            return
        }
        let box = SendableBox(value: completion)
        Task {
            let entry = await Self.sampleLiveEntry()
            box.value(entry)
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PulseWidgetEntry>) -> Void) {
        let box = SendableBox(value: completion)
        Task {
            let entry = await Self.sampleLiveEntry()
            let nextUpdate = Calendar.current.date(byAdding: .minute, value: 2, to: entry.date) ?? entry.date.addingTimeInterval(120)
            box.value(Timeline(entries: [entry], policy: .after(nextUpdate)))
        }
    }

    private static func sampleLiveEntry() async -> PulseWidgetEntry {
        let engine = SystemTelemetryEngine()
        _ = await engine.sample(runningApps: [])
        try? await Task.sleep(for: .milliseconds(180))
        let snap = await engine.sample(runningApps: [])
        let profile = engine.hardwareProfile

        return PulseWidgetEntry(
            date: snap.timestamp,
            chipName: profile.chipName,
            cpuPercent: snap.cpu.totalPercent,
            pCorePercent: snap.cpu.performanceClusterPercent,
            eCorePercent: snap.cpu.efficiencyClusterPercent,
            memoryUsedPercent: snap.memory.usedPercent,
            memoryUsedText: TelemetryFormatters.bytes(snap.memory.usedBytes),
            memoryTotalText: TelemetryFormatters.bytes(snap.memory.totalBytes),
            swapUsedText: TelemetryFormatters.bytes(snap.memory.swapUsedBytes),
            pressureLevel: snap.memory.pressureLevel,
            gpuPercent: snap.gpu.deviceUtilizationPercent,
            thermalState: snap.power.thermalState
        )
    }
}

struct PulseTaskWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: PulseWidgetEntry

    var body: some View {
        switch family {
        case .systemSmall:
            smallView
        default:
            mediumView
        }
    }

    private var smallView: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "waveform.path.ecg")
                    .foregroundStyle(Color(red: 0.24, green: 0.56, blue: 0.98))
                Text("PulseTask")
                    .font(.system(size: 11.5, weight: .bold))
                Spacer()
            }

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("CPU")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
                    Text(String(format: "%.0f%%", entry.cpuPercent))
                        .font(.system(size: 22, weight: .bold).monospacedDigit())
                        .foregroundStyle(Color(red: 0.24, green: 0.56, blue: 0.98))
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("GPU")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
                    Text(String(format: "%.0f%%", entry.gpuPercent))
                        .font(.system(size: 16, weight: .bold).monospacedDigit())
                        .foregroundStyle(Color(red: 0.68, green: 0.42, blue: 0.98))
                }
            }

            Spacer()

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("RAM")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(entry.memoryUsedText) / \(entry.memoryTotalText)")
                        .font(.system(size: 10, weight: .semibold).monospacedDigit())
                }
                ProgressView(value: entry.memoryUsedPercent, total: 100)
                    .tint(pressureColor)
            }
        }
        .padding(14)
        .containerBackground(.fill.tertiary, for: .widget)
    }

    private var mediumView: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: "waveform.path.ecg")
                    .foregroundStyle(Color(red: 0.24, green: 0.56, blue: 0.98))
                Text(entry.chipName)
                    .font(.system(size: 13.5, weight: .bold))
                Spacer()
                Text(widgetL10n(entry.thermalState.rawValue))
                    .font(.system(size: 10.5, weight: .semibold))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(thermalColor.opacity(0.22), in: Capsule())
                    .foregroundStyle(thermalColor)
            }

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("CPU")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                    Text(String(format: "%.0f%%", entry.cpuPercent))
                        .font(.system(size: 24, weight: .bold).monospacedDigit())
                    HStack(spacing: 6) {
                        Text(String(format: "P %.0f%%", entry.pCorePercent))
                            .foregroundStyle(Color(red: 0.24, green: 0.56, blue: 0.98))
                        Text(String(format: "E %.0f%%", entry.eCorePercent))
                            .foregroundStyle(Color(red: 0.20, green: 0.83, blue: 0.74))
                    }
                    .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Divider()

                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text(widgetL10n("Unified Memory"))
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(widgetL10n(entry.pressureLevel.rawValue))
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(pressureColor)
                    }
                    Text("\(entry.memoryUsedText) / \(entry.memoryTotalText)")
                        .font(.system(size: 14, weight: .bold).monospacedDigit())
                    ProgressView(value: entry.memoryUsedPercent, total: 100)
                        .tint(pressureColor)
                    HStack {
                        Text("GPU \(Int(entry.gpuPercent))%")
                            .foregroundStyle(Color(red: 0.68, green: 0.42, blue: 0.98))
                        Spacer()
                        Text("\(widgetL10n("Swap")) \(entry.swapUsedText)")
                            .foregroundStyle(.secondary)
                    }
                    .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(14)
        .containerBackground(.fill.tertiary, for: .widget)
    }

    private func widgetL10n(_ key: String) -> String {
        let code = Self.resolvedSystemLanguageCode()
        if let path = Bundle.main.path(forResource: code, ofType: "lproj"),
           let lproj = Bundle(path: path) {
            return lproj.localizedString(forKey: key, value: key, table: nil)
        }
        if let enPath = Bundle.main.path(forResource: "en", ofType: "lproj"),
           let enBundle = Bundle(path: enPath) {
            return enBundle.localizedString(forKey: key, value: key, table: nil)
        }
        return key
    }

    private static func resolvedSystemLanguageCode() -> String {
        for preferred in Locale.preferredLanguages {
            let normalized = preferred.lowercased()
            if normalized.hasPrefix("zh-hant") || normalized.hasPrefix("zh-tw") || normalized.hasPrefix("zh-hk") || normalized.hasPrefix("zh-mo") {
                return "zh-Hant"
            }
            if normalized.hasPrefix("zh-hans") || normalized.hasPrefix("zh-cn") || normalized.hasPrefix("zh-sg") || normalized == "zh" {
                return "zh-Hans"
            }
            if normalized.hasPrefix("ja") {
                return "ja"
            }
            if normalized.hasPrefix("en") {
                return "en"
            }
        }
        return "en"
    }

    private var pressureColor: Color {
        switch entry.pressureLevel {
        case .normal: return Color(red: 0.22, green: 0.78, blue: 0.45)
        case .warning: return Color(red: 0.96, green: 0.65, blue: 0.14)
        case .critical: return Color(red: 0.92, green: 0.28, blue: 0.28)
        }
    }

    private var thermalColor: Color {
        switch entry.thermalState {
        case .nominal: return Color(red: 0.22, green: 0.78, blue: 0.45)
        case .fair: return Color(red: 0.96, green: 0.65, blue: 0.14)
        case .serious: return .orange
        case .critical: return Color(red: 0.92, green: 0.28, blue: 0.28)
        }
    }
}

@main
struct PulseTaskWidgetBundle: WidgetBundle {
    var body: some Widget {
        PulseTaskMonitorWidget()
    }
}

struct PulseTaskMonitorWidget: Widget {
    let kind: String = "PulseTaskMonitorWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PulseWidgetProvider()) { entry in
            PulseTaskWidgetView(entry: entry)
        }
        .configurationDisplayName("Apple Silicon Monitor")
        .description("Live CPU P/E-Core, Unified Memory pressure, GPU, and thermal state.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
