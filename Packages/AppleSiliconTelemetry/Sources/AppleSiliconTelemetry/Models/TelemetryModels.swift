import Foundation

/// Describes compile-time and runtime capabilities exposed by the current app edition.
public struct AppCapabilities: Sendable, Equatable {
    public let editionName: String
    public let isAppStoreBuild: Bool
    public let supportsFullProcessList: Bool
    public let supportsProcessTermination: Bool
    public let supportsLaunchdManagement: Bool
    public let supportsProcessInspector: Bool

    public init(
        editionName: String,
        isAppStoreBuild: Bool,
        supportsFullProcessList: Bool,
        supportsProcessTermination: Bool,
        supportsLaunchdManagement: Bool,
        supportsProcessInspector: Bool
    ) {
        self.editionName = editionName
        self.isAppStoreBuild = isAppStoreBuild
        self.supportsFullProcessList = supportsFullProcessList
        self.supportsProcessTermination = supportsProcessTermination
        self.supportsLaunchdManagement = supportsLaunchdManagement
        self.supportsProcessInspector = supportsProcessInspector
    }

    public static let macAppStore = AppCapabilities(
        editionName: "Mac App Store",
        isAppStoreBuild: true,
        supportsFullProcessList: false,
        supportsProcessTermination: false,
        supportsLaunchdManagement: false,
        supportsProcessInspector: false
    )

    public static let directDistribution = AppCapabilities(
        editionName: "GitHub Release",
        isAppStoreBuild: false,
        supportsFullProcessList: true,
        supportsProcessTermination: true,
        supportsLaunchdManagement: true,
        supportsProcessInspector: true
    )
}

/// Static hardware profile for the current Apple Silicon Mac.
public struct AppleSiliconProfile: Sendable, Equatable {
    public let chipName: String
    public let performanceCoreCount: Int
    public let efficiencyCoreCount: Int
    public let totalCoreCount: Int
    public let totalMemoryBytes: UInt64
    public let gpuName: String
    public let gpuCoreCount: Int?
    public let gpuRecommendedMaxWorkingSetBytes: UInt64

    public init(
        chipName: String,
        performanceCoreCount: Int,
        efficiencyCoreCount: Int,
        totalCoreCount: Int,
        totalMemoryBytes: UInt64,
        gpuName: String,
        gpuCoreCount: Int?,
        gpuRecommendedMaxWorkingSetBytes: UInt64
    ) {
        self.chipName = chipName
        self.performanceCoreCount = performanceCoreCount
        self.efficiencyCoreCount = efficiencyCoreCount
        self.totalCoreCount = totalCoreCount
        self.totalMemoryBytes = totalMemoryBytes
        self.gpuName = gpuName
        self.gpuCoreCount = gpuCoreCount
        self.gpuRecommendedMaxWorkingSetBytes = gpuRecommendedMaxWorkingSetBytes
    }

    public var coreSummary: String {
        if performanceCoreCount > 0 && efficiencyCoreCount > 0 {
            return "\(performanceCoreCount) Performance Cores · \(efficiencyCoreCount) Efficiency Cores"
        }
        return "\(totalCoreCount) Cores"
    }
}

public enum CoreCluster: String, Sendable, Codable {
    case performance = "P-Core"
    case efficiency = "E-Core"
}

public struct CoreUsage: Identifiable, Sendable, Equatable {
    public let id: Int
    public let cluster: CoreCluster
    public let userPercent: Double
    public let systemPercent: Double
    public let idlePercent: Double

    public var totalPercent: Double {
        min(100, max(0, userPercent + systemPercent))
    }

    public init(
        id: Int,
        cluster: CoreCluster,
        userPercent: Double,
        systemPercent: Double,
        idlePercent: Double
    ) {
        self.id = id
        self.cluster = cluster
        self.userPercent = userPercent
        self.systemPercent = systemPercent
        self.idlePercent = idlePercent
    }
}

public struct CPUTelemetry: Sendable, Equatable {
    public let totalPercent: Double
    public let userPercent: Double
    public let systemPercent: Double
    public let performanceClusterPercent: Double
    public let efficiencyClusterPercent: Double
    public let perCore: [CoreUsage]
    public let loadAverage1m: Double
    public let loadAverage5m: Double
    public let loadAverage15m: Double
    public let uptimeSeconds: TimeInterval

    public init(
        totalPercent: Double,
        userPercent: Double,
        systemPercent: Double,
        performanceClusterPercent: Double,
        efficiencyClusterPercent: Double,
        perCore: [CoreUsage],
        loadAverage1m: Double,
        loadAverage5m: Double,
        loadAverage15m: Double,
        uptimeSeconds: TimeInterval
    ) {
        self.totalPercent = totalPercent
        self.userPercent = userPercent
        self.systemPercent = systemPercent
        self.performanceClusterPercent = performanceClusterPercent
        self.efficiencyClusterPercent = efficiencyClusterPercent
        self.perCore = perCore
        self.loadAverage1m = loadAverage1m
        self.loadAverage5m = loadAverage5m
        self.loadAverage15m = loadAverage15m
        self.uptimeSeconds = uptimeSeconds
    }

    public static let empty = CPUTelemetry(
        totalPercent: 0,
        userPercent: 0,
        systemPercent: 0,
        performanceClusterPercent: 0,
        efficiencyClusterPercent: 0,
        perCore: [],
        loadAverage1m: 0,
        loadAverage5m: 0,
        loadAverage15m: 0,
        uptimeSeconds: 0
    )
}

public enum MemoryPressureLevel: String, Sendable, Equatable {
    case normal = "Normal"
    case warning = "Warning"
    case critical = "Critical"
}

public struct MemoryTelemetry: Sendable, Equatable {
    public let totalBytes: UInt64
    public let appMemoryBytes: UInt64
    public let wiredBytes: UInt64
    public let compressedBytes: UInt64
    public let cachedFilesBytes: UInt64
    public let freeBytes: UInt64
    public let swapUsedBytes: UInt64
    public let swapTotalBytes: UInt64
    public let pressureLevel: MemoryPressureLevel
    public let pageIns: UInt64
    public let pageOuts: UInt64

    public var usedBytes: UInt64 {
        min(totalBytes, appMemoryBytes + wiredBytes + compressedBytes)
    }

    public var usedPercent: Double {
        guard totalBytes > 0 else { return 0 }
        return (Double(usedBytes) / Double(totalBytes)) * 100.0
    }

    public init(
        totalBytes: UInt64,
        appMemoryBytes: UInt64,
        wiredBytes: UInt64,
        compressedBytes: UInt64,
        cachedFilesBytes: UInt64,
        freeBytes: UInt64,
        swapUsedBytes: UInt64,
        swapTotalBytes: UInt64,
        pressureLevel: MemoryPressureLevel,
        pageIns: UInt64,
        pageOuts: UInt64
    ) {
        self.totalBytes = totalBytes
        self.appMemoryBytes = appMemoryBytes
        self.wiredBytes = wiredBytes
        self.compressedBytes = compressedBytes
        self.cachedFilesBytes = cachedFilesBytes
        self.freeBytes = freeBytes
        self.swapUsedBytes = swapUsedBytes
        self.swapTotalBytes = swapTotalBytes
        self.pressureLevel = pressureLevel
        self.pageIns = pageIns
        self.pageOuts = pageOuts
    }

    public static let empty = MemoryTelemetry(
        totalBytes: 0,
        appMemoryBytes: 0,
        wiredBytes: 0,
        compressedBytes: 0,
        cachedFilesBytes: 0,
        freeBytes: 0,
        swapUsedBytes: 0,
        swapTotalBytes: 0,
        pressureLevel: .normal,
        pageIns: 0,
        pageOuts: 0
    )
}

public struct GPUTelemetry: Sendable, Equatable {
    public let deviceUtilizationPercent: Double
    public let rendererUtilizationPercent: Double
    public let tilerUtilizationPercent: Double
    public let inUseSystemMemoryBytes: UInt64
    public let allocatedSystemMemoryBytes: UInt64
    public let metalCurrentAllocatedBytes: UInt64
    public let isUtilizationAvailable: Bool

    public init(
        deviceUtilizationPercent: Double,
        rendererUtilizationPercent: Double,
        tilerUtilizationPercent: Double,
        inUseSystemMemoryBytes: UInt64,
        allocatedSystemMemoryBytes: UInt64,
        metalCurrentAllocatedBytes: UInt64,
        isUtilizationAvailable: Bool
    ) {
        self.deviceUtilizationPercent = deviceUtilizationPercent
        self.rendererUtilizationPercent = rendererUtilizationPercent
        self.tilerUtilizationPercent = tilerUtilizationPercent
        self.inUseSystemMemoryBytes = inUseSystemMemoryBytes
        self.allocatedSystemMemoryBytes = allocatedSystemMemoryBytes
        self.metalCurrentAllocatedBytes = metalCurrentAllocatedBytes
        self.isUtilizationAvailable = isUtilizationAvailable
    }

    public static let empty = GPUTelemetry(
        deviceUtilizationPercent: 0,
        rendererUtilizationPercent: 0,
        tilerUtilizationPercent: 0,
        inUseSystemMemoryBytes: 0,
        allocatedSystemMemoryBytes: 0,
        metalCurrentAllocatedBytes: 0,
        isUtilizationAvailable: false
    )
}

public struct VolumeSpaceInfo: Identifiable, Sendable, Equatable {
    public let id: String
    public let name: String
    public let mountPath: String
    public let totalBytes: UInt64
    public let availableBytes: UInt64

    public var usedBytes: UInt64 {
        totalBytes > availableBytes ? totalBytes - availableBytes : 0
    }

    public var usedPercent: Double {
        guard totalBytes > 0 else { return 0 }
        return (Double(usedBytes) / Double(totalBytes)) * 100.0
    }

    public init(
        id: String,
        name: String,
        mountPath: String,
        totalBytes: UInt64,
        availableBytes: UInt64
    ) {
        self.id = id
        self.name = name
        self.mountPath = mountPath
        self.totalBytes = totalBytes
        self.availableBytes = availableBytes
    }
}

public struct DiskTelemetry: Sendable, Equatable {
    public let readBytesPerSec: Double
    public let writeBytesPerSec: Double
    public let readOpsPerSec: Double
    public let writeOpsPerSec: Double
    public let volumes: [VolumeSpaceInfo]

    public var totalBytesPerSec: Double {
        readBytesPerSec + writeBytesPerSec
    }

    public init(
        readBytesPerSec: Double,
        writeBytesPerSec: Double,
        readOpsPerSec: Double,
        writeOpsPerSec: Double,
        volumes: [VolumeSpaceInfo]
    ) {
        self.readBytesPerSec = readBytesPerSec
        self.writeBytesPerSec = writeBytesPerSec
        self.readOpsPerSec = readOpsPerSec
        self.writeOpsPerSec = writeOpsPerSec
        self.volumes = volumes
    }

    public static let empty = DiskTelemetry(
        readBytesPerSec: 0,
        writeBytesPerSec: 0,
        readOpsPerSec: 0,
        writeOpsPerSec: 0,
        volumes: []
    )
}

public struct NetworkInterfaceTelemetry: Identifiable, Sendable, Equatable {
    public let id: String
    public let interfaceName: String
    public let displayName: String
    public let downloadBytesPerSec: Double
    public let uploadBytesPerSec: Double
    public let ipAddress: String?
    public let isUp: Bool

    public init(
        interfaceName: String,
        displayName: String,
        downloadBytesPerSec: Double,
        uploadBytesPerSec: Double,
        ipAddress: String?,
        isUp: Bool
    ) {
        self.id = interfaceName
        self.interfaceName = interfaceName
        self.displayName = displayName
        self.downloadBytesPerSec = downloadBytesPerSec
        self.uploadBytesPerSec = uploadBytesPerSec
        self.ipAddress = ipAddress
        self.isUp = isUp
    }
}

public struct NetworkTelemetry: Sendable, Equatable {
    public let totalDownloadBytesPerSec: Double
    public let totalUploadBytesPerSec: Double
    public let interfaces: [NetworkInterfaceTelemetry]

    public var primaryInterface: NetworkInterfaceTelemetry? {
        interfaces.first(where: { $0.interfaceName == "en0" && $0.isUp })
            ?? interfaces.first(where: { $0.isUp && $0.ipAddress != nil })
            ?? interfaces.first
    }

    public init(
        totalDownloadBytesPerSec: Double,
        totalUploadBytesPerSec: Double,
        interfaces: [NetworkInterfaceTelemetry]
    ) {
        self.totalDownloadBytesPerSec = totalDownloadBytesPerSec
        self.totalUploadBytesPerSec = totalUploadBytesPerSec
        self.interfaces = interfaces
    }

    public static let empty = NetworkTelemetry(
        totalDownloadBytesPerSec: 0,
        totalUploadBytesPerSec: 0,
        interfaces: []
    )
}

public enum ThermalStatus: String, Sendable, Equatable {
    case nominal = "Nominal"
    case fair = "Fair"
    case serious = "Serious"
    case critical = "Critical"
}

public struct PowerThermalTelemetry: Sendable, Equatable {
    public let hasBattery: Bool
    public let batteryPercent: Int?
    public let isCharging: Bool
    public let isPluggedIn: Bool
    public let timeRemainingMinutes: Int?
    public let thermalState: ThermalStatus

    public init(
        hasBattery: Bool,
        batteryPercent: Int?,
        isCharging: Bool,
        isPluggedIn: Bool,
        timeRemainingMinutes: Int?,
        thermalState: ThermalStatus
    ) {
        self.hasBattery = hasBattery
        self.batteryPercent = batteryPercent
        self.isCharging = isCharging
        self.isPluggedIn = isPluggedIn
        self.timeRemainingMinutes = timeRemainingMinutes
        self.thermalState = thermalState
    }

    public static let empty = PowerThermalTelemetry(
        hasBattery: false,
        batteryPercent: nil,
        isCharging: false,
        isPluggedIn: true,
        timeRemainingMinutes: nil,
        thermalState: .nominal
    )
}

public enum CPUArchitecture: String, Sendable, Equatable {
    case appleSilicon = "Apple"
    case rosettaIntel = "Rosetta"
    case unknown = "Unknown"
}

public struct WorkspaceAppInfo: Identifiable, Sendable, Equatable {
    public let id: pid_t
    public let pid: pid_t
    public let bundleIdentifier: String?
    public let name: String
    public let architecture: CPUArchitecture
    public let isActive: Bool
    public let isHidden: Bool
    public let isRegularApp: Bool
    public let launchDate: Date?
    public let bundleURL: URL?
    public let executableURL: URL?

    public init(
        pid: pid_t,
        bundleIdentifier: String?,
        name: String,
        architecture: CPUArchitecture,
        isActive: Bool,
        isHidden: Bool,
        isRegularApp: Bool,
        launchDate: Date?,
        bundleURL: URL?,
        executableURL: URL?
    ) {
        self.id = pid
        self.pid = pid
        self.bundleIdentifier = bundleIdentifier
        self.name = name
        self.architecture = architecture
        self.isActive = isActive
        self.isHidden = isHidden
        self.isRegularApp = isRegularApp
        self.launchDate = launchDate
        self.bundleURL = bundleURL
        self.executableURL = executableURL
    }
}

public struct SystemTelemetrySnapshot: Sendable, Equatable {
    public let timestamp: Date
    public let cpu: CPUTelemetry
    public let memory: MemoryTelemetry
    public let gpu: GPUTelemetry
    public let disk: DiskTelemetry
    public let network: NetworkTelemetry
    public let power: PowerThermalTelemetry
    public let runningApps: [WorkspaceAppInfo]

    public init(
        timestamp: Date,
        cpu: CPUTelemetry,
        memory: MemoryTelemetry,
        gpu: GPUTelemetry,
        disk: DiskTelemetry,
        network: NetworkTelemetry,
        power: PowerThermalTelemetry,
        runningApps: [WorkspaceAppInfo]
    ) {
        self.timestamp = timestamp
        self.cpu = cpu
        self.memory = memory
        self.gpu = gpu
        self.disk = disk
        self.network = network
        self.power = power
        self.runningApps = runningApps
    }
}
