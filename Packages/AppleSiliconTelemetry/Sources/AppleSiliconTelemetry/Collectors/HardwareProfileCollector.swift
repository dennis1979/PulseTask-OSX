import Foundation
import IOKit
import Metal

public enum HardwareProfileCollector {
    public static func collect() -> AppleSiliconProfile {
        let chipName = SysctlHelper.string(for: "machdep.cpu.brand_string") ?? "Apple Silicon"
        let perfLevels = Int(SysctlHelper.int32(for: "hw.nperflevels") ?? 1)

        var pCores = 0
        var eCores = 0
        if perfLevels >= 2 {
            // On Apple Silicon, perflevel0 is Performance and perflevel1 is Efficiency.
            for level in 0..<perfLevels {
                let name = SysctlHelper.string(for: "hw.perflevel\(level).name")?.lowercased() ?? ""
                let count = Int(SysctlHelper.int32(for: "hw.perflevel\(level).physicalcpu") ?? 0)
                if name.contains("performance") {
                    pCores += count
                } else if name.contains("efficiency") {
                    eCores += count
                }
            }
        }

        let totalCores = Int(SysctlHelper.int32(for: "hw.logicalcpu") ?? Int32(ProcessInfo.processInfo.processorCount))
        if pCores == 0 && eCores == 0 {
            pCores = totalCores
        }

        let totalMemory = SysctlHelper.uint64(for: "hw.memsize") ?? ProcessInfo.processInfo.physicalMemory

        let metalDevice = MTLCreateSystemDefaultDevice()
        let gpuName = metalDevice?.name ?? "\(chipName) GPU"
        let recommendedWorkingSet = metalDevice?.recommendedMaxWorkingSetSize ?? 0
        let gpuCoreCount = queryIOKitGPUCoreCount()

        return AppleSiliconProfile(
            chipName: chipName,
            performanceCoreCount: pCores,
            efficiencyCoreCount: eCores,
            totalCoreCount: totalCores,
            totalMemoryBytes: totalMemory,
            gpuName: gpuName,
            gpuCoreCount: gpuCoreCount,
            gpuRecommendedMaxWorkingSetBytes: recommendedWorkingSet
        )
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
