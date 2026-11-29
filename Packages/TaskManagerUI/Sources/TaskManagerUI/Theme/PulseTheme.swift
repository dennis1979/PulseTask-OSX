import AppleSiliconTelemetry
import SwiftUI

public enum PulseTheme {
    public static let pCoreBlue = Color(red: 0.24, green: 0.56, blue: 0.98)
    public static let eCoreTeal = Color(red: 0.20, green: 0.83, blue: 0.74)
    public static let memoryGreen = Color(red: 0.22, green: 0.78, blue: 0.45)
    public static let memoryAmber = Color(red: 0.96, green: 0.65, blue: 0.14)
    public static let memoryRed = Color(red: 0.92, green: 0.28, blue: 0.28)
    public static let gpuPurple = Color(red: 0.68, green: 0.42, blue: 0.98)
    public static let diskGreen = Color(red: 0.30, green: 0.84, blue: 0.46)
    public static let netDownCyan = Color(red: 0.22, green: 0.74, blue: 0.97)
    public static let netUpIndigo = Color(red: 0.52, green: 0.55, blue: 0.98)
    public static let powerAmber = Color(red: 0.95, green: 0.68, blue: 0.22)

    public static func pressureColor(_ level: MemoryPressureLevel) -> Color {
        switch level {
        case .normal: return memoryGreen
        case .warning: return memoryAmber
        case .critical: return memoryRed
        }
    }

    public static func thermalColor(_ state: ThermalStatus) -> Color {
        switch state {
        case .nominal: return memoryGreen
        case .fair: return memoryAmber
        case .serious: return Color.orange
        case .critical: return memoryRed
        }
    }

    /// Windows 11-inspired translucent heatmap fill for process resource cells.
    public static func heatmapColor(ratio: Double) -> Color {
        let clamped = max(0, min(1, ratio))
        switch clamped {
        case ..<0.08:
            return .clear
        case 0.08..<0.22:
            return Color(red: 0.85, green: 0.66, blue: 0.15).opacity(0.28)
        case 0.22..<0.48:
            return Color(red: 0.86, green: 0.44, blue: 0.14).opacity(0.48)
        default:
            return Color(red: 0.80, green: 0.20, blue: 0.20).opacity(0.58)
        }
    }

    public static func cpuHeatmap(percent: Double) -> Color {
        heatmapColor(ratio: percent / 65.0)
    }

    public static func memoryHeatmap(bytes: UInt64, totalBytes: UInt64) -> Color {
        guard totalBytes > 0 else { return .clear }
        let ratio = (Double(bytes) / Double(totalBytes)) * 2.4
        return heatmapColor(ratio: ratio)
    }

    public static func diskHeatmap(bytesPerSec: Double) -> Color {
        // Highlight starting around 5 MB/s, hot above 40 MB/s
        heatmapColor(ratio: bytesPerSec / 45_000_000.0)
    }
}

public struct ArchitectureBadge: View {
    public let architecture: CPUArchitecture

    public init(architecture: CPUArchitecture) {
        self.architecture = architecture
    }

    public var body: some View {
        Text(architecture.rawValue)
            .font(.system(size: 10.5, weight: .medium))
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(backgroundColor, in: Capsule())
            .foregroundStyle(foregroundColor)
    }

    private var backgroundColor: Color {
        switch architecture {
        case .appleSilicon:
            return PulseTheme.pCoreBlue.opacity(0.20)
        case .rosettaIntel:
            return PulseTheme.powerAmber.opacity(0.24)
        case .unknown:
            return Color.secondary.opacity(0.18)
        }
    }

    private var foregroundColor: Color {
        switch architecture {
        case .appleSilicon:
            return Color(red: 0.56, green: 0.78, blue: 1.0)
        case .rosettaIntel:
            return Color(red: 1.0, green: 0.80, blue: 0.36)
        case .unknown:
            return .secondary
        }
    }
}
