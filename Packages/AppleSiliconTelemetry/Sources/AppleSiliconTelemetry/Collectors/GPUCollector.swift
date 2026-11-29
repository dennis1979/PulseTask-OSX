import Foundation
import IOKit
import Metal

/// Sandbox-safe Apple Silicon GPU collector via public IOKit `IOAccelerator` and `Metal`.
final class GPUCollector: @unchecked Sendable {
    private let metalDevice: MTLDevice?

    init() {
        self.metalDevice = MTLCreateSystemDefaultDevice()
    }

    func sample() -> GPUTelemetry {
        let metalAllocated = UInt64(metalDevice?.currentAllocatedSize ?? 0)

        guard let matching = IOServiceMatching("IOAccelerator") else {
            return GPUTelemetry(
                deviceUtilizationPercent: 0,
                rendererUtilizationPercent: 0,
                tilerUtilizationPercent: 0,
                inUseSystemMemoryBytes: 0,
                allocatedSystemMemoryBytes: 0,
                metalCurrentAllocatedBytes: metalAllocated,
                isUtilizationAvailable: false
            )
        }

        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS else {
            return GPUTelemetry(
                deviceUtilizationPercent: 0,
                rendererUtilizationPercent: 0,
                tilerUtilizationPercent: 0,
                inUseSystemMemoryBytes: 0,
                allocatedSystemMemoryBytes: 0,
                metalCurrentAllocatedBytes: metalAllocated,
                isUtilizationAvailable: false
            )
        }
        defer { IOObjectRelease(iterator) }

        var deviceUtil: Double = 0
        var rendererUtil: Double = 0
        var tilerUtil: Double = 0
        var inUseMem: UInt64 = 0
        var allocMem: UInt64 = 0
        var foundStats = false

        var service = IOIteratorNext(iterator)
        while service != 0 {
            defer {
                IOObjectRelease(service)
                service = IOIteratorNext(iterator)
            }
            guard let unmanaged = IORegistryEntryCreateCFProperty(
                service,
                "PerformanceStatistics" as CFString,
                kCFAllocatorDefault,
                0
            ) else {
                continue
            }
            if let dict = unmanaged.takeRetainedValue() as? [String: Any] {
                if let val = (dict["Device Utilization %"] as? NSNumber)?.doubleValue {
                    deviceUtil = max(deviceUtil, val)
                    foundStats = true
                }
                if let val = (dict["Renderer Utilization %"] as? NSNumber)?.doubleValue {
                    rendererUtil = max(rendererUtil, val)
                    foundStats = true
                }
                if let val = (dict["Tiler Utilization %"] as? NSNumber)?.doubleValue {
                    tilerUtil = max(tilerUtil, val)
                    foundStats = true
                }
                if let val = (dict["In use system memory"] as? NSNumber)?.uint64Value {
                    inUseMem = max(inUseMem, val)
                }
                if let val = (dict["Alloc system memory"] as? NSNumber)?.uint64Value {
                    allocMem = max(allocMem, val)
                }
            }
        }

        return GPUTelemetry(
            deviceUtilizationPercent: min(100, max(0, deviceUtil)),
            rendererUtilizationPercent: min(100, max(0, rendererUtil)),
            tilerUtilizationPercent: min(100, max(0, tilerUtil)),
            inUseSystemMemoryBytes: inUseMem,
            allocatedSystemMemoryBytes: allocMem,
            metalCurrentAllocatedBytes: metalAllocated,
            isUtilizationAvailable: foundStats
        )
    }
}
