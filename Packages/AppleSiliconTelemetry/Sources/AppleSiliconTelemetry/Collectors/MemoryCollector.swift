import Darwin
import Foundation

/// Sandbox-safe Unified Memory collector matching Activity Monitor's memory breakdown.
final class MemoryCollector: @unchecked Sendable {
    private let totalMemoryBytes: UInt64
    private let pageSize: UInt64
    /// `mach_host_self()` adds a send-right reference on every call, so it is fetched only once.
    private let hostPort: mach_port_t

    init(profile: AppleSiliconProfile) {
        self.totalMemoryBytes = profile.totalMemoryBytes
        let host = mach_host_self()
        self.hostPort = host
        var vmPageSize: vm_size_t = 0
        host_page_size(host, &vmPageSize)
        self.pageSize = vmPageSize > 0 ? UInt64(vmPageSize) : 16_384 // Apple Silicon uses 16KB pages
    }

    func sample() -> MemoryTelemetry {
        var vmStats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)

        let kr = withUnsafeMutablePointer(to: &vmStats) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                host_statistics64(hostPort, HOST_VM_INFO64, intPtr, &count)
            }
        }

        guard kr == KERN_SUCCESS else {
            return .empty
        }

        // Activity Monitor formula:
        // App Memory = (internal_page_count - purgeable_count) * pageSize
        // Wired = wire_count * pageSize
        // Compressed = compressor_page_count * pageSize
        // Cached Files = (external_page_count + purgeable_count) * pageSize
        let internalPages = UInt64(vmStats.internal_page_count)
        let purgeablePages = UInt64(vmStats.purgeable_count)
        let appPages = internalPages > purgeablePages ? (internalPages - purgeablePages) : 0

        let appMemoryBytes = appPages * pageSize
        let wiredBytes = UInt64(vmStats.wire_count) * pageSize
        let compressedBytes = UInt64(vmStats.compressor_page_count) * pageSize
        let cachedFilesBytes = (UInt64(vmStats.external_page_count) + purgeablePages) * pageSize
        let freeBytes = UInt64(vmStats.free_count) * pageSize

        let swap = SysctlHelper.swapUsage()
        let pressureRaw = SysctlHelper.int32(for: "kern.memorystatus_vm_pressure_level") ?? 1
        let pressure: MemoryPressureLevel
        switch pressureRaw {
        case 4...:
            pressure = .critical
        case 2, 3:
            pressure = .warning
        default:
            pressure = .normal
        }

        return MemoryTelemetry(
            totalBytes: totalMemoryBytes,
            appMemoryBytes: appMemoryBytes,
            wiredBytes: wiredBytes,
            compressedBytes: compressedBytes,
            cachedFilesBytes: cachedFilesBytes,
            freeBytes: freeBytes,
            swapUsedBytes: swap.used,
            swapTotalBytes: swap.total,
            pressureLevel: pressure,
            pageIns: UInt64(vmStats.pageins),
            pageOuts: UInt64(vmStats.pageouts)
        )
    }
}
