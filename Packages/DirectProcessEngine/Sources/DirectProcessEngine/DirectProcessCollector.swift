import AppKit
import AppleSiliconTelemetry
import Darwin
import Foundation

public enum DirectProcessError: LocalizedError, Sendable {
    case permissionDenied(pid: pid_t)
    case processNotFound(pid: pid_t)
    case posixFailure(code: Int32)

    public var errorDescription: String? {
        switch self {
        case .permissionDenied(let pid):
            return "Permission denied when controlling process \(pid). Administrator privileges may be required."
        case .processNotFound(let pid):
            return "Process \(pid) no longer exists."
        case .posixFailure(let code):
            return String(cString: strerror(code))
        }
    }
}

/// Non-sandboxed Direct Edition process collector using Darwin `libproc` and `sysctl`.
/// IMPORTANT: This package is intentionally excluded from the Mac App Store (`PulseTask-MAS`) target.
public actor DirectProcessCollector: ProcessTelemetryProvider {
    private struct PreviousSample {
        let timestamp: Date
        let startTime: Int64
        let cpuNanoseconds: UInt64
        let diskReadBytes: UInt64
        let diskWriteBytes: UInt64
    }

    private struct RawProcess {
        let pid: pid_t
        let ppid: pid_t
        let uid: uid_t
        let name: String
        let path: String?
        let cpuPercent: Double
        let memoryBytes: UInt64
        let diskReadPerSec: Double
        let diskWritePerSec: Double
        let threadCount: Int32
        let niceValue: Int32
        let architecture: CPUArchitecture
        let isRestricted: Bool
        let startTime: Int64
    }

    private var previousByPID: [pid_t: PreviousSample] = [:]
    private var uidNameCache: [uid_t: String] = [:]
    private let coreCount: Double
    private let machTicksToNanoseconds: Double
    private let currentUID: uid_t

    public init() {
        var tb = mach_timebase_info_data_t()
        mach_timebase_info(&tb)
        self.machTicksToNanoseconds = tb.denom > 0 ? Double(tb.numer) / Double(tb.denom) : 1.0
        self.coreCount = Double(max(1, ProcessInfo.processInfo.processorCount))
        self.currentUID = getuid()
    }

    public func sampleProcesses(workspaceApps: [WorkspaceAppInfo]) async -> ProcessSnapshot {
        let now = Date()
        let kernelProcesses = listKernelProcesses()
        let validApps = workspaceApps.filter { $0.pid > 0 }
        let appByPID = Dictionary(validApps.map { ($0.pid, $0) }, uniquingKeysWith: { first, _ in first })

        var rawProcesses: [RawProcess] = []
        rawProcesses.reserveCapacity(kernelProcesses.count)

        var nextPrevious: [pid_t: PreviousSample] = [:]
        nextPrevious.reserveCapacity(kernelProcesses.count)

        var seenPIDs = Set<pid_t>()
        seenPIDs.reserveCapacity(kernelProcesses.count)

        var totalThreads = 0

        for info in kernelProcesses where seenPIDs.insert(info.kp_proc.p_pid).inserted {
            let pid = info.kp_proc.p_pid
            let path = processPath(pid: pid)
            let startTime = Self.startTime(of: info)
            // P_TRANSLATED (0x00020000) indicates a Rosetta 2 x86_64 process on Apple Silicon.
            let isTranslated = (info.kp_proc.p_flag & 0x0002_0000) != 0
            let architecture = appByPID[pid]?.architecture ?? (isTranslated ? .rosettaIntel : .appleSilicon)

            var taskAll = proc_taskallinfo()
            let taskAllSize = Int32(MemoryLayout<proc_taskallinfo>.size)
            let bytesReturned = proc_pidinfo(pid, PROC_PIDTASKALLINFO, 0, &taskAll, taskAllSize)
            guard bytesReturned == taskAllSize else {
                // Our own processes are always readable, so a failure means that this one has just exited.
                let uid = info.kp_eproc.e_ucred.cr_uid
                guard uid != currentUID else { continue }

                // macOS only exposes task metrics for the current user's processes, so list the rest without them.
                let kernelName = extractCString(info.kp_proc.p_comm) ?? "PID \(pid)"
                rawProcesses.append(
                    RawProcess(
                        pid: pid,
                        ppid: info.kp_eproc.e_ppid,
                        uid: uid,
                        name: appByPID[pid]?.name ?? path.map { ($0 as NSString).lastPathComponent } ?? kernelName,
                        path: path,
                        cpuPercent: 0,
                        memoryBytes: 0,
                        diskReadPerSec: 0,
                        diskWritePerSec: 0,
                        threadCount: 0,
                        niceValue: Int32(info.kp_proc.p_nice),
                        architecture: architecture,
                        isRestricted: true,
                        startTime: startTime
                    )
                )
                continue
            }

            let bsd = taskAll.pbsd
            let task = taskAll.ptinfo
            let ppid = pid_t(bsd.pbi_ppid)
            let uid = bsd.pbi_uid
            let threadCount = task.pti_threadnum
            totalThreads += Int(threadCount)

            let rawName = extractCString(bsd.pbi_name) ?? extractCString(bsd.pbi_comm) ?? "PID \(pid)"

            // Prefer `proc_pid_rusage` for accurate physical footprint + disk I/O
            var rusage = rusage_info_v4()
            let rusageResult: Int32 = withUnsafeMutablePointer(to: &rusage) { ptr in
                ptr.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { rusagePtr in
                    proc_pid_rusage(pid, RUSAGE_INFO_V4, rusagePtr)
                }
            }

            let cpuTicks: UInt64
            let memoryBytes: UInt64
            let diskRead: UInt64
            let diskWrite: UInt64

            if rusageResult == 0 {
                cpuTicks = rusage.ri_user_time &+ rusage.ri_system_time
                memoryBytes = rusage.ri_phys_footprint > 0 ? rusage.ri_phys_footprint : task.pti_resident_size
                diskRead = rusage.ri_diskio_bytesread
                diskWrite = rusage.ri_diskio_byteswritten
            } else {
                cpuTicks = task.pti_total_user &+ task.pti_total_system
                memoryBytes = task.pti_resident_size
                diskRead = 0
                diskWrite = 0
            }

            let cpuNs = UInt64(Double(cpuTicks) * machTicksToNanoseconds)
            nextPrevious[pid] = PreviousSample(
                timestamp: now,
                startTime: startTime,
                cpuNanoseconds: cpuNs,
                diskReadBytes: diskRead,
                diskWriteBytes: diskWrite
            )

            var cpuPercent: Double = 0
            var diskReadPerSec: Double = 0
            var diskWritePerSec: Double = 0

            // A different start time means that the PID was reused by a new process.
            if let prev = previousByPID[pid], prev.startTime == startTime {
                let dt = max(0.05, now.timeIntervalSince(prev.timestamp))
                if cpuNs >= prev.cpuNanoseconds {
                    let deltaCpuSeconds = Double(cpuNs - prev.cpuNanoseconds) / 1_000_000_000.0
                    // Windows Task Manager style: normalized to 0..100% across all Apple Silicon cores
                    cpuPercent = min(100.0, max(0.0, (deltaCpuSeconds / dt / coreCount) * 100.0))
                }
                if diskRead >= prev.diskReadBytes {
                    diskReadPerSec = Double(diskRead - prev.diskReadBytes) / dt
                }
                if diskWrite >= prev.diskWriteBytes {
                    diskWritePerSec = Double(diskWrite - prev.diskWriteBytes) / dt
                }
            }

            rawProcesses.append(
                RawProcess(
                    pid: pid,
                    ppid: ppid,
                    uid: uid,
                    name: appByPID[pid]?.name ?? rawName,
                    path: path,
                    cpuPercent: cpuPercent,
                    memoryBytes: memoryBytes,
                    diskReadPerSec: diskReadPerSec,
                    diskWritePerSec: diskWritePerSec,
                    threadCount: threadCount,
                    niceValue: bsd.pbi_nice,
                    architecture: architecture,
                    isRestricted: false,
                    startTime: startTime
                )
            )
        }

        previousByPID = nextPrevious

        return buildGroupedSnapshot(
            timestamp: now,
            rawProcesses: rawProcesses,
            workspaceApps: workspaceApps,
            totalThreads: totalThreads
        )
    }

    public func processCount() async -> Int {
        listKernelProcesses().count
    }

    public func performAction(_ action: ProcessAction, pid: pid_t, startTime: Int64?) async throws {
        switch action {
        case .terminate:
            let handled = try await MainActor.run { () -> Bool in
                try Self.verifyIdentity(pid: pid, startTime: startTime)
                if let app = NSRunningApplication(processIdentifier: pid) {
                    return app.terminate()
                }
                return false
            }
            if !handled {
                try sendSignal(SIGTERM, to: pid, startTime: startTime)
            }
        case .forceTerminate:
            let handled = try await MainActor.run { () -> Bool in
                try Self.verifyIdentity(pid: pid, startTime: startTime)
                if let app = NSRunningApplication(processIdentifier: pid) {
                    return app.forceTerminate()
                }
                return false
            }
            if !handled {
                try sendSignal(SIGKILL, to: pid, startTime: startTime)
            }
        case .suspend:
            try sendSignal(SIGSTOP, to: pid, startTime: startTime)
        case .resume:
            try sendSignal(SIGCONT, to: pid, startTime: startTime)
        case .renice(let priority):
            try Self.verifyIdentity(pid: pid, startTime: startTime)
            let clamped = max(-20, min(20, priority))
            if setpriority(PRIO_PROCESS, id_t(pid), clamped) != 0 {
                throw mapPosixError(errno, pid: pid)
            }
        }
    }

    public func loadStartupEntries() async -> [StartupEntry] {
        StartupScanner.scanAll()
    }

    public func inspectProcess(pid: pid_t) async -> ProcessInspectionDetails {
        ProcessInspectorCollector.inspect(pid: pid)
    }

    public func loadLaunchdServices() async -> [LaunchdServiceInfo] {
        LaunchdServiceCollector.listServices()
    }

    public func controlLaunchdService(label: String, start: Bool) async throws {
        try LaunchdServiceCollector.controlService(label: label, start: start)
    }

    // MARK: - Grouping Logic (Windows Task Manager Style)

    private func buildGroupedSnapshot(
        timestamp: Date,
        rawProcesses: [RawProcess],
        workspaceApps: [WorkspaceAppInfo],
        totalThreads: Int
    ) -> ProcessSnapshot {
        let regularApps = workspaceApps.filter { $0.isRegularApp && $0.pid > 0 }
        let regularAppByPID = Dictionary(regularApps.map { ($0.pid, $0) }, uniquingKeysWith: { first, _ in first })
        let appByBundlePrefix: [(prefix: String, app: WorkspaceAppInfo)] = regularApps.compactMap { app in
            guard let url = app.bundleURL else { return nil }
            return (url.path + "/", app)
        }
        // Longest first, so that an app nested in another app's bundle claims its own helpers.
        .sorted { $0.prefix.count > $1.prefix.count }

        let parentByPID = Dictionary(rawProcesses.map { ($0.pid, $0.ppid) }, uniquingKeysWith: { first, _ in first })

        var appChildren: [pid_t: [RawProcess]] = [:]
        var appPrimaryRaw: [pid_t: RawProcess] = [:]
        var backgroundRaw: [RawProcess] = []
        var systemRaw: [RawProcess] = []

        for raw in rawProcesses {
            if regularAppByPID[raw.pid] != nil {
                appPrimaryRaw[raw.pid] = raw
                continue
            }

            // Check if this process is a helper belonging to a running GUI App bundle or parent chain.
            if let ownerPID = resolveOwningAppPID(
                raw: raw,
                regularAppByPID: regularAppByPID,
                appByBundlePrefix: appByBundlePrefix,
                parentByPID: parentByPID
            ) {
                appChildren[ownerPID, default: []].append(raw)
                continue
            }

            if raw.uid == currentUID {
                backgroundRaw.append(raw)
            } else {
                systemRaw.append(raw)
            }
        }

        var groupedApps: [ProcessNode] = []
        groupedApps.reserveCapacity(regularApps.count)

        for app in regularApps {
            guard let primary = appPrimaryRaw[app.pid] else { continue }
            let helpers = (appChildren[app.pid] ?? []).sorted { $0.memoryBytes > $1.memoryBytes }
            let childNodes = helpers.map { makeNode(from: $0, category: .app, appInfo: nil, children: []) }

            let totalCPU = min(100.0, primary.cpuPercent + helpers.reduce(0) { $0 + $1.cpuPercent })
            let totalMem = primary.memoryBytes + helpers.reduce(0) { $0 + $1.memoryBytes }
            let totalRead = primary.diskReadPerSec + helpers.reduce(0) { $0 + $1.diskReadPerSec }
            let totalWrite = primary.diskWritePerSec + helpers.reduce(0) { $0 + $1.diskWritePerSec }
            let totalThreadCount = primary.threadCount + helpers.reduce(0) { $0 + $1.threadCount }

            let node = ProcessNode(
                id: "app-\(app.pid)",
                pid: primary.pid,
                ppid: primary.ppid,
                name: app.name,
                bundleIdentifier: app.bundleIdentifier,
                bundleURL: app.bundleURL,
                user: username(for: primary.uid),
                architecture: app.architecture,
                category: .app,
                cpuPercent: totalCPU,
                memoryBytes: totalMem,
                diskReadBytesPerSec: totalRead,
                diskWriteBytesPerSec: totalWrite,
                threadCount: totalThreadCount,
                niceValue: primary.niceValue,
                executablePath: primary.path,
                children: childNodes,
                startTime: primary.startTime
            )
            groupedApps.append(node)
        }

        let backgroundNodes = backgroundRaw.map { makeNode(from: $0, category: .background, appInfo: nil, children: []) }
        let systemNodes = systemRaw.map { makeNode(from: $0, category: .system, appInfo: nil, children: []) }
        let flatNodes = rawProcesses.map { raw in
            let category: ProcessCategory
            if regularAppByPID[raw.pid] != nil {
                category = .app
            } else if raw.uid == currentUID {
                category = .background
            } else {
                category = .system
            }
            return makeNode(from: raw, category: category, appInfo: regularAppByPID[raw.pid], children: [])
        }

        return ProcessSnapshot(
            timestamp: timestamp,
            groupedApps: groupedApps.sorted { $0.cpuPercent > $1.cpuPercent },
            backgroundProcesses: backgroundNodes.sorted { $0.cpuPercent > $1.cpuPercent },
            systemProcesses: systemNodes.sorted { $0.cpuPercent > $1.cpuPercent },
            flatProcesses: flatNodes.sorted { $0.cpuPercent > $1.cpuPercent },
            totalProcessCount: rawProcesses.count,
            totalThreadCount: totalThreads
        )
    }

    private func resolveOwningAppPID(
        raw: RawProcess,
        regularAppByPID: [pid_t: WorkspaceAppInfo],
        appByBundlePrefix: [(prefix: String, app: WorkspaceAppInfo)],
        parentByPID: [pid_t: pid_t]
    ) -> pid_t? {
        if let path = raw.path {
            for entry in appByBundlePrefix where path.hasPrefix(entry.prefix) {
                return entry.app.pid
            }
        }
        var current = raw.ppid
        var depth = 0
        while current > 1 && depth < 6 {
            if regularAppByPID[current] != nil {
                return current
            }
            guard let next = parentByPID[current], next != current else { break }
            current = next
            depth += 1
        }
        return nil
    }

    private func makeNode(
        from raw: RawProcess,
        category: ProcessCategory,
        appInfo: WorkspaceAppInfo?,
        children: [ProcessNode]
    ) -> ProcessNode {
        ProcessNode(
            pid: raw.pid,
            ppid: raw.ppid,
            name: raw.name,
            bundleIdentifier: appInfo?.bundleIdentifier,
            bundleURL: appInfo?.bundleURL,
            user: username(for: raw.uid),
            architecture: raw.architecture,
            category: category,
            cpuPercent: raw.cpuPercent,
            memoryBytes: raw.memoryBytes,
            diskReadBytesPerSec: raw.diskReadPerSec,
            diskWriteBytesPerSec: raw.diskWritePerSec,
            threadCount: raw.threadCount,
            niceValue: raw.niceValue,
            executablePath: raw.path,
            children: children,
            isRestricted: raw.isRestricted,
            startTime: raw.startTime
        )
    }

    // MARK: - Low-Level Darwin Helpers

    /// Reads every live process in one call. Unlike `proc_pidinfo`, this also covers other users' processes.
    private func listKernelProcesses() -> [kinfo_proc] {
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_ALL]
        let stride = MemoryLayout<kinfo_proc>.stride

        // The list can outgrow the buffer between the two calls, so retry with a fresh size.
        for _ in 0..<3 {
            var size = 0
            guard sysctl(&mib, u_int(mib.count), nil, &size, nil, 0) == 0, size > 0 else { return [] }
            var processes = [kinfo_proc](repeating: kinfo_proc(), count: size / stride + 64)
            size = processes.count * stride
            if sysctl(&mib, u_int(mib.count), &processes, &size, nil, 0) == 0 {
                return processes.prefix(size / stride).filter {
                    $0.kp_proc.p_pid > 0 && Int32($0.kp_proc.p_stat) != SZOMB
                }
            }
            guard errno == ENOMEM else { return [] }
        }
        return []
    }

    private static func startTime(of info: kinfo_proc) -> Int64 {
        let started = info.kp_proc.p_un.__p_starttime
        return Int64(started.tv_sec) * 1_000_000 + Int64(started.tv_usec)
    }

    /// Guards against PID reuse: the process the user picked may have exited and its PID may belong to another one now.
    private static func verifyIdentity(pid: pid_t, startTime expected: Int64?) throws {
        guard let expected else { return }
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, pid]
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        guard sysctl(&mib, u_int(mib.count), &info, &size, nil, 0) == 0, size > 0,
              startTime(of: info) == expected else {
            throw DirectProcessError.processNotFound(pid: pid)
        }
    }

    private func processPath(pid: pid_t) -> String? {
        var buffer = [CChar](repeating: 0, count: Int(MAXPATHLEN) * 4)
        let length = proc_pidpath(pid, &buffer, UInt32(buffer.count))
        guard length > 0 else { return nil }
        let bytes = buffer.prefix(Int(length)).map { UInt8(bitPattern: $0) }
        return String(decoding: bytes, as: UTF8.self)
    }

    private func username(for uid: uid_t) -> String {
        if let cached = uidNameCache[uid] {
            return cached
        }
        if let pw = getpwuid(uid), let namePtr = pw.pointee.pw_name {
            let name = String(cString: namePtr)
            uidNameCache[uid] = name
            return name
        }
        let fallback = "\(uid)"
        uidNameCache[uid] = fallback
        return fallback
    }

    private func extractCString<T>(_ tuple: T) -> String? {
        withUnsafePointer(to: tuple) { ptr in
            ptr.withMemoryRebound(to: CChar.self, capacity: MemoryLayout<T>.size) { cstr in
                let result = String(cString: cstr)
                return result.isEmpty ? nil : result
            }
        }
    }

    private func sendSignal(_ sig: Int32, to pid: pid_t, startTime: Int64?) throws {
        try Self.verifyIdentity(pid: pid, startTime: startTime)
        if kill(pid, sig) != 0 {
            throw mapPosixError(errno, pid: pid)
        }
    }

    private func mapPosixError(_ code: Int32, pid: pid_t) -> DirectProcessError {
        switch code {
        case EPERM, EACCES:
            return .permissionDenied(pid: pid)
        case ESRCH:
            return .processNotFound(pid: pid)
        default:
            return .posixFailure(code: code)
        }
    }
}
