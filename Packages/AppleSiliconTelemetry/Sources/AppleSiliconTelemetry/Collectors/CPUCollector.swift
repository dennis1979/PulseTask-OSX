import Darwin
import Foundation

/// Sandbox-safe Apple Silicon CPU collector using `host_processor_info(PROCESSOR_CPU_LOAD_INFO)`.
final class CPUCollector: @unchecked Sendable {
    private struct CoreTicks {
        // Kept as 32-bit so that wrapping subtraction stays correct when the kernel counters overflow.
        let user: UInt32
        let system: UInt32
        let idle: UInt32
        let nice: UInt32
    }

    private var previousTicks: [CoreTicks] = []
    private let efficiencyCoreCount: Int
    private let performanceCoreCount: Int
    private let bootDate: Date?
    /// `mach_host_self()` adds a send-right reference on every call, so it is fetched only once.
    private let hostPort = mach_host_self()

    init(profile: AppleSiliconProfile) {
        self.efficiencyCoreCount = profile.efficiencyCoreCount
        self.performanceCoreCount = profile.performanceCoreCount
        self.bootDate = SysctlHelper.bootTime()
    }

    func sample() -> CPUTelemetry {
        var cpuCount: natural_t = 0
        var cpuInfoPtr: processor_info_array_t?
        var numCpuInfo: mach_msg_type_number_t = 0

        let result = host_processor_info(
            hostPort,
            PROCESSOR_CPU_LOAD_INFO,
            &cpuCount,
            &cpuInfoPtr,
            &numCpuInfo
        )

        guard result == KERN_SUCCESS, let cpuInfo = cpuInfoPtr else {
            return .empty
        }

        defer {
            let byteSize = vm_size_t(numCpuInfo) * vm_size_t(MemoryLayout<integer_t>.stride)
            vm_deallocate(mach_task_self_, vm_address_t(bitPattern: cpuInfo), byteSize)
        }

        let coreCount = Int(cpuCount)
        var currentTicks: [CoreTicks] = []
        currentTicks.reserveCapacity(coreCount)

        let stride = Int(CPU_STATE_MAX)
        for i in 0..<coreCount {
            let base = i * stride
            let user = UInt32(bitPattern: cpuInfo[base + Int(CPU_STATE_USER)])
            let system = UInt32(bitPattern: cpuInfo[base + Int(CPU_STATE_SYSTEM)])
            let idle = UInt32(bitPattern: cpuInfo[base + Int(CPU_STATE_IDLE)])
            let nice = UInt32(bitPattern: cpuInfo[base + Int(CPU_STATE_NICE)])
            currentTicks.append(CoreTicks(user: user, system: system, idle: idle, nice: nice))
        }

        defer { previousTicks = currentTicks }

        var perCore: [CoreUsage] = []
        perCore.reserveCapacity(coreCount)

        var totalUserTicks: Double = 0
        var totalSysTicks: Double = 0
        var totalAllTicks: Double = 0

        var eSum: Double = 0
        var eCount = 0
        var pSum: Double = 0
        var pCount = 0

        // On Apple Silicon XNU, Efficiency cores occupy the lowest CPU indices (0 ..< eCount)
        // and Performance cores occupy the upper indices (eCount ..< eCount + pCount).
        let hasSplitClusters = efficiencyCoreCount > 0 && performanceCoreCount > 0 && (efficiencyCoreCount + performanceCoreCount == coreCount)

        for i in 0..<coreCount {
            let cluster: CoreCluster = (hasSplitClusters && i < efficiencyCoreCount) ? .efficiency : .performance

            let cur = currentTicks[i]
            let prev = i < previousTicks.count ? previousTicks[i] : cur

            let dUser = Double(cur.user &- prev.user) + Double(cur.nice &- prev.nice)
            let dSys = Double(cur.system &- prev.system)
            let dIdle = Double(cur.idle &- prev.idle)
            let dTotal = dUser + dSys + dIdle

            let userPct = dTotal > 0 ? (dUser / dTotal) * 100.0 : 0
            let sysPct = dTotal > 0 ? (dSys / dTotal) * 100.0 : 0
            let idlePct = dTotal > 0 ? (dIdle / dTotal) * 100.0 : 100.0

            let coreUsage = CoreUsage(
                id: i,
                cluster: cluster,
                userPercent: userPct,
                systemPercent: sysPct,
                idlePercent: idlePct
            )
            perCore.append(coreUsage)

            totalUserTicks += dUser
            totalSysTicks += dSys
            totalAllTicks += dTotal

            if cluster == .efficiency {
                eSum += coreUsage.totalPercent
                eCount += 1
            } else {
                pSum += coreUsage.totalPercent
                pCount += 1
            }
        }

        let userTotalPct = totalAllTicks > 0 ? (totalUserTicks / totalAllTicks) * 100.0 : 0
        let sysTotalPct = totalAllTicks > 0 ? (totalSysTicks / totalAllTicks) * 100.0 : 0
        let totalPct = min(100.0, max(0.0, userTotalPct + sysTotalPct))

        let pClusterPct = pCount > 0 ? (pSum / Double(pCount)) : totalPct
        let eClusterPct = eCount > 0 ? (eSum / Double(eCount)) : 0

        let loads = SysctlHelper.loadAverages()
        let uptime = bootDate.map { max(0, Date().timeIntervalSince($0)) } ?? ProcessInfo.processInfo.systemUptime

        return CPUTelemetry(
            totalPercent: totalPct,
            userPercent: userTotalPct,
            systemPercent: sysTotalPct,
            performanceClusterPercent: pClusterPct,
            efficiencyClusterPercent: eClusterPct,
            perCore: perCore,
            loadAverage1m: loads.0,
            loadAverage5m: loads.1,
            loadAverage15m: loads.2,
            uptimeSeconds: uptime
        )
    }
}
