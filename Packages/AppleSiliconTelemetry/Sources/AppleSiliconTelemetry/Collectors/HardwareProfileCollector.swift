import Foundation
import IOKit
import Metal

public enum HardwareProfileCollector {
    public static func collect() -> AppleSiliconProfile {
        let chipName = SysctlHelper.string(for: "machdep.cpu.brand_string") ?? "Apple Silicon"
        let perfLevels = Int(SysctlHelper.int32(for: "hw.nperflevels") ?? 1)

        let levelCounts = (0..<max(0, perfLevels)).map { level in
            Int(SysctlHelper.int32(for: "hw.perflevel\(level).physicalcpu") ?? 0)
        }
        let clusters = splitClusters(levelCoreCounts: levelCounts)

        let totalCores = Int(SysctlHelper.int32(for: "hw.logicalcpu") ?? Int32(ProcessInfo.processInfo.processorCount))
        let hasClusters = clusters.performance + clusters.efficiency > 0

        let totalMemory = SysctlHelper.uint64(for: "hw.memsize") ?? ProcessInfo.processInfo.physicalMemory

        let metalDevice = MTLCreateSystemDefaultDevice()
        let gpuName = metalDevice?.name ?? "\(chipName) GPU"
        let recommendedWorkingSet = metalDevice?.recommendedMaxWorkingSetSize ?? 0
        let gpuCoreCount = queryIOKitGPUCoreCount()

        return AppleSiliconProfile(
            chipName: chipName,
            performanceCoreCount: hasClusters ? clusters.performance : totalCores,
            efficiencyCoreCount: clusters.efficiency,
            totalCoreCount: totalCores,
            totalMemoryBytes: totalMemory,
            gpuName: gpuName,
            gpuCoreCount: gpuCoreCount,
            gpuRecommendedMaxWorkingSetBytes: recommendedWorkingSet
        )
    }

    /// Splits core counts into the fast and slow cluster by performance level, where level 0 is always the fastest.
    /// Level names are not reliable: M5 reports "Super" / "Efficiency" and M5 Pro / Max report "Super" / "Performance".
    static func splitClusters(levelCoreCounts: [Int]) -> (performance: Int, efficiency: Int) {
        guard levelCoreCounts.count >= 2 else { return (0, 0) }
        return (levelCoreCounts[0], levelCoreCounts.dropFirst().reduce(0, +))
    }

    private static func queryIOKitGPUCoreCount() -> Int? {
        guard let matching = IOServiceMatching("IOAccelerator") else { return nil }
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS else {
            return nil
        }
        defer { IOObjectRelease(iterator) }

        var service = IOIteratorNext(iterator)
        while service != 0 {
            defer {
                IOObjectRelease(service)
                service = IOIteratorNext(iterator)
            }
            if let prop = IORegistryEntryCreateCFProperty(service, "gpu-core-count" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() {
                if let number = prop as? NSNumber {
                    return number.intValue
                }
            }
        }
        return nil
    }
}
