import Foundation

public enum ProcessCategory: String, Sendable, CaseIterable, Equatable {
    case app = "Apps"
    case background = "Background Processes"
    case system = "macOS System"
}

public struct ProcessNode: Identifiable, Sendable, Equatable {
    public let id: String
    public let pid: pid_t
    public let ppid: pid_t
    public let name: String
    public let bundleIdentifier: String?
    public let bundleURL: URL?
    public let user: String
    public let architecture: CPUArchitecture
    public let category: ProcessCategory
    public let cpuPercent: Double
    public let memoryBytes: UInt64
    public let diskReadBytesPerSec: Double
    public let diskWriteBytesPerSec: Double
    public let threadCount: Int32
    public let niceValue: Int32
    public let executablePath: String?
    public let children: [ProcessNode]
    /// `true` when macOS denies resource metrics for this process because another user (usually root) owns it.
    public let isRestricted: Bool
    /// Kernel start time in microseconds since 1970. Together with the PID it identifies one process, because PIDs are reused.
    public let startTime: Int64?

    public var totalDiskBytesPerSec: Double {
        diskReadBytesPerSec + diskWriteBytesPerSec
    }

    public var processCount: Int {
        1 + children.count
    }

    public init(
        id: String? = nil,
        pid: pid_t,
        ppid: pid_t,
        name: String,
        bundleIdentifier: String?,
        bundleURL: URL?,
        user: String,
        architecture: CPUArchitecture,
        category: ProcessCategory,
        cpuPercent: Double,
        memoryBytes: UInt64,
        diskReadBytesPerSec: Double,
        diskWriteBytesPerSec: Double,
        threadCount: Int32,
        niceValue: Int32,
        executablePath: String?,
        children: [ProcessNode] = [],
        isRestricted: Bool = false,
        startTime: Int64? = nil
    ) {
        self.id = id ?? "pid-\(pid)"
        self.pid = pid
        self.ppid = ppid
        self.name = name
        self.bundleIdentifier = bundleIdentifier
        self.bundleURL = bundleURL
        self.user = user
        self.architecture = architecture
        self.category = category
        self.cpuPercent = cpuPercent
        self.memoryBytes = memoryBytes
        self.diskReadBytesPerSec = diskReadBytesPerSec
        self.diskWriteBytesPerSec = diskWriteBytesPerSec
        self.threadCount = threadCount
        self.niceValue = niceValue
        self.executablePath = executablePath
        self.children = children
        self.isRestricted = isRestricted
        self.startTime = startTime
    }
}

public enum ProcessAction: Sendable, Equatable {
    case terminate
    case forceTerminate
    case suspend
    case resume
    case renice(Int32)
}

public struct ProcessSnapshot: Sendable, Equatable {
    public let timestamp: Date
    public let groupedApps: [ProcessNode]
    public let backgroundProcesses: [ProcessNode]
    public let systemProcesses: [ProcessNode]
    public let flatProcesses: [ProcessNode]
    public let totalProcessCount: Int
    public let totalThreadCount: Int

    public init(
        timestamp: Date,
        groupedApps: [ProcessNode],
        backgroundProcesses: [ProcessNode],
        systemProcesses: [ProcessNode],
        flatProcesses: [ProcessNode],
        totalProcessCount: Int,
        totalThreadCount: Int
    ) {
        self.timestamp = timestamp
        self.groupedApps = groupedApps
        self.backgroundProcesses = backgroundProcesses
        self.systemProcesses = systemProcesses
        self.flatProcesses = flatProcesses
        self.totalProcessCount = totalProcessCount
        self.totalThreadCount = totalThreadCount
    }

    public static let empty = ProcessSnapshot(
        timestamp: Date(),
        groupedApps: [],
        backgroundProcesses: [],
        systemProcesses: [],
        flatProcesses: [],
        totalProcessCount: 0,
        totalThreadCount: 0
    )
}

public enum LaunchDomain: String, Sendable, Equatable {
    case userAgent = "User LaunchAgent"
    case globalAgent = "Global LaunchAgent"
    case globalDaemon = "System LaunchDaemon"
}

public struct StartupEntry: Identifiable, Sendable, Equatable {
    public let id: String
    public let label: String
    public let program: String
    public let domain: LaunchDomain
    public let plistURL: URL
    public let runAtLoad: Bool
    public let isDisabled: Bool

    public init(
        label: String,
        program: String,
        domain: LaunchDomain,
        plistURL: URL,
        runAtLoad: Bool,
        isDisabled: Bool
    ) {
        self.id = plistURL.path
        self.label = label
        self.program = program
        self.domain = domain
        self.plistURL = plistURL
        self.runAtLoad = runAtLoad
        self.isDisabled = isDisabled
    }
}

public struct UserResourceSummary: Identifiable, Sendable, Equatable {
    public let id: String
    public let username: String
    public let processCount: Int
    public let cpuPercent: Double
    public let memoryBytes: UInt64
    public let diskBytesPerSec: Double
    /// `true` when macOS denies resource metrics for every process of this user.
    public let isRestricted: Bool

    public init(
        username: String,
        processCount: Int,
        cpuPercent: Double,
        memoryBytes: UInt64,
        diskBytesPerSec: Double,
        isRestricted: Bool = false
    ) {
        self.id = username
        self.username = username
        self.processCount = processCount
        self.cpuPercent = cpuPercent
        self.memoryBytes = memoryBytes
        self.diskBytesPerSec = diskBytesPerSec
        self.isRestricted = isRestricted
    }
}

public struct OpenSocketInfo: Identifiable, Sendable, Equatable {
    public let id: String
    public let protocolName: String
    public let localAddress: String
    public let remoteAddress: String
    public let state: String

    public init(
        protocolName: String,
        localAddress: String,
        remoteAddress: String,
        state: String
    ) {
        self.id = "\(protocolName)-\(localAddress)-\(remoteAddress)-\(state)"
        self.protocolName = protocolName
        self.localAddress = localAddress
        self.remoteAddress = remoteAddress
        self.state = state
    }
}

public struct ProcessInspectionDetails: Sendable, Equatable {
    public let pid: pid_t
    public let arguments: [String]
    public let openFiles: [String]
    public let sockets: [OpenSocketInfo]

    public init(
        pid: pid_t,
        arguments: [String],
        openFiles: [String],
        sockets: [OpenSocketInfo]
    ) {
        self.pid = pid
        self.arguments = arguments
        self.openFiles = openFiles
        self.sockets = sockets
    }
}

public enum LaunchdServiceState: String, Sendable, Equatable {
    case running = "Running"
    case loaded = "Loaded"
    case error = "Error"
}

public struct LaunchdServiceInfo: Identifiable, Sendable, Equatable {
    public let id: String
    public let label: String
    public let pid: pid_t?
    public let lastExitStatus: Int32
    public let state: LaunchdServiceState

    public init(label: String, pid: pid_t?, lastExitStatus: Int32) {
        self.id = label
        self.label = label
        self.pid = pid
        self.lastExitStatus = lastExitStatus
        if pid != nil {
            self.state = .running
        } else if lastExitStatus != 0 {
            self.state = .error
        } else {
            self.state = .loaded
        }
    }
}

/// Protocol injected only in Direct Distribution builds. MAS builds pass `nil`.
public protocol ProcessTelemetryProvider: Sendable {
    func sampleProcesses(workspaceApps: [WorkspaceAppInfo]) async -> ProcessSnapshot
    /// Counts processes without collecting per-process metrics.
    func processCount() async -> Int
    /// Throws instead of acting when `startTime` is given and no longer matches the process that owns `pid`.
    func performAction(_ action: ProcessAction, pid: pid_t, startTime: Int64?) async throws
    func loadStartupEntries() async -> [StartupEntry]
    func inspectProcess(pid: pid_t) async -> ProcessInspectionDetails
    func loadLaunchdServices() async -> [LaunchdServiceInfo]
    func controlLaunchdService(label: String, start: Bool) async throws
}
