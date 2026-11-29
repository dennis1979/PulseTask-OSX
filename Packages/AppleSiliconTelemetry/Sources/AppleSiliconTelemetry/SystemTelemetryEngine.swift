import Foundation

/// Coordinated actor for sampling all sandbox-safe Apple Silicon system metrics off the main thread.
public actor SystemTelemetryEngine {
    public nonisolated let hardwareProfile: AppleSiliconProfile

    private let cpuCollector: CPUCollector
    private let memoryCollector: MemoryCollector
    private let gpuCollector: GPUCollector
    private let diskCollector: DiskCollector
    private let networkCollector: NetworkCollector
    private let powerCollector: PowerThermalCollector

    public init(profile: AppleSiliconProfile? = nil) {
        let resolvedProfile = profile ?? HardwareProfileCollector.collect()
        self.hardwareProfile = resolvedProfile
        self.cpuCollector = CPUCollector(profile: resolvedProfile)
        self.memoryCollector = MemoryCollector(profile: resolvedProfile)
        self.gpuCollector = GPUCollector()
        self.diskCollector = DiskCollector()
        self.networkCollector = NetworkCollector()
        self.powerCollector = PowerThermalCollector()
    }

    /// Samples all hardware telemetry off-main-actor and merges with workspace apps.
    public func sample(runningApps: [WorkspaceAppInfo]) -> SystemTelemetrySnapshot {
        let now = Date()
        let cpu = cpuCollector.sample()
        let memory = memoryCollector.sample()
        let gpu = gpuCollector.sample()
        let disk = diskCollector.sample(now: now)
        let network = networkCollector.sample(now: now)
        let power = powerCollector.sample()

        return SystemTelemetrySnapshot(
            timestamp: now,
            cpu: cpu,
            memory: memory,
            gpu: gpu,
            disk: disk,
            network: network,
            power: power,
            runningApps: runningApps
        )
    }
}

public enum TelemetryFormatters {
    public static func bytes(_ value: UInt64) -> String {
        let gb = Double(value) / 1_073_741_824.0
        if gb >= 100 {
            return String(format: "%.0f GB", gb)
        } else if gb >= 1.0 {
            return String(format: "%.2f GB", gb)
        }
        let mb = Double(value) / 1_048_576.0
        if mb >= 1.0 {
            return String(format: "%.0f MB", mb)
        }
        let kb = Double(value) / 1_024.0
        return String(format: "%.0f KB", kb)
    }

    public static func bytesPerSecond(_ value: Double) -> String {
        if value >= 1_073_741_824.0 {
            return String(format: "%.2f GB/s", value / 1_073_741_824.0)
        } else if value >= 1_048_576.0 {
            return String(format: "%.1f MB/s", value / 1_048_576.0)
        } else if value >= 1_024.0 {
            return String(format: "%.0f KB/s", value / 1_024.0)
        }
        return "0 KB/s"
    }

    public static func bitsPerSecond(_ bytesPerSec: Double) -> String {
        let bitsPerSec = bytesPerSec * 8.0
        if bitsPerSec >= 1_000_000_000.0 {
            return String(format: "%.2f Gbps", bitsPerSec / 1_000_000_000.0)
        } else if bitsPerSec >= 1_000_000.0 {
            return String(format: "%.1f Mbps", bitsPerSec / 1_000_000.0)
        } else if bitsPerSec >= 1_000.0 {
            return String(format: "%.0f Kbps", bitsPerSec / 1_000.0)
        }
        return "0 Kbps"
    }

    public static func uptime(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds))
        let days = total / 86_400
        let hours = (total % 86_400) / 3_600
        let minutes = (total % 3_600) / 60
        let secs = total % 60
        return String(format: "%d:%02d:%02d:%02d", days, hours, minutes, secs)
    }
}
